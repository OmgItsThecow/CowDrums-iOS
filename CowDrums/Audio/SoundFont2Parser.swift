import Foundation

/// Pure-Swift SoundFont 2 (.sf2) parser for CowDrums iOS.
/// Loads General MIDI drum kits (bank 128), single drum notes, and melodic bass instruments (bank 0).
enum SoundFont2Parser {
    static let sampleRate: Int = 44100

    private static let genStartAddrsOffset = 0
    private static let genEndAddrsOffset = 1
    private static let genStartAddrsCoarseOffset = 4
    private static let genEndAddrsCoarseOffset = 12
    private static let genDecayVolEnv = 36
    private static let genInstrument = 41
    private static let genKeyRange = 43
    private static let genVelRange = 44
    private static let genInitialAttenuation = 48
    private static let genCoarseTune = 51
    private static let genFineTune = 52
    private static let genSampleID = 53
    private static let genSampleModes = 54
    private static let genScaleTuning = 56
    private static let genOverridingRootKey = 58
    private static let referenceVelocity = 100

    private struct Phdr {
        let name: String
        let preset: Int
        let bank: Int
        let bagNdx: Int
    }

    private struct Bag {
        let genNdx: Int
    }

    private struct Gen {
        let oper: Int
        let amount: Int16
    }

    private struct Inst {
        let bagNdx: Int
    }

    private struct Shdr {
        let start: Int
        let end: Int
        let startLoop: Int
        let endLoop: Int
        let sampleRate: Int
        let originalPitch: Int
        let pitchCorrection: Int
    }

    private struct ParsedSf2 {
        let data: Data
        let smplOffset: Int
        let smplLength: Int
        let phdrs: [Phdr]
        let pbags: [Bag]
        let pgens: [Gen]
        let insts: [Inst]
        let ibags: [Bag]
        let igens: [Gen]
        let shdrs: [Shdr]
    }

    private struct SampleZone {
        let shdr: Shdr
        let rootKeyOverride: Int?
        let coarseTune: Int
        let fineTune: Int
        let scaleTuning: Int
        let attenuationCb: Int
        let sampleModes: Int
        let decaySeconds: Double
        let startOffset: Int
        let endOffset: Int
    }

    static func loadKitSamples(
        data: Data,
        bank: Int = 128,
        preset: Int = 0,
        applyLoFi: Bool = false,
        targetSampleRate: Int = sampleRate
    ) -> [DrumInstrument: [Float]] {
        guard let parsed = parse(data) else {
            return renderFallbackKit(targetSampleRate: targetSampleRate)
        }
        let phdrIndex = findPhdrIndex(parsed, bank: bank, preset: preset)
        guard phdrIndex >= 0 else {
            return renderFallbackKit(targetSampleRate: targetSampleRate)
        }

        let keyToZones = collectPresetZones(parsed, phdrIndex: phdrIndex)
        var result: [DrumInstrument: [Float]] = [:]

        for inst in DrumInstrument.allCases {
            var loaded: [Float]? = nil
            let candidates = [inst.gmNote] + inst.fallbackGmNotes
            for note in candidates {
                if let zones = keyToZones[note], !zones.isEmpty {
                    if let mixed = renderLayeredNote(parsed, zones: zones, targetMidiNote: note, targetSampleRate: targetSampleRate, targetPeak: 0.92, sustainBass: false) {
                        loaded = applyLoFi ? applyWarmLoFi(mixed) : mixed
                        break
                    }
                }
            }
            if let loaded {
                result[inst] = loaded
            } else {
                result[inst] = renderFallbackDrum(inst, sampleRate: targetSampleRate)
            }
        }
        return result
    }

    static func loadSingleNoteSample(
        data: Data,
        bank: Int = 128,
        preset: Int = 0,
        midiNote: Int,
        applyLoFi: Bool = false,
        targetSampleRate: Int = sampleRate
    ) -> [Float]? {
        guard let parsed = parse(data) else { return nil }
        let phdrIndex = findPhdrIndex(parsed, bank: bank, preset: preset)
        guard phdrIndex >= 0 else { return nil }
        let keyToZones = collectPresetZones(parsed, phdrIndex: phdrIndex)
        guard let zones = keyToZones[midiNote], !zones.isEmpty else { return nil }
        guard let mixed = renderLayeredNote(parsed, zones: zones, targetMidiNote: midiNote, targetSampleRate: targetSampleRate, targetPeak: 0.92, sustainBass: false) else {
            return nil
        }
        return applyLoFi ? applyWarmLoFi(mixed) : mixed
    }

