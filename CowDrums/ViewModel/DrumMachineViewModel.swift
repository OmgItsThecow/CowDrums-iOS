import Combine
import Foundation
import os
import UIKit

enum CowMode: String, CaseIterable, Identifiable {
    case presets, pads, sequencer, bass, song

    var id: String { rawValue }

    var title: String {
        switch self {
        case .presets: return "Presets"
        case .pads: return "Pads"
        case .sequencer: return "Sequencer"
        case .bass: return "Bass"
        case .song: return "Song"
        }
    }

    var sfSymbol: String {
        switch self {
        case .presets: return "music.note.list"
        case .pads: return "square.grid.3x3.fill"
        case .sequencer: return "square.grid.4x3.fill"
        case .bass: return "pianokeys"
        case .song: return "list.bullet.rectangle"
        }
    }
}

@MainActor
final class DrumMachineViewModel: ObservableObject {
    @Published var allPresets: [DrumPreset]
    @Published var activePreset: DrumPreset
    @Published var selectedSlot: PatternSlot = .MAIN_A
    @Published var playingSlot: PatternSlot = .MAIN_A
    @Published var bpm: Int
    @Published var swing: Float
    @Published var isPlaying = false
    @Published var fillActive = false
    @Published var autoFillEvery4Bars = false
    @Published var metronomeEnabled = false
    @Published var liveRecordEnabled = false
    @Published var lockKitOnPresetChange = false

    @Published var activeKit: BuiltInKit = .ROOM
    @Published var isLoadingSound = false
    @Published var bassPreset: BassPreset = .FINGERED_BASS
    @Published var bassVolume: Float = 0.80

    @Published var mixer: [DrumInstrument: ChannelMix] = Dictionary(uniqueKeysWithValues: DrumInstrument.allCases.map { ($0, ChannelMix()) })
    @Published var mixerEffects = MixerEffects()
    @Published var padConfigs: [DrumInstrument: PadConfig] = Dictionary(uniqueKeysWithValues: DrumInstrument.allCases.map {
        ($0, PadConfig(chokeGroup: $0.chokeGroup, midiInputNote: $0.gmNote))
    })

    @Published var padGridLayout: PadGridLayout = .GRID_4X3
    @Published var padGridPage: Int = 0
    @Published var songMode = false
    @Published var songSections: [SongSection] = []
    @Published var activeSongSectionIndex = 0
    @Published var playbackStep: Int = -1
    @Published var lastFlashedPad: DrumInstrument? = nil
    @Published var padFlashNonce: Int = 0

    private let repo = PresetRepository()
    private var kitCache: [BuiltInKit: [DrumInstrument: [Float]]] = [:]
    private var kitCacheSampleRate: [BuiltInKit: Int] = [:]
    private var bassCache: [BassPreset: [Int: [Float]]] = [:]
    private var bassCacheSampleRate: [BassPreset: Int] = [:]
    private var lowRamDegradation = false
    private var osMemoryWarning = false
    private var tapTimestamps: [TimeInterval] = []

    private var audioEngine: DrumAudioEngine!
    private let midiManager = CoreMidiManager()
    private var memoryTimer: Timer?
    private var memWarningObserver: NSObjectProtocol?

    init() {
        let bundled = repo.loadBundledPresets()
        let custom = repo.loadCustomPresets()
        let merged = custom + bundled
        let first = merged.first!

        self.allPresets = merged
        self.activePreset = first
        self.bpm = first.bpm
        self.swing = first.swing
        self.activeKit = first.recommendedKit
        self.songSections = repo.loadSongSections()

        self.audioEngine = DrumAudioEngine { [weak self] step, _, slot, fill, songIdx in
            DispatchQueue.main.async {
                guard let self else { return }
                self.playbackStep = step
                if self.playingSlot != slot { self.playingSlot = slot }
                if self.fillActive != fill { self.fillActive = fill }
                if self.activeSongSectionIndex != songIdx { self.activeSongSectionIndex = songIdx }
            }
        }

        audioEngine.setMixerState(mixer)
        audioEngine.setMixerEffects(mixerEffects)
        audioEngine.setBassVolume(bassVolume)
        pushSequencerSnapshot()
        audioEngine.startEngine()

        setupMidi()
        setupMemoryMonitoring()
        loadInitialSamples()
    }

