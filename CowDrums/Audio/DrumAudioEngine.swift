import AVFoundation
import Foundation

/// Real-time stereo audio engine using AVAudioEngine + AVAudioSourceNode.
/// Supports low-latency finger drumming, step sequencer, expressive bass hold/release,
/// beat-synced bass attack/velocity, Master FX, and silent low-RAM audio degradation.
final class DrumAudioEngine {
    static let sampleRate: Int = SoundFont2Parser.sampleRate
    private static let maxVoices = 32
    private static let lowRamMaxVoices = 12
    private static let bassChokeGroup = 99

    struct SequencerSnapshot {
        let preset: DrumPreset
        let baseSlot: PatternSlot
        let bpm: Int
        let swing: Float
        let metronomeEnabled: Bool
        let autoFillEvery4Bars: Bool
        let songMode: Bool
        let songSections: [SongSection]
        let songPresetsById: [String: DrumPreset]
    }

    private final class Voice {
        var active = false
        var samples: [Float] = []
        var position: Double = 0.0
        var pitchRate: Double = 1.0
        var gainL: Float = 0
        var gainR: Float = 0
        var chokeGroup: Int = 0
        var midiNote: Int = -1
        var choking = false
        var chokeGain: Float = 1.0
        var chokeRate: Float = 0.005
        var attackGain: Float = 1.0
        var attackIncrement: Float = 1.0
    }

    private struct PadTrigger {
        let instrument: DrumInstrument
        let velocity: Float
    }

    private struct BassTrigger {
        let midiNote: Int
        let velocity: Float
    }

    private let onStepChanged: (Int, Int, PatternSlot, Bool, Int) -> Void

    private let audioEngine = AVAudioEngine()
    private var sourceNode: AVAudioSourceNode?
    private let stateLock = NSLock()

    private var kitSamples: [DrumInstrument: [Float]] = [:]
    private var padChokeGroups: [DrumInstrument: Int] = Dictionary(uniqueKeysWithValues: DrumInstrument.allCases.map { ($0, $0.chokeGroup) })
    private var bassSamples: [Int: [Float]] = [:]
    private var bassVolume: Float = 0.80
    private var lowRamDegradation = false
    private var kitSampleRateScale: Double = 1.0
    private var bassSampleRateScale: Double = 1.0

    private var mixerState: [DrumInstrument: ChannelMix] = Dictionary(uniqueKeysWithValues: DrumInstrument.allCases.map { ($0, ChannelMix()) })
    private var mixerEffects = MixerEffects()
    private let fxProcessor = MasterEffectsProcessor(sampleRate: DrumAudioEngine.sampleRate)
    private var sequencerSnap: SequencerSnapshot?

    private let metroAccent = SoundFont2Parser.renderMetronomeClick(accent: true)
    private let metroNormal = SoundFont2Parser.renderMetronomeClick(accent: false)

    private var padQueue: [PadTrigger] = []
    private var bassQueue: [BassTrigger] = []
    private var bassReleaseQueue: [Int] = []

    private var playing = false
    private var restartRequested = false
    private var fillRequested = false

    // Audio-thread only state
    private let voices: [Voice] = (0..<maxVoices).map { _ in Voice() }
    private var voiceCursor = 0
    private var stepIndex = 0
    private var barCounter = 0
    private var songSectionIndex = 0
    private var songBarInSection = 0
    private var framesUntilNextStep = 0.0
    private var wasPlaying = false
    private var activeFillThisBar = false
    private var currentStepValue = -1
    private var humanizeSeed: UInt32 = 0x5A3C91E7
    private var heldOutL: Float = 0
    private var heldOutR: Float = 0

    init(onStepChanged: @escaping (Int, Int, PatternSlot, Bool, Int) -> Void) {
        self.onStepChanged = onStepChanged
    }