    static func loadBassNotes(
        data: Data,
        bank: Int = 0,
        preset: Int = 33,
        midiRange: ClosedRange<Int> = 24...59,
        targetSampleRate: Int = sampleRate
    ) -> [Int: [Float]] {
        guard let parsed = parse(data) else { return [:] }
        let phdrIndex = findExactPhdrIndex(parsed, bank: bank, preset: preset)
        guard phdrIndex >= 0 else { return [:] }

        let keyToZones = collectPresetZones(parsed, phdrIndex: phdrIndex)
        var out: [Int: [Float]] = [:]
        for midi in midiRange {
            guard let zones = keyToZones[midi], !zones.isEmpty else { continue }
            if let rendered = renderLayeredNote(parsed, zones: zones, targetMidiNote: midi, targetSampleRate: targetSampleRate, targetPeak: 0.85, sustainBass: true), !rendered.isEmpty {
                out[midi] = rendered
            }
        }
        return out
    }

    static func renderMetronomeClick(accent: Bool, sampleRate: Int = sampleRate) -> [Float] {
        let dur = 0.032
        let n = Int(Double(sampleRate) * dur)
        let freq = accent ? 1760.0 : 1175.0
        var out = [Float](repeating: 0, count: n)
        for i in 0..<n {
            let t = Double(i) / Double(sampleRate)
            let env = exp(-t * 140.0)
            out[i] = Float(sin(2.0 * .pi * freq * t) * env * 0.85)
        }
        return out
    }

    // MARK: - SF2 Binary Parsing

    private static func findExactPhdrIndex(_ parsed: ParsedSf2, bank: Int, preset: Int) -> Int {
        guard parsed.phdrs.count > 1 else { return -1 }
        for i in 0..<(parsed.phdrs.count - 1) {
            if parsed.phdrs[i].bank == bank && parsed.phdrs[i].preset == preset {
                return i
            }
        }
        return -1
    }

    private static func findPhdrIndex(_ parsed: ParsedSf2, bank: Int, preset: Int) -> Int {
        let exact = findExactPhdrIndex(parsed, bank: bank, preset: preset)
        if exact >= 0 { return exact }
        guard parsed.phdrs.count > 1 else { return -1 }
        for i in 0..<(parsed.phdrs.count - 1) {
            if parsed.phdrs[i].bank == bank { return i }
        }
        return 0
    }

    private static func collectPresetZones(_ parsed: ParsedSf2, phdrIndex: Int) -> [Int: [SampleZone]] {
        var keyToZones: [Int: [SampleZone]] = [:]
        let pStartBag = parsed.phdrs[phdrIndex].bagNdx
        let pEndBag = parsed.phdrs[phdrIndex + 1].bagNdx

        var gPresetKeyLo = 0
        var gPresetKeyHi = 127
        var gPresetVelLo = 0
        var gPresetVelHi = 127
        var gPresetCoarse = 0
        var gPresetFine = 0
        var gPresetAtten = 0

        for b in pStartBag..<pEndBag {
            if b + 1 >= parsed.pbags.count { break }
            let gStart = parsed.pbags[b].genNdx
            let gEnd = parsed.pbags[b + 1].genNdx

            var keyLo = gPresetKeyLo
            var keyHi = gPresetKeyHi
            var velLo = gPresetVelLo
            var velHi = gPresetVelHi
            var coarse = gPresetCoarse
            var fine = gPresetFine
            var atten = gPresetAtten
            var instIdx = -1

            for g in gStart..<gEnd {
                if g >= parsed.pgens.count { break }
                let gen = parsed.pgens[g]
                switch gen.oper {
                case genKeyRange:
                    let u = Int(UInt16(bitPattern: gen.amount))
                    keyLo = u & 0xFF
                    keyHi = (u >> 8) & 0xFF
                case genVelRange:
                    let u = Int(UInt16(bitPattern: gen.amount))
                    velLo = u & 0xFF
                    velHi = (u >> 8) & 0xFF
                case genCoarseTune: coarse += Int(gen.amount)
                case genFineTune: fine += Int(gen.amount)
                case genInitialAttenuation: atten += Int(gen.amount)
                case genInstrument: instIdx = Int(UInt16(bitPattern: gen.amount))
                default: break
                }
            }

            if instIdx < 0 && b == pStartBag {
                gPresetKeyLo = keyLo
                gPresetKeyHi = keyHi
                gPresetVelLo = velLo
                gPresetVelHi = velHi
                gPresetCoarse = coarse
                gPresetFine = fine
                gPresetAtten = atten
                continue
            }

            if referenceVelocity < velLo || referenceVelocity > velHi { continue }

            if instIdx >= 0 && instIdx < (parsed.insts.count - 1) {
                collectInstrumentZones(
                    parsed: parsed,
                    instIdx: instIdx,
                    presetKeyLo: keyLo,
                    presetKeyHi: keyHi,
                    presetCoarse: coarse,
                    presetFine: fine,
                    presetAtten: atten,
                    out: &keyToZones
                )
            }
        }
        return keyToZones
    }

