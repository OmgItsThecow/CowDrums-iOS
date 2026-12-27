import Foundation

/// Offline WAV (44.1 kHz 16-bit stereo PCM) and Standard MIDI File (Format 0, GM Channel 10) exporter.
enum AudioMidiExporter {

    private static let sampleRate: Int = BuiltInKitSynthesizer.sampleRate
    private static let tpqn: Int = 480

    static func exportPatternToWav(
        preset: DrumPreset,
        slot: PatternSlot,
        bpm: Int,
        swing: Float,
        bars: Int = 2,
        kitSamples: [DrumInstrument: [Float]],
        mixer: [DrumInstrument: ChannelMix]
    ) -> Data {
        let pattern = preset.patternFor(slot)
        let stepCount = max(pattern.stepCount, 1)
        let safeBpm = Double(min(max(bpm, 40), 240))
        let baseStepFrames = (60.0 / safeBpm / 4.0) * Double(sampleRate)
        let swingOffset = Double(min(max(swing, 0.0), 0.70) * 0.45) * baseStepFrames

        let safeBars = max(bars, 1)
        let totalSteps = stepCount * safeBars
        var stepStartFrames = [Int](repeating: 0, count: totalSteps + 1)
        var cursor = 0.0
        for i in 0..<totalSteps {
            stepStartFrames[i] = Int(cursor.rounded())
            let stepInBar = i % stepCount
            let dur = stepInBar % 2 == 0
                ? baseStepFrames + swingOffset
                : max(baseStepFrames - swingOffset, baseStepFrames * 0.25)
            cursor += dur
        }
        let tailFrames = Int(Double(sampleRate) * 1.2)
        let totalFrames = Int(cursor.rounded()) + tailFrames
        stepStartFrames[totalSteps] = Int(cursor.rounded())

        var mixL = [Float](repeating: 0, count: totalFrames)
        var mixR = [Float](repeating: 0, count: totalFrames)
        let anySolo = mixer.values.contains { $0.solo }

        var chokeTimes: [Int] = []
        for i in 0..<totalSteps {
            let step = i % stepCount
            if pattern.velocityAt(.CHH, step: step) > 0 {
                chokeTimes.append(stepStartFrames[i])
            }
        }

        for i in 0..<totalSteps {
            let step = i % stepCount
            let startFrame = stepStartFrames[i]
            for inst in DrumInstrument.allCases {
                let velLevel = pattern.velocityAt(inst, step: step)
                if velLevel <= 0 { continue }
                let ch = mixer[inst] ?? ChannelMix()
                if ch.muted || (anySolo && !ch.solo) { continue }
                guard let samples = kitSamples[inst], samples.count >= 2 else { continue }

                let gain = min(max(StepVelocity.toGain(velLevel) * ch.volume, 0.0), 1.5)
                let panNorm = Double((min(max(ch.pan, -1.0), 1.0) + 1.0) * 0.5) * (.pi / 2.0)
                let gainL = gain * Float(cos(panNorm))
                let gainR = gain * Float(sin(panNorm))
                let pitchRate = pow(2.0, Double(min(max(ch.pitchSemitones, -12.0), 12.0)) / 12.0)

                let nextChokeFrame: Int = inst == .OHH
                    ? (chokeTimes.first(where: { $0 > startFrame }) ?? Int.max)
                    : Int.max

                var pos = 0.0
                var frame = startFrame
                while frame < totalFrames {
                    let idx = Int(pos)
                    if idx + 1 >= samples.count { break }
                    let frac = Float(pos - Double(idx))
                    var s = samples[idx] + (samples[idx + 1] - samples[idx]) * frac
                    if frame >= nextChokeFrame {
                        let fade = 1.0 - Float(frame - nextChokeFrame) / 220.0
                        if fade <= 0.0 { break }
                        s *= fade
                    }
                    mixL[frame] += s * gainL
                    mixR[frame] += s * gainR
                    pos += pitchRate
                    frame += 1
                }
            }
        }

        let dataBytes = totalFrames * 4
        var out = Data(capacity: 44 + dataBytes)
        out.append(contentsOf: Array("RIFF".utf8))
        appendUInt32LE(&out, UInt32(36 + dataBytes))
        out.append(contentsOf: Array("WAVE".utf8))
        out.append(contentsOf: Array("fmt ".utf8))
        appendUInt32LE(&out, 16)
        appendUInt16LE(&out, 1)
        appendUInt16LE(&out, 2)
        appendUInt32LE(&out, UInt32(sampleRate))
        appendUInt32LE(&out, UInt32(sampleRate * 4))
        appendUInt16LE(&out, 4)
        appendUInt16LE(&out, 16)
        out.append(contentsOf: Array("data".utf8))
        appendUInt32LE(&out, UInt32(dataBytes))

        for f in 0..<totalFrames {
            let l = Int16(max(min(Int((tanh(Double(mixL[f]) * 0.85) * 32767.0)), 32767), -32768))
            let r = Int16(max(min(Int((tanh(Double(mixR[f]) * 0.85) * 32767.0)), 32767), -32768))
            appendUInt16LE(&out, UInt16(bitPattern: l))
            appendUInt16LE(&out, UInt16(bitPattern: r))
        }
        return out
    }