    func startEngine() {
        configureAudioSession()
        guard sourceNode == nil else {
            if !audioEngine.isRunning { try? audioEngine.start() }
            return
        }

        let format = AVAudioFormat(standardFormatWithSampleRate: Double(Self.sampleRate), channels: 2)!
        let node = AVAudioSourceNode(format: format) { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
            guard let self else { return noErr }
            self.renderAudio(frameCount: Int(frameCount), audioBufferList: audioBufferList)
            return noErr
        }
        sourceNode = node
        audioEngine.attach(node)
        audioEngine.connect(node, to: audioEngine.mainMixerNode, format: format)
        audioEngine.prepare()
        try? audioEngine.start()
    }

    func stopEngine() {
        stateLock.lock()
        playing = false
        stateLock.unlock()
        audioEngine.stop()
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? session.setPreferredSampleRate(Double(Self.sampleRate))
        try? session.setPreferredIOBufferDuration(0.0058) // ~256 frames for ultra-low latency
        try? session.setActive(true)
    }

    // MARK: - Thread-Safe Controls

    func setLowRamDegradation(_ enabled: Bool) {
        stateLock.lock()
        lowRamDegradation = enabled
        stateLock.unlock()
    }

    func setKitSamples(_ samples: [DrumInstrument: [Float]], sampleRate: Int = DrumAudioEngine.sampleRate) {
        stateLock.lock()
        kitSampleRateScale = min(max(Double(sampleRate) / Double(Self.sampleRate), 0.25), 2.0)
        kitSamples = samples
        stateLock.unlock()
    }

    func setSinglePadSample(_ instrument: DrumInstrument, sample: [Float]) {
        stateLock.lock()
        kitSamples[instrument] = sample
        stateLock.unlock()
    }

    func setPadChokeGroups(_ groups: [DrumInstrument: Int]) {
        stateLock.lock()
        padChokeGroups = groups
        stateLock.unlock()
    }

    func setBassSamples(_ samples: [Int: [Float]], sampleRate: Int = DrumAudioEngine.sampleRate) {
        stateLock.lock()
        bassSampleRateScale = min(max(Double(sampleRate) / Double(Self.sampleRate), 0.25), 2.0)
        bassSamples = samples
        stateLock.unlock()
    }

    func setBassVolume(_ vol: Float) {
        stateLock.lock()
        bassVolume = min(max(vol, 0.0), 1.25)
        stateLock.unlock()
    }

    func setMixerState(_ mix: [DrumInstrument: ChannelMix]) {
        stateLock.lock()
        mixerState = mix
        stateLock.unlock()
    }

    func setMixerEffects(_ fx: MixerEffects) {
        stateLock.lock()
        mixerEffects = fx
        stateLock.unlock()
    }

    func updateSequencerState(_ snapshot: SequencerSnapshot) {
        stateLock.lock()
        sequencerSnap = snapshot
        stateLock.unlock()
    }

    func setPlaying(_ play: Bool, restart: Bool = false) {
        stateLock.lock()
        if restart { restartRequested = true }
        playing = play
        if !play {
            fillRequested = false
            currentStepValue = -1
        }
        let baseSlot = sequencerSnap?.baseSlot ?? .MAIN_A
        stateLock.unlock()

        if !play {
            onStepChanged(-1, 0, baseSlot, false, 0)
        }
    }

    func requestFill() {
        stateLock.lock()
        fillRequested = true
        stateLock.unlock()
    }

    func triggerPad(_ instrument: DrumInstrument, velocity: Float = 0.92) {
        stateLock.lock()
        padQueue.append(PadTrigger(instrument: instrument, velocity: min(max(velocity, 0.05), 1.0)))
        stateLock.unlock()
    }

    func triggerBassNote(_ midiNote: Int, velocity: Float = 0.92) {
        stateLock.lock()
        bassQueue.append(BassTrigger(midiNote: midiNote, velocity: min(max(velocity, 0.05), 1.0)))
        stateLock.unlock()
    }

    func releaseBassNote(_ midiNote: Int) {
        stateLock.lock()
        bassReleaseQueue.append(midiNote)
        stateLock.unlock()
    }