    private static func collectInstrumentZones(
        parsed: ParsedSf2,
        instIdx: Int,
        presetKeyLo: Int,
        presetKeyHi: Int,
        presetCoarse: Int,
        presetFine: Int,
        presetAtten: Int,
        out: inout [Int: [SampleZone]]
    ) {
        let iStartBag = parsed.insts[instIdx].bagNdx
        let iEndBag = parsed.insts[instIdx + 1].bagNdx

        var gKeyLo = 0
        var gKeyHi = 127
        var gVelLo = 0
        var gVelHi = 127
        var gRootOverride: Int? = nil
        var gCoarse = 0
        var gFine = 0
        var gScale = 100
        var gAtten = 0
        var gModes = 0
        var gDecayTc = -12000

        for b in iStartBag..<iEndBag {
            if b + 1 >= parsed.ibags.count { break }
            let gStart = parsed.ibags[b].genNdx
            let gEnd = parsed.ibags[b + 1].genNdx

            var keyLo = gKeyLo
            var keyHi = gKeyHi
            var velLo = gVelLo
            var velHi = gVelHi
            var rootOverride = gRootOverride
            var coarse = gCoarse
            var fine = gFine
            var scale = gScale
            var atten = gAtten
            var modes = gModes
            var decayTc = gDecayTc
            var startOff = 0
            var endOff = 0
            var sampleID = -1

            for g in gStart..<gEnd {
                if g >= parsed.igens.count { break }
                let gen = parsed.igens[g]
                switch gen.oper {
                case genStartAddrsOffset: startOff += Int(gen.amount)
                case genEndAddrsOffset: endOff += Int(gen.amount)
                case genStartAddrsCoarseOffset: startOff += Int(gen.amount) * 32768
                case genEndAddrsCoarseOffset: endOff += Int(gen.amount) * 32768
                case genDecayVolEnv: decayTc = Int(gen.amount)
                case genKeyRange:
                    let u = Int(UInt16(bitPattern: gen.amount))
                    keyLo = u & 0xFF
                    keyHi = (u >> 8) & 0xFF
                case genVelRange:
                    let u = Int(UInt16(bitPattern: gen.amount))
                    velLo = u & 0xFF
                    velHi = (u >> 8) & 0xFF
                case genInitialAttenuation: atten = Int(gen.amount)
                case genCoarseTune: coarse = Int(gen.amount)
                case genFineTune: fine = Int(gen.amount)
                case genSampleID: sampleID = Int(UInt16(bitPattern: gen.amount))
                case genSampleModes: modes = Int(gen.amount) & 0x3
                case genScaleTuning: scale = Int(gen.amount)
                case genOverridingRootKey:
                    let rk = Int(gen.amount)
                    if rk >= 0 && rk <= 127 { rootOverride = rk }
                default: break
                }
            }

            if sampleID < 0 && b == iStartBag {
                gKeyLo = keyLo
                gKeyHi = keyHi
                gVelLo = velLo
                gVelHi = velHi
                gRootOverride = rootOverride
                gCoarse = coarse
                gFine = fine
                gScale = scale
                gAtten = atten
                gModes = modes
                gDecayTc = decayTc
                continue
            }

            if referenceVelocity < velLo || referenceVelocity > velHi { continue }
            guard sampleID >= 0 && sampleID < (parsed.shdrs.count - 1) else { continue }

            let lo = max(keyLo, presetKeyLo)
            let hi = min(keyHi, presetKeyHi)
            if lo > hi { continue }

            let shdr = parsed.shdrs[sampleID]
            let decaySec = min(max(pow(2.0, Double(decayTc) / 1200.0), 0.15), 2.8)
            let zone = SampleZone(
                shdr: shdr,
                rootKeyOverride: rootOverride,
                coarseTune: coarse + presetCoarse,
                fineTune: fine + presetFine,
                scaleTuning: scale,
                attenuationCb: max(0, atten + presetAtten),
                sampleModes: modes,
                decaySeconds: decaySec,
                startOffset: startOff,
                endOffset: endOff
            )
            for k in lo...hi {
                var list = out[k] ?? []
                if !list.contains(where: { $0.shdr.start == shdr.start && $0.shdr.end == shdr.end && $0.coarseTune == zone.coarseTune }) {
                    list.append(zone)
                    out[k] = list
                }
            }
        }
    }