    deinit {
        memoryTimer?.invalidate()
        if let obs = memWarningObserver {
            NotificationCenter.default.removeObserver(obs)
        }
        midiManager.stop()
        audioEngine.stopEngine()
    }

    // MARK: - Initial Load & Silent Low-RAM Monitoring

    private func loadInitialSamples() {
        let kit = activeKit
        let bass = bassPreset
        let targetRate = currentTargetSampleRate()
        isLoadingSound = true
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            let sf2 = self.repo.loadBundledSf2Data()
            let kitSamples: [DrumInstrument: [Float]]
            if let sf2 {
                let loaded = SoundFont2Parser.loadKitSamples(data: sf2, bank: 128, preset: kit.sf2Preset, applyLoFi: kit.applyLoFiFilter, targetSampleRate: targetRate)
                kitSamples = loaded.isEmpty ? BuiltInKitSynthesizer.renderKit(kit) : loaded
            } else {
                kitSamples = BuiltInKitSynthesizer.renderKit(kit)
            }
            let bassSamples: [Int: [Float]]
            if let sf2 {
                bassSamples = SoundFont2Parser.loadBassNotes(data: sf2, bank: bass.bank, preset: bass.gmProgram, targetSampleRate: targetRate)
            } else {
                bassSamples = [:]
            }
            DispatchQueue.main.async {
                self.kitCache[kit] = kitSamples
                self.kitCacheSampleRate[kit] = targetRate
                self.audioEngine.setKitSamples(kitSamples, sampleRate: targetRate)

                self.bassCache[bass] = bassSamples
                self.bassCacheSampleRate[bass] = targetRate
                self.audioEngine.setBassSamples(bassSamples, sampleRate: targetRate)
                self.isLoadingSound = false
            }
        }
    }

    private func setupMemoryMonitoring() {
        memWarningObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.osMemoryWarning = true
                self?.evaluateMemoryPressure()
            }
        }
        memoryTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.evaluateMemoryPressure()
            }
        }
    }

    private func currentTargetSampleRate() -> Int {
        lowRamDegradation ? (SoundFont2Parser.sampleRate / 2) : SoundFont2Parser.sampleRate
    }

    @discardableResult
    private func evaluateMemoryPressure() -> Bool {
        let availBytes = Int64(os_proc_available_memory())
        let lowMem = availBytes > 0 && availBytes < 180 * 1024 * 1024
        let recovered = availBytes == 0 || availBytes > 260 * 1024 * 1024
        if recovered { osMemoryWarning = false }

        let shouldDegrade = lowRamDegradation ? !(recovered && !osMemoryWarning) : (lowMem || osMemoryWarning)
        if shouldDegrade != lowRamDegradation {
            lowRamDegradation = shouldDegrade
            audioEngine.setLowRamDegradation(shouldDegrade)
            if shouldDegrade { trimMemoryCaches() }
        } else if shouldDegrade && (kitCache.count > 1 || bassCache.count > 1) {
            trimMemoryCaches()
        }
        return shouldDegrade
    }

    private func trimMemoryCaches() {
        repo.clearMemoryCaches()
        if kitCache.count > 1, let keep = kitCache[activeKit] {
            let keepRate = kitCacheSampleRate[activeKit]
            kitCache.removeAll()
            kitCacheSampleRate.removeAll()
            kitCache[activeKit] = keep
            if let keepRate { kitCacheSampleRate[activeKit] = keepRate }
        }
        if bassCache.count > 1, let keep = bassCache[bassPreset] {
            let keepRate = bassCacheSampleRate[bassPreset]
            bassCache.removeAll()
            bassCacheSampleRate.removeAll()
            bassCache[bassPreset] = keep
            if let keepRate { bassCacheSampleRate[bassPreset] = keepRate }
        }
    }

    // MARK: - CoreMIDI

    private func setupMidi() {
        midiManager.onNoteOn = { [weak self] note, velocity, channel in
            DispatchQueue.main.async {
                guard let self else { return }
                if channel == 9 { // GM Drum Channel 10
                    if let inst = DrumInstrument.allCases.first(where: { (self.padConfigs[$0]?.midiInputNote ?? $0.gmNote) == note }) {
                        self.triggerPad(inst, velocity: velocity)
                    }
                } else if note >= 24 && note <= 59 {
                    self.triggerBassNote(note, velocity: velocity)
                } else if let inst = DrumInstrument.allCases.first(where: { (self.padConfigs[$0]?.midiInputNote ?? $0.gmNote) == note }) {
                    self.triggerPad(inst, velocity: velocity)
                } else if channel == 0 && velocity > 0 {
                    switch note {
                    case 94: self.handleMidiTransport(.playPause)
                    case 93: self.handleMidiTransport(.stop)
                    case 95: self.handleMidiTransport(.record)
                    case 91: self.handleMidiTransport(.rewind)
                    case 92: self.handleMidiTransport(.forward)
                    case 86: self.handleMidiTransport(.cycle)
                    case 89: self.handleMidiTransport(.metronome)
                    default: break
                    }
                }
            }
        }
        midiManager.onNoteOff = { [weak self] note, channel in
            DispatchQueue.main.async {
                guard let self, channel != 9, note >= 24 && note <= 59 else { return }
                self.releaseBassNote(note)
            }
        }
        midiManager.onControlChange = { [weak self] _, cc, value in
            DispatchQueue.main.async {
                guard let self else { return }
                switch cc {
                case 30: self.updateMixerEffects { $0.filterCutoff = value }
                case 31: self.updateMixerEffects { $0.filterResonance = value }
                case 32: self.updateMixerEffects { $0.reverbMix = value }
                case 33: self.updateMixerEffects { $0.delayMix = value }
                case 34: self.updateMixerEffects { $0.delayFeedback = value }
                case 35, 1: self.updateMixerEffects { $0.drive = value }
                case 37, 7: self.updateMixerEffects { $0.masterVolume = value }
                case 115 where value >= 0.5: self.handleMidiTransport(.rewind)
                case 116 where value >= 0.5: self.handleMidiTransport(.forward)
                case 117 where value >= 0.5: self.handleMidiTransport(.stop)
                case 118 where value >= 0.5: self.handleMidiTransport(.playPause)
                case 119 where value >= 0.5: self.handleMidiTransport(.record)
                default: break
                }
            }
        }
        midiManager.onTransport = { [weak self] action in
            DispatchQueue.main.async {
                self?.handleMidiTransport(action)
            }
        }
        midiManager.start()
    }

    private func handleMidiTransport(_ action: MidiTransportAction) {
        switch action {
        case .playPause: togglePlay()
        case .start: if !isPlaying { togglePlay() }
        case .stop: stopPlayback()
        case .record: toggleLiveRecord()
        case .rewind: stepBuiltInKit(-1)
        case .forward: stepBuiltInKit(1)
        case .cycle: autoFillEvery4Bars.toggle(); pushSequencerSnapshot()
        case .metronome: toggleMetronome()
        }
    }

    // MARK: - Transport & Presets

    func togglePlay() {
        let next = !isPlaying
        isPlaying = next
        if !next { playbackStep = -1 }
        audioEngine.setPlaying(next, restart: next)
    }

    func stopPlayback() {
        isPlaying = false
        fillActive = false
        playbackStep = -1
        audioEngine.setPlaying(false)
    }

    func selectPreset(_ preset: DrumPreset, autoPlay: Bool = true) {
        activePreset = preset
        bpm = preset.bpm
        swing = preset.swing
        selectedSlot = .MAIN_A
        songMode = false
        if !lockKitOnPresetChange && preset.recommendedKit != activeKit {
            selectBuiltInKit(preset.recommendedKit)
        }
        pushSequencerSnapshot()
        if autoPlay {
            isPlaying = true
            audioEngine.setPlaying(true, restart: true)
        }
    }

    func setBpm(_ newBpm: Int) {
        bpm = min(max(newBpm, 40), 240)
        pushSequencerSnapshot()
    }

    func tapTempo() {
        let now = Date().timeIntervalSince1970
        if let last = tapTimestamps.last, (now - last) > 2.2 {
            tapTimestamps.removeAll()
        }
        tapTimestamps.append(now)
        if tapTimestamps.count > 6 { tapTimestamps.removeFirst() }
        if tapTimestamps.count >= 2 {
            var diffs: [TimeInterval] = []
            for i in 1..<tapTimestamps.count {
                diffs.append(tapTimestamps[i] - tapTimestamps[i - 1])
            }
            let avg = diffs.reduce(0, +) / Double(diffs.count)
            if avg > 0.1 {
                setBpm(Int((60.0 / avg).rounded()))
            }
        }
    }

    func setSwing(_ newSwing: Float) {
        swing = min(max(newSwing, 0.0), 0.70)
        pushSequencerSnapshot()
    }

    func selectSlot(_ slot: PatternSlot) {
        selectedSlot = slot
        pushSequencerSnapshot()
    }

    func triggerFill() {
        audioEngine.requestFill()
        fillActive = true
    }

    func toggleMetronome() {
        metronomeEnabled.toggle()
        pushSequencerSnapshot()
    }

    func toggleLiveRecord() {
        liveRecordEnabled.toggle()
    }

    func clearActiveSlot() {
        let cleared = activePreset.patternFor(selectedSlot).cleared()
        activePreset = activePreset.withPattern(selectedSlot, cleared)
        pushSequencerSnapshot()
    }

    func toggleBarLength() {
        let cur = activePreset.patternFor(selectedSlot)
        let base = activePreset.timeSignature.stepsPerBar
        let nextLen = cur.stepCount <= base ? base * 2 : base
        activePreset = activePreset.withPattern(selectedSlot, cur.resized(to: nextLen))
        pushSequencerSnapshot()
    }

    // MARK: - Pad Grid & Finger Drumming

    func setPadGridLayout(_ layout: PadGridLayout) {
        padGridLayout = layout
        let totalPages = max(1, (DrumInstrument.allCases.count + layout.perPage - 1) / layout.perPage)
        padGridPage = min(max(padGridPage, 0), totalPages - 1)
    }

    func stepPadGridPage(_ delta: Int) {
        let totalPages = max(1, (DrumInstrument.allCases.count + padGridLayout.perPage - 1) / padGridLayout.perPage)
        padGridPage = (padGridPage + delta + totalPages) % totalPages
    }

    func triggerPad(_ instrument: DrumInstrument, velocity: Float = 0.92) {
        audioEngine.triggerPad(instrument, velocity: velocity)
        lastFlashedPad = instrument
        padFlashNonce &+= 1
        if liveRecordEnabled && isPlaying && !songMode {
            let step = audioEngine.currentStep()
            if step >= 0 {
                let vel = velocity > 0.85 ? StepVelocity.accent : (velocity > 0.50 ? StepVelocity.medium : StepVelocity.soft)
                let updated = activePreset.patternFor(selectedSlot).withVelocity(instrument, step: step, velocity: vel)
                activePreset = activePreset.withPattern(selectedSlot, updated)
                pushSequencerSnapshot()
            }
        }
    }

    // MARK: - Kits & Per-Pad Sound Swapping

    func stepBuiltInKit(_ delta: Int) {
        let kits = BuiltInKit.allCases
        let curIdx = kits.firstIndex(of: activeKit) ?? 0
        let nextIdx = (curIdx + delta + kits.count) % kits.count
        selectBuiltInKit(kits[nextIdx])
    }

    func selectBuiltInKit(_ kit: BuiltInKit) {
        let isLowRam = evaluateMemoryPressure()
        activeKit = kit
        for inst in DrumInstrument.allCases {
            padConfigs[inst]?.soundGmNote = nil
            padConfigs[inst]?.kitOverride = nil
        }
        if let cached = kitCache[kit] {
            let rate = kitCacheSampleRate[kit] ?? SoundFont2Parser.sampleRate
            audioEngine.setKitSamples(cached, sampleRate: rate)
            return
        }
        isLoadingSound = true
        let targetRate = isLowRam ? (SoundFont2Parser.sampleRate / 2) : SoundFont2Parser.sampleRate
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            let samples: [DrumInstrument: [Float]]
            if let sf2 = self.repo.loadBundledSf2Data() {
                let loaded = SoundFont2Parser.loadKitSamples(data: sf2, bank: 128, preset: kit.sf2Preset, applyLoFi: kit.applyLoFiFilter, targetSampleRate: targetRate)
                samples = loaded.isEmpty ? BuiltInKitSynthesizer.renderKit(kit) : loaded
            } else {
                samples = BuiltInKitSynthesizer.renderKit(kit)
            }
            DispatchQueue.main.async {
                if isLowRam || self.lowRamDegradation {
                    self.kitCache.removeAll()
                    self.kitCacheSampleRate.removeAll()
                }
                self.kitCache[kit] = samples
                self.kitCacheSampleRate[kit] = targetRate
                self.audioEngine.setKitSamples(samples, sampleRate: targetRate)
                self.isLoadingSound = false
            }
        }
    }

    func setPadSound(_ instrument: DrumInstrument, kit: BuiltInKit, gmNote: Int) {
        let targetRate = currentTargetSampleRate()
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self, let sf2 = self.repo.loadBundledSf2Data() else { return }
            let pcm = SoundFont2Parser.loadSingleNoteSample(data: sf2, bank: 128, preset: kit.sf2Preset, midiNote: gmNote, applyLoFi: kit.applyLoFiFilter, targetSampleRate: targetRate)
            guard let pcm else { return }
            DispatchQueue.main.async {
                self.audioEngine.setSinglePadSample(instrument, sample: pcm)
                self.audioEngine.triggerPad(instrument, velocity: 0.92)
                var cfg = self.padConfigs[instrument] ?? PadConfig(chokeGroup: instrument.chokeGroup, midiInputNote: instrument.gmNote)
                cfg.kitOverride = kit
                cfg.soundGmNote = gmNote
                self.padConfigs[instrument] = cfg
            }
        }
    }

    func setPadGmSound(_ instrument: DrumInstrument, gmNote: Int) {
        setPadSound(instrument, kit: padConfigs[instrument]?.kitOverride ?? activeKit, gmNote: gmNote)
    }

    func resetPadSound(_ instrument: DrumInstrument) {
        let kit = activeKit
        let targetRate = currentTargetSampleRate()
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            let pcm: [Float]?
            if let cached = self.kitCache[kit]?[instrument] {
                pcm = cached
            } else if let sf2 = self.repo.loadBundledSf2Data() {
                pcm = SoundFont2Parser.loadSingleNoteSample(data: sf2, bank: 128, preset: kit.sf2Preset, midiNote: instrument.gmNote, applyLoFi: kit.applyLoFiFilter, targetSampleRate: targetRate)
            } else {
                pcm = nil
            }
            guard let pcm else { return }
            DispatchQueue.main.async {
                self.audioEngine.setSinglePadSample(instrument, sample: pcm)
                self.audioEngine.triggerPad(instrument, velocity: 0.92)
                self.padConfigs[instrument]?.kitOverride = nil
                self.padConfigs[instrument]?.soundGmNote = nil
            }
        }
    }

    func setPadChokeGroup(_ instrument: DrumInstrument, group: Int) {
        padConfigs[instrument]?.chokeGroup = group
        let groups = Dictionary(uniqueKeysWithValues: DrumInstrument.allCases.map { ($0, padConfigs[$0]?.chokeGroup ?? $0.chokeGroup) })
        audioEngine.setPadChokeGroups(groups)
    }

    // MARK: - Sequencer Row Helpers

    func cycleStep(_ instrument: DrumInstrument, step: Int) {
        let cur = activePreset.patternFor(selectedSlot)
        let nextVel = StepVelocity.cycle(cur.velocityAt(instrument, step: step))
        activePreset = activePreset.withPattern(selectedSlot, cur.withVelocity(instrument, step: step, velocity: nextVel))
        pushSequencerSnapshot()
    }

    func clearPadRow(_ instrument: DrumInstrument) {
        var pat = activePreset.patternFor(selectedSlot)
        pat.rows.removeValue(forKey: instrument.rawValue)
        activePreset = activePreset.withPattern(selectedSlot, pat)
        pushSequencerSnapshot()
    }

    func fillPadEveryN(_ instrument: DrumInstrument, everyN: Int) {
        var pat = activePreset.patternFor(selectedSlot)
        var row = Array(repeating: 0, count: pat.stepCount)
        for i in stride(from: 0, to: pat.stepCount, by: max(everyN, 1)) {
            row[i] = (i % 4 == 0) ? StepVelocity.accent : StepVelocity.medium
        }
        pat.rows[instrument.rawValue] = row
        activePreset = activePreset.withPattern(selectedSlot, pat)
        pushSequencerSnapshot()
    }

    func humanizePadRow(_ instrument: DrumInstrument) {
        var pat = activePreset.patternFor(selectedSlot)
        guard var row = pat.rows[instrument.rawValue] else { return }
        for i in 0..<row.count where row[i] > 0 {
            row[i] = (i % 4 == 0) ? StepVelocity.accent : [StepVelocity.soft, StepVelocity.medium, StepVelocity.accent].randomElement()!
        }
        pat.rows[instrument.rawValue] = row
        activePreset = activePreset.withPattern(selectedSlot, pat)
        pushSequencerSnapshot()
    }

    // MARK: - Expressive Bass

    func selectBassPreset(_ preset: BassPreset) {
        let isLowRam = evaluateMemoryPressure()
        bassPreset = preset
        if let cached = bassCache[preset] {
            let rate = bassCacheSampleRate[preset] ?? SoundFont2Parser.sampleRate
            audioEngine.setBassSamples(cached, sampleRate: rate)
            return
        }
        isLoadingSound = true
        let targetRate = isLowRam ? (SoundFont2Parser.sampleRate / 2) : SoundFont2Parser.sampleRate
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self, let sf2 = self.repo.loadBundledSf2Data() else { return }
            let samples = SoundFont2Parser.loadBassNotes(data: sf2, bank: preset.bank, preset: preset.gmProgram, targetSampleRate: targetRate)
            DispatchQueue.main.async {
                if isLowRam || self.lowRamDegradation {
                    self.bassCache.removeAll()
                    self.bassCacheSampleRate.removeAll()
                }
                self.bassCache[preset] = samples
                self.bassCacheSampleRate[preset] = targetRate
                self.audioEngine.setBassSamples(samples, sampleRate: targetRate)
                self.isLoadingSound = false
            }
        }
    }

    func stepBassPreset(_ delta: Int) {
        let all = BassPreset.allCases
        let idx = all.firstIndex(of: bassPreset) ?? 0
        selectBassPreset(all[(idx + delta + all.count) % all.count])
    }

    func setBassVolume(_ vol: Float) {
        bassVolume = min(max(vol, 0.0), 1.25)
        audioEngine.setBassVolume(bassVolume)
    }

    func triggerBassNote(_ midiNote: Int, velocity: Float = 0.92) {
        audioEngine.triggerBassNote(midiNote, velocity: velocity)
        if liveRecordEnabled && isPlaying && !songMode {
            let step = audioEngine.currentStep()
            if step >= 0 {
                let updated = activePreset.patternFor(selectedSlot).withBassNote(step: step, midiNote: midiNote)
                activePreset = activePreset.withPattern(selectedSlot, updated)
                pushSequencerSnapshot()
            }
        }
    }

    func releaseBassNote(_ midiNote: Int) {
        audioEngine.releaseBassNote(midiNote)
    }

    func clearBassPattern() {
        let cleared = activePreset.patternFor(selectedSlot).clearBass()
        activePreset = activePreset.withPattern(selectedSlot, cleared)
        pushSequencerSnapshot()
    }

    // MARK: - Mixer & Master FX

    func updateChannelMix(_ instrument: DrumInstrument, transform: (inout ChannelMix) -> Void) {
        var ch = mixer[instrument] ?? ChannelMix()
        transform(&ch)
        mixer[instrument] = ch
        audioEngine.setMixerState(mixer)
    }

    func updateMixerEffects(_ transform: (inout MixerEffects) -> Void) {
        var fx = mixerEffects
        transform(&fx)
        mixerEffects = fx
        audioEngine.setMixerEffects(fx)
    }

    // MARK: - Song Mode

    func addCurrentToSong() {
        let sec = SongSection(presetId: activePreset.id, presetName: activePreset.name, slot: selectedSlot, bars: 4, playFillOnLastBar: true)
        songSections.append(sec)
        repo.saveSongSections(songSections)
        pushSequencerSnapshot()
    }

    func removeSongSection(id: String) {
        songSections.removeAll { $0.id == id }
        repo.saveSongSections(songSections)
        pushSequencerSnapshot()
    }

    func playSong() {
        guard !songSections.isEmpty else { return }
        songMode = true
        pushSequencerSnapshot()
        isPlaying = true
        audioEngine.setPlaying(true, restart: true)
    }

    private func pushSequencerSnapshot() {
        let byId = Dictionary(uniqueKeysWithValues: allPresets.map { ($0.id, $0) })
        let snap = DrumAudioEngine.SequencerSnapshot(
            preset: activePreset,
            baseSlot: selectedSlot,
            bpm: bpm,
            swing: swing,
            metronomeEnabled: metronomeEnabled,
            autoFillEvery4Bars: autoFillEvery4Bars,
            songMode: songMode,
            songSections: songSections,
            songPresetsById: byId
        )
        audioEngine.updateSequencerState(snap)
    }

    // MARK: - Export & Custom WAV Import

    func exportActivePatternWav(bars: Int = 2) -> URL? {
        let samples = kitCache[activeKit] ?? BuiltInKitSynthesizer.renderKit(activeKit)
        let data = AudioMidiExporter.exportPatternToWav(
            preset: activePreset,
            slot: selectedSlot,
            bpm: bpm,
            swing: swing,
            bars: bars,
            kitSamples: samples,
            mixer: mixer
        )
        let safeName = activePreset.id.replacingOccurrences(of: " ", with: "_")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(safeName)_\(selectedSlot.rawValue.lowercased()).wav")
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    func exportActivePatternMidi(bars: Int = 2) -> URL? {
        let data = AudioMidiExporter.exportPatternToMidi(
            preset: activePreset,
            slot: selectedSlot,
            bpm: bpm,
            swing: swing,
            bars: bars
        )
        let safeName = activePreset.id.replacingOccurrences(of: " ", with: "_")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(safeName)_\(selectedSlot.rawValue.lowercased()).mid")
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    @discardableResult
    func loadCustomWavSample(for instrument: DrumInstrument, from url: URL) -> Bool {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url),
              let pcm = WavSampleLoader.decodeWavToMono44k(data: data) else {
            return false
        }
        audioEngine.setSinglePadSample(instrument, sample: pcm)
        audioEngine.triggerPad(instrument, velocity: 0.92)
        return true
    }
}