    func currentStep() -> Int {
        stateLock.lock()
        let s = currentStepValue
        stateLock.unlock()
        return s
    }

    // MARK: - Real-Time Render Loop

    private func renderAudio(frameCount: Int, audioBufferList: UnsafeMutablePointer<AudioBufferList>) {
        let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
        guard abl.count >= 2,
              let outBufL = abl[0].mData?.assumingMemoryBound(to: Float.self),
              let outBufR = abl[1].mData?.assumingMemoryBound(to: Float.self) else {
            return
        }

        // Snapshot shared state once per buffer
        stateLock.lock()
        let pads = padQueue
        if !pads.isEmpty { padQueue.removeAll(keepingCapacity: true) }
        let basses = bassQueue
        if !basses.isEmpty { bassQueue.removeAll(keepingCapacity: true) }
        let releases = bassReleaseQueue
        if !releases.isEmpty { bassReleaseQueue.removeAll(keepingCapacity: true) }

        let isPlay = playing
        let doRestart = restartRequested
        if doRestart { restartRequested = false }
        let snap = sequencerSnap
        let degrade = lowRamDegradation
        let rawFx = mixerEffects
        let curKit = kitSamples
        let curBass = bassSamples
        let curMix = mixerState
        let curChokes = padChokeGroups
        let curBassVol = bassVolume
        let kitScale = kitSampleRateScale
        let bassScale = bassSampleRateScale
        stateLock.unlock()

        for hit in pads {
            spawnDrumVoice(hit.instrument, velocity: hit.velocity, kit: curKit, mix: curMix, chokes: curChokes, kitScale: kitScale, degrade: degrade)
        }
        for b in basses {
            let liveStep = isPlay ? currentStepValue : -1
            spawnBassVoice(b.midiNote, velocity: b.velocity, snap: snap, liveStep: liveStep, bassMap: curBass, bassVol: curBassVol, bassScale: bassScale, degrade: degrade)
        }
        for rMidi in releases {
            releaseBassVoices(rMidi)
        }

        if isPlay && (!wasPlaying || doRestart) {
            stepIndex = 0
            barCounter = 0
            songSectionIndex = 0
            songBarInSection = 0
            framesUntilNextStep = 0.0
            activeFillThisBar = false
        }
        wasPlaying = isPlay

        var effectiveFx = rawFx
        if degrade && (rawFx.reverbMix > 0 || rawFx.delayMix > 0) {
            effectiveFx.reverbMix = 0
            effectiveFx.delayMix = 0
        }
        let stepMult = degrade ? 2.0 : 1.0
        let bpm = snap?.bpm ?? 120

        for frame in 0..<frameCount {
            if isPlay, let snap {
                if framesUntilNextStep <= 0.0 {
                    let resolved = resolvePlaybackTarget(snap)
                    let activePreset = resolved.preset
                    let activeSlot = resolved.slot
                    activeFillThisBar = resolved.fillActive

                    let pattern = activePreset.patternFor(activeSlot)
                    let stepCount = max(pattern.stepCount, 1)
                    let safeStep = stepIndex % stepCount

                    triggerStep(pattern: pattern, step: safeStep, timeSig: activePreset.timeSignature, kit: curKit, mix: curMix, chokes: curChokes, kitScale: kitScale, bassMap: curBass, bassVol: curBassVol, bassScale: bassScale, degrade: degrade)

                    if snap.metronomeEnabled {
                        let spb = max(activePreset.timeSignature.stepsPerBeat, 1)
                        if safeStep % spb == 0 {
                            allocateVoice(
                                samples: safeStep == 0 ? metroAccent : metroNormal,
                                pitchRate: 1.0,
                                gainL: safeStep == 0 ? 0.55 : 0.35,
                                gainR: safeStep == 0 ? 0.55 : 0.35,
                                chokeGroup: 0,
                                degrade: degrade
                            )
                        }
                    }

                    currentStepValue = safeStep
                    let cbStep = safeStep
                    let cbBar = barCounter
                    let cbSlot = activeSlot
                    let cbFill = activeFillThisBar
                    let cbSongIdx = songSectionIndex
                    onStepChanged(cbStep, cbBar, cbSlot, cbFill, cbSongIdx)

                    let baseStepFrames = stepDurationFrames(bpm: snap.bpm)
                    let swingOffset = Double(min(max(snap.swing, 0.0), 0.70) * 0.45) * baseStepFrames
                    let stepDur = (safeStep % 2 == 0) ? (baseStepFrames + swingOffset) : max(baseStepFrames - swingOffset, baseStepFrames * 0.25)
                    framesUntilNextStep += stepDur

                    stepIndex = (safeStep + 1) % stepCount
                    if stepIndex == 0 {
                        barCounter += 1
                        activeFillThisBar = false
                        stateLock.lock()
                        fillRequested = false
                        stateLock.unlock()

                        if snap.songMode && !snap.songSections.isEmpty {
                            let sec = snap.songSections[songSectionIndex % snap.songSections.count]
                            songBarInSection += 1
                            if songBarInSection >= max(sec.bars, 1) {
                                songBarInSection = 0
                                songSectionIndex = (songSectionIndex + 1) % snap.songSections.count
                            }
                        }
                    }
                }
                framesUntilNextStep -= 1.0
            }

            if degrade && (frame & 1) == 1 {
                outBufL[frame] = heldOutL
                outBufR[frame] = heldOutR
                continue
            }

            var outL: Float = 0
            var outR: Float = 0
            for v in voices {
                if !v.active { continue }
                let posInt = Int(v.position)
                if posInt >= v.samples.count - 1 {
                    v.active = false
                    continue
                }
                var sample: Float
                if degrade {
                    sample = v.samples[posInt]
                } else {
                    let frac = Float(v.position - Double(posInt))
                    let s0 = v.samples[posInt]
                    let s1 = v.samples[posInt + 1]
                    sample = s0 + (s1 - s0) * frac
                }

                if v.attackGain < 1.0 {
                    v.attackGain = min(v.attackGain + v.attackIncrement * Float(stepMult), 1.0)
                    sample *= v.attackGain
                }

                if v.choking {
                    v.chokeGain -= v.chokeRate * Float(stepMult)
                    if v.chokeGain <= 0.0 {
                        v.active = false
                        continue
                    }
                    sample *= v.chokeGain
                }

                outL += sample * v.gainL
                outR += sample * v.gainR
                v.position += v.pitchRate * stepMult
            }

            fxProcessor.processSample(outL, outR, fx: effectiveFx, bpm: bpm)
            let softL = tanh(fxProcessor.outL)
            let softR = tanh(fxProcessor.outR)
            heldOutL = softL
            heldOutR = softR
            outBufL[frame] = softL
            outBufR[frame] = softR
        }
    }