    private static func renderLayeredNote(
        _ parsed: ParsedSf2,
        zones: [SampleZone],
        targetMidiNote: Int,
        targetSampleRate: Int,
        targetPeak: Float,
        sustainBass: Bool
    ) -> [Float]? {
        var layers: [([Float], Float)] = []
        var maxLen = 0
        for z in zones {
            if let pcm = extractSample(parsed, zone: z, targetMidiNote: targetMidiNote, targetSampleRate: targetSampleRate, sustainBass: sustainBass) {
                let gain = Float(min(max(pow(10.0, -Double(z.attenuationCb) / 200.0), 0.02), 1.0))
                layers.append((pcm, gain))
                if pcm.count > maxLen { maxLen = pcm.count }
            }
        }
        guard !layers.isEmpty, maxLen > 0 else { return nil }

        var mix = [Float](repeating: 0, count: maxLen)
        for (pcm, gain) in layers {
            for i in 0..<pcm.count {
                mix[i] += pcm[i] * gain
            }
        }

        var peak: Float = 0
        for s in mix {
            let a = abs(s)
            if a > peak { peak = a }
        }
        guard peak > 1e-5 else { return nil }
        let scale = targetPeak / peak
        for i in 0..<mix.count {
            mix[i] *= scale
        }
        return mix
    }