    static func exportPatternToMidi(
        preset: DrumPreset,
        slot: PatternSlot,
        bpm: Int,
        swing: Float,
        bars: Int = 2
    ) -> Data {
        let pattern = preset.patternFor(slot)
        let stepCount = max(pattern.stepCount, 1)
        let baseStepTicks = tpqn / 4
        let swingTicks = Int((Double(min(max(swing, 0.0), 0.70)) * 0.45 * Double(baseStepTicks)).rounded())

        struct MidiEvent {
            let tick: Int
            let bytes: [UInt8]
        }

        var events: [MidiEvent] = []
        let usPerQuarter = Int((60_000_000.0 / Double(min(max(bpm, 40), 240))).rounded())
        events.append(MidiEvent(tick: 0, bytes: [
            0xFF, 0x51, 0x03,
            UInt8((usPerQuarter >> 16) & 0xFF),
            UInt8((usPerQuarter >> 8) & 0xFF),
            UInt8(usPerQuarter & 0xFF)
        ]))

        var tickCursor = 0
        let totalSteps = stepCount * max(bars, 1)
        for i in 0..<totalSteps {
            let step = i % stepCount
            for inst in DrumInstrument.allCases {
                let velLevel = pattern.velocityAt(inst, step: step)
                if velLevel <= 0 { continue }
                let midiVel: UInt8
                switch velLevel {
                case StepVelocity.soft: midiVel = 52
                case StepVelocity.medium: midiVel = 94
                default: midiVel = 124
                }
                let note = UInt8(inst.gmNote)
                events.append(MidiEvent(tick: tickCursor, bytes: [0x99, note, midiVel]))
                events.append(MidiEvent(tick: tickCursor + 40, bytes: [0x89, note, 0]))
            }
            let dur = step % 2 == 0
                ? baseStepTicks + swingTicks
                : max(baseStepTicks - swingTicks, 30)
            tickCursor += dur
        }

        events.sort { $0.tick < $1.tick }

        var trackBytes: [UInt8] = []
        var lastTick = 0
        for ev in events {
            let delta = max(ev.tick - lastTick, 0)
            writeVarLen(&trackBytes, value: delta)
            trackBytes.append(contentsOf: ev.bytes)
            lastTick = ev.tick
        }
        writeVarLen(&trackBytes, value: 0)
        trackBytes.append(contentsOf: [0xFF, 0x2F, 0x00])

        var out = Data()
        out.append(contentsOf: Array("MThd".utf8))
        appendUInt32BE(&out, 6)
        appendUInt16BE(&out, 0)
        appendUInt16BE(&out, 1)
        appendUInt16BE(&out, UInt16(tpqn))
        out.append(contentsOf: Array("MTrk".utf8))
        appendUInt32BE(&out, UInt32(trackBytes.count))
        out.append(contentsOf: trackBytes)
        return out
    }

    private static func writeVarLen(_ out: inout [UInt8], value: Int) {
        var v = value
        var buffer = v & 0x7F
        while true {
            v >>= 7
            if v <= 0 { break }
            buffer = (buffer << 8) | ((v & 0x7F) | 0x80)
        }
        while true {
            out.append(UInt8(buffer & 0xFF))
            if (buffer & 0x80) != 0 {
                buffer >>= 8
            } else {
                break
            }
        }
    }

    private static func appendUInt16LE(_ d: inout Data, _ v: UInt16) {
        var le = v.littleEndian
        d.append(Data(bytes: &le, count: 2))
    }

    private static func appendUInt32LE(_ d: inout Data, _ v: UInt32) {
        var le = v.littleEndian
        d.append(Data(bytes: &le, count: 4))
    }

    private static func appendUInt16BE(_ d: inout Data, _ v: UInt16) {
        var be = v.bigEndian
        d.append(Data(bytes: &be, count: 2))
    }

    private static func appendUInt32BE(_ d: inout Data, _ v: UInt32) {
        var be = v.bigEndian
        d.append(Data(bytes: &be, count: 4))
    }
}