    private func resolvePlaybackTarget(_ snap: SequencerSnapshot) -> (preset: DrumPreset, slot: PatternSlot, fillActive: Bool) {
        stateLock.lock()
        let fillReq = fillRequested
        stateLock.unlock()

        if snap.songMode && !snap.songSections.isEmpty {
            let section = snap.songSections[songSectionIndex % snap.songSections.count]
            let preset = snap.songPresetsById[section.presetId] ?? snap.preset
            let isLastBar = songBarInSection == (max(section.bars, 1) - 1)
            let useFill = (section.playFillOnLastBar && isLastBar) || fillReq || activeFillThisBar
            return (preset, useFill ? .FILL : section.slot, useFill)
        }

        let autoFill = snap.autoFillEvery4Bars && ((barCounter + 1) % 4 == 0)
        let useFill = activeFillThisBar || fillReq || (autoFill && stepIndex == 0)
        return (snap.preset, useFill ? .FILL : snap.baseSlot, useFill)
    }

    private func stepDurationFrames(bpm: Int) -> Double {
        let safeBpm = Double(min(max(bpm, 40), 240))
        let sixteenthSeconds = (60.0 / safeBpm) / 4.0
        return max(sixteenthSeconds * Double(Self.sampleRate), 256.0)
    }

    private func nextHumanizeFactor() -> Float {
        var x = humanizeSeed
        x ^= x << 13
        x ^= x >> 17
        x ^= x << 5
        humanizeSeed = x
        let norm = (Float(x & 0xFFFF) / 65535.0) * 2.0 - 1.0
        return 1.0 + norm * 0.055
    }