    private static func extractSample(
        _ parsed: ParsedSf2,
        zone: SampleZone,
        targetMidiNote: Int,
        targetSampleRate: Int,
        sustainBass: Bool
    ) -> [Float]? {
        let shdr = zone.shdr
        let totalSamples = parsed.smplLength / 2
        let start = min(max(shdr.start + zone.startOffset, 0), totalSamples)
        let end = min(max(shdr.end + zone.endOffset, start), totalSamples)
        let srcLen = end - start
        guard srcLen > 4 else { return nil }

        let srcRate = Double(max(shdr.sampleRate, 8000))
        let rootKey = zone.rootKeyOverride ?? ((shdr.originalPitch >= 0 && shdr.originalPitch <= 127) ? shdr.originalPitch : targetMidiNote)
        let keyDelta = Double(targetMidiNote - rootKey) * (Double(zone.scaleTuning) / 100.0)
        let totalSemitones = keyDelta + Double(zone.coarseTune) + (Double(zone.fineTune + shdr.pitchCorrection) / 100.0)
        let pitchRatio = min(max(pow(2.0, totalSemitones / 12.0), 0.03125), 16.0)
        let step = (srcRate / Double(targetSampleRate)) * pitchRatio

        let loopStartRel = min(max(shdr.startLoop - start, 0), srcLen - 1)
        let loopEndRel = min(max(shdr.endLoop - start, 0), srcLen - 1)
        let isLooped = (zone.sampleModes == 1 || zone.sampleModes == 3) && (loopEndRel > loopStartRel + 2)
        let baseByte = parsed.smplOffset + start * 2

        return parsed.data.withUnsafeBytes { rawBuf -> [Float]? in
            guard let ptr = rawBuf.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return nil }

            @inline(__always)
            func readSample(_ idx: Int) -> Float {
                let b = baseByte + idx * 2
                let v = Int16(bitPattern: UInt16(ptr[b]) | (UInt16(ptr[b + 1]) << 8))
                return Float(v) / 32768.0
            }

            if isLooped {
                let outLen: Int
                let decayExp: Double
                if sustainBass {
                    outLen = min(max(Int(max(zone.decaySeconds, 2.4) * Double(targetSampleRate)), targetSampleRate), Int(Double(targetSampleRate) * 3.2))
                    decayExp = 1.35
                } else {
                    outLen = min(max(Int(zone.decaySeconds * Double(targetSampleRate)), targetSampleRate / 6), targetSampleRate * 2)
                    decayExp = 5.2
                }
                var out = [Float](repeating: 0, count: outLen)
                let loopLen = Double(loopEndRel - loopStartRel)
                var pos = 0.0
                for i in 0..<outLen {
                    while pos >= Double(loopEndRel) { pos -= loopLen }
                    let idx = min(max(Int(pos), 0), srcLen - 2)
                    let frac = Float(pos - Double(idx))
                    let s0 = readSample(idx)
                    let s1 = readSample(idx + 1)
                    let t = Double(i) / Double(outLen)
                    let env = Float(exp(-t * decayExp))
                    out[i] = (s0 + (s1 - s0) * frac) * env
                    pos += step
                }
                return out
            }

            let maxSrcLen = min(srcLen, Int(srcRate * 3.0))
            let outLen = min(max(Int(Double(maxSrcLen) / step), 1), targetSampleRate * 3)
            var out = [Float](repeating: 0, count: outLen)
            var pos = 0.0
            for i in 0..<outLen {
                let idx = Int(pos)
                if idx >= srcLen - 1 { break }
                let frac = Float(pos - Double(idx))
                let s0 = readSample(idx)
                let s1 = readSample(idx + 1)
                out[i] = s0 + (s1 - s0) * frac
                pos += step
            }
            return out
        }
    }

    private static func applyWarmLoFi(_ samples: [Float]) -> [Float] {
        var out = [Float](repeating: 0, count: samples.count)
        var lp: Float = 0
        var hold: Float = 0
        for i in 0..<samples.count {
            if i % 2 == 0 { hold = samples[i] }
            let crushed = floor(hold * 36.0 + 0.5) / 36.0
            lp += 0.36 * (crushed - lp)
            out[i] = lp
        }
        return out
    }

    private static func parse(_ data: Data) -> ParsedSf2? {
        guard data.count >= 12 else { return nil }
        return data.withUnsafeBytes { rawBuf -> ParsedSf2? in
            guard let ptr = rawBuf.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return nil }
            let total = data.count

            func fourCC(_ off: Int) -> String {
                guard off + 4 <= total else { return "" }
                return String(bytes: UnsafeBufferPointer(start: ptr + off, count: 4), encoding: .ascii) ?? ""
            }
            func u32(_ off: Int) -> Int {
                Int(UInt32(ptr[off]) | (UInt32(ptr[off+1]) << 8) | (UInt32(ptr[off+2]) << 16) | (UInt32(ptr[off+3]) << 24))
            }
            func u16(_ off: Int) -> Int {
                Int(UInt16(ptr[off]) | (UInt16(ptr[off+1]) << 8))
            }
            func i16(_ off: Int) -> Int16 {
                Int16(bitPattern: UInt16(ptr[off]) | (UInt16(ptr[off+1]) << 8))
            }
            func asciiString(_ off: Int, maxLen: Int) -> String {
                var len = 0
                while len < maxLen && off + len < total && ptr[off + len] != 0 { len += 1 }
                return String(bytes: UnsafeBufferPointer(start: ptr + off, count: len), encoding: .ascii) ?? ""
            }

            guard fourCC(0) == "RIFF", fourCC(8) == "sfbk" else { return nil }

            var smplOffset = -1
            var smplLength = 0
            var phdrs: [Phdr] = []
            var pbags: [Bag] = []
            var pgens: [Gen] = []
            var insts: [Inst] = []
            var ibags: [Bag] = []
            var igens: [Gen] = []
            var shdrs: [Shdr] = []

            var pos = 12
            while pos + 8 <= total {
                let id = fourCC(pos)
                let size = u32(pos + 4)
                let body = pos + 8
                let nextPos = body + size + (size & 1)
                if body + size > total { break }

                if id == "LIST" && size >= 4 {
                    let listType = fourCC(body)
                    var sub = body + 4
                    let subEnd = body + size
                    while sub + 8 <= subEnd {
                        let subId = fourCC(sub)
                        let subSize = u32(sub + 4)
                        let subBody = sub + 8
                        let nextSub = subBody + subSize + (subSize & 1)
                        if subBody + subSize > subEnd { break }

                        if listType == "sdta" && subId == "smpl" {
                            smplOffset = subBody
                            smplLength = subSize
                        } else if listType == "pdta" {
                            switch subId {
                            case "phdr":
                                let count = subSize / 38
                                phdrs.reserveCapacity(count)
                                for i in 0..<count {
                                    let o = subBody + i * 38
                                    phdrs.append(Phdr(name: asciiString(o, maxLen: 20), preset: u16(o + 20), bank: u16(o + 22), bagNdx: u16(o + 24)))
                                }
                            case "pbag":
                                let count = subSize / 4
                                pbags.reserveCapacity(count)
                                for i in 0..<count {
                                    pbags.append(Bag(genNdx: u16(subBody + i * 4)))
                                }
                            case "pgen":
                                let count = subSize / 4
                                pgens.reserveCapacity(count)
                                for i in 0..<count {
                                    let o = subBody + i * 4
                                    pgens.append(Gen(oper: u16(o), amount: i16(o + 2)))
                                }
                            case "inst":
                                let count = subSize / 22
                                insts.reserveCapacity(count)
                                for i in 0..<count {
                                    insts.append(Inst(bagNdx: u16(subBody + i * 22 + 20)))
                                }
                            case "ibag":
                                let count = subSize / 4
                                ibags.reserveCapacity(count)
                                for i in 0..<count {
                                    ibags.append(Bag(genNdx: u16(subBody + i * 4)))
                                }
                            case "igen":
                                let count = subSize / 4
                                igens.reserveCapacity(count)
                                for i in 0..<count {
                                    let o = subBody + i * 4
                                    igens.append(Gen(oper: u16(o), amount: i16(o + 2)))
                                }
                            case "shdr":
                                let count = subSize / 46
                                shdrs.reserveCapacity(count)
                                for i in 0..<count {
                                    let o = subBody + i * 46
                                    shdrs.append(Shdr(
                                        start: u32(o + 20),
                                        end: u32(o + 24),
                                        startLoop: u32(o + 28),
                                        endLoop: u32(o + 32),
                                        sampleRate: u32(o + 36),
                                        originalPitch: Int(ptr[o + 40]),
                                        pitchCorrection: Int(Int8(bitPattern: ptr[o + 41]))
                                    ))
                                }
                            default: break
                            }
                        }
                        sub = nextSub
                    }
                }
                pos = nextPos
            }

            guard smplOffset >= 0, !phdrs.isEmpty, !shdrs.isEmpty else { return nil }
            return ParsedSf2(
                data: data,
                smplOffset: smplOffset,
                smplLength: smplLength,
                phdrs: phdrs,
                pbags: pbags,
                pgens: pgens,
                insts: insts,
                ibags: ibags,
                igens: igens,
                shdrs: shdrs
            )
        }
    }

    // Minimal synthesized fallback if SF2 asset is unavailable
    private static func renderFallbackKit(targetSampleRate: Int) -> [DrumInstrument: [Float]] {
        var map: [DrumInstrument: [Float]] = [:]
        for inst in DrumInstrument.allCases {
            map[inst] = renderFallbackDrum(inst, sampleRate: targetSampleRate)
        }
        return map
    }

    private static func renderFallbackDrum(_ inst: DrumInstrument, sampleRate: Int) -> [Float] {
        let dur: Double = (inst == .CRASH || inst == .RIDE || inst == .OHH) ? 0.55 : 0.25
        let n = Int(Double(sampleRate) * dur)
        var out = [Float](repeating: 0, count: n)
        var phase = 0.0
        var seed: UInt32 = 0x12345678
        for i in 0..<n {
            let t = Double(i) / Double(sampleRate)
            seed = seed &* 1664525 &+ 1013904223
            let noise = (Double(seed >> 16) / 32768.0) - 1.0
            switch inst {
            case .KICK:
                let f = 50.0 + 110.0 * exp(-t * 36.0)
                phase += 2.0 * .pi * f / Double(sampleRate)
                out[i] = Float(sin(phase) * exp(-t * 8.0) * 0.9)
            case .SNARE, .CLAP, .RIM:
                let f = inst == .RIM ? 420.0 : 185.0
                phase += 2.0 * .pi * f / Double(sampleRate)
                out[i] = Float((sin(phase) * 0.5 + noise * 0.5) * exp(-t * 16.0) * 0.85)
            case .CHH, .OHH, .CRASH, .RIDE:
                let decay = inst == .CHH ? 42.0 : 8.5
                out[i] = Float(noise * exp(-t * decay) * 0.55)
            default:
                let f = inst == .LOW_TOM ? 95.0 : (inst == .MID_TOM ? 135.0 : (inst == .HIGH_TOM ? 180.0 : 540.0))
                phase += 2.0 * .pi * f / Double(sampleRate)
                out[i] = Float(sin(phase) * exp(-t * 12.0) * 0.8)
            }
        }
        return out
    }
}