    private func beatBassExpression(pattern: StepPattern, step: Int, timeSig: TimeSignature) -> (Float, Float) {
        let count = max(pattern.stepCount, 1)
        let safeStep = ((step % count) + count) % count
        let kickVel = pattern.velocityAt(.KICK, step: safeStep)
        let snareVel = pattern.velocityAt(.SNARE, step: safeStep)
        let crashVel = pattern.velocityAt(.CRASH, step: safeStep)
        let hasStrongAccent = kickVel >= StepVelocity.accent || snareVel >= StepVelocity.accent || crashVel >= StepVelocity.accent
        var hasAnyDrum = false
        for inst in DrumInstrument.allCases {
            if pattern.velocityAt(inst, step: safeStep) > 0 {
                hasAnyDrum = true
                break
            }
        }
        let spb = max(timeSig.stepsPerBeat, 1)
        if safeStep == 0 || hasStrongAccent {
            return (1.12, 1.5)
        } else if safeStep % spb == 0 || (safeStep % 2 == 0 && hasAnyDrum) {
            return (0.88, 6.5)
        } else {
            return (0.62, 18.0)
        }
    }

    private func triggerStep(
        pattern: StepPattern,
        step: Int,
        timeSig: TimeSignature,
        kit: [DrumInstrument: [Float]],
        mix: [DrumInstrument: ChannelMix],
        chokes: [DrumInstrument: Int],
        kitScale: Double,
        bassMap: [Int: [Float]],
        bassVol: Float,
        bassScale: Double,
        degrade: Bool
    ) {
        for inst in DrumInstrument.allCases {
            let velLevel = pattern.velocityAt(inst, step: step)
            if velLevel > 0 {
                let baseGain = StepVelocity.toGain(velLevel)
                let gain = min(max(baseGain * nextHumanizeFactor(), 0.08), 1.0)
                spawnDrumVoice(inst, velocity: gain, kit: kit, mix: mix, chokes: chokes, kitScale: kitScale, degrade: degrade)
            }
        }
        if let bassMidi = pattern.bassNotes[step] {
            let (velScale, attackMs) = beatBassExpression(pattern: pattern, step: step, timeSig: timeSig)
            spawnBassVoiceWithExpr(bassMidi, velocity: min(max(0.90 * velScale, 0.25), 1.15), attackMs: attackMs, bassMap: bassMap, bassVol: bassVol, bassScale: bassScale, degrade: degrade)
        }
    }

    private func releaseBassVoices(_ midiNote: Int) {
        for v in voices {
            if v.active && v.chokeGroup == Self.bassChokeGroup && v.midiNote == midiNote && !v.choking {
                v.choking = true
                v.chokeRate = 0.00045 // ~50 ms natural bass release
            }
        }
    }

    private func spawnBassVoice(
        _ midiNote: Int,
        velocity: Float,
        snap: SequencerSnapshot?,
        liveStep: Int,
        bassMap: [Int: [Float]],
        bassVol: Float,
        bassScale: Double,
        degrade: Bool
    ) {
        let velScale: Float
        let attackMs: Float
        if let snap, liveStep >= 0 {
            let pat = snap.preset.patternFor(snap.baseSlot)
            (velScale, attackMs) = beatBassExpression(pattern: pat, step: liveStep, timeSig: snap.preset.timeSignature)
        } else {
            velScale = 1.0
            attackMs = 2.5
        }
        spawnBassVoiceWithExpr(midiNote, velocity: min(max(velocity * velScale, 0.20), 1.18), attackMs: attackMs, bassMap: bassMap, bassVol: bassVol, bassScale: bassScale, degrade: degrade)
    }

    private func spawnBassVoiceWithExpr(
        _ midiNote: Int,
        velocity: Float,
        attackMs: Float,
        bassMap: [Int: [Float]],
        bassVol: Float,
        bassScale: Double,
        degrade: Bool
    ) {
        guard let samples = bassMap[midiNote], samples.count >= 2 else { return }
        for v in voices {
            if v.active && v.chokeGroup == Self.bassChokeGroup {
                v.choking = true
                v.chokeRate = 0.005
            }
        }
        let gain = min(max(velocity * bassVol, 0.0), 1.45)
        allocateVoice(samples: samples, pitchRate: bassScale, gainL: gain, gainR: gain, chokeGroup: Self.bassChokeGroup, midiNote: midiNote, attackMs: attackMs, degrade: degrade)
    }

    private func spawnDrumVoice(
        _ instrument: DrumInstrument,
        velocity: Float,
        kit: [DrumInstrument: [Float]],
        mix: [DrumInstrument: ChannelMix],
        chokes: [DrumInstrument: Int],
        kitScale: Double,
        degrade: Bool
    ) {
        let anySolo = mix.values.contains(where: { $0.solo })
        let ch = mix[instrument] ?? ChannelMix()
        if ch.muted || (anySolo && !ch.solo) { return }
        guard let samples = kit[instrument], samples.count >= 2 else { return }

        let activeChoke = chokes[instrument] ?? instrument.chokeGroup
        if activeChoke != 0 {
            for v in voices {
                if v.active && v.chokeGroup == activeChoke {
                    v.choking = true
                    v.chokeRate = 0.005
                }
            }
        }

        let gain = min(max(velocity * ch.volume, 0.0), 1.5)
        let panNorm = Double((min(max(ch.pan, -1.0), 1.0) + 1.0) * 0.5) * (.pi / 2.0)
        let gainL = gain * Float(cos(panNorm))
        let gainR = gain * Float(sin(panNorm))
        let pitchRate = pow(2.0, Double(min(max(ch.pitchSemitones, -12.0), 12.0)) / 12.0) * kitScale

        allocateVoice(samples: samples, pitchRate: pitchRate, gainL: gainL, gainR: gainR, chokeGroup: activeChoke, degrade: degrade)
    }

    private func allocateVoice(
        samples: [Float],
        pitchRate: Double,
        gainL: Float,
        gainR: Float,
        chokeGroup: Int,
        midiNote: Int = -1,
        attackMs: Float = 0,
        degrade: Bool
    ) {
        let limit = degrade ? Self.lowRamMaxVoices : Self.maxVoices
        var target: Voice? = nil
        for i in 0..<limit {
            let idx = (voiceCursor + i) % limit
            if !voices[idx].active {
                target = voices[idx]
                voiceCursor = (idx + 1) % limit
                break
            }
        }
        let v = target ?? {
            let idx = voiceCursor % limit
            voiceCursor = (idx + 1) % limit
            return voices[idx]
        }()

        let attackFrames = Int(attackMs * Float(Self.sampleRate) / 1000.0)
        v.active = true
        v.samples = samples
        v.position = 0.0
        v.pitchRate = pitchRate
        v.gainL = gainL
        v.gainR = gainR
        v.chokeGroup = chokeGroup
        v.midiNote = midiNote
        v.choking = false
        v.chokeGain = 1.0
        v.chokeRate = 0.005
        if attackFrames > 1 {
            v.attackGain = 0.0
            v.attackIncrement = 1.0 / Float(attackFrames)
        } else {
            v.attackGain = 1.0
            v.attackIncrement = 1.0
        }
    }
}
