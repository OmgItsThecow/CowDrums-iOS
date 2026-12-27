import Foundation

/// Generates punchy, characterful 44.1 kHz mono Float drum samples for all built-in kits.
/// Deterministic seeded PRNG ensures identical sound quality across runs and parity with Android.
enum BuiltInKitSynthesizer {

    static let sampleRate: Int = 44100

    private struct SeededRNG {
        var state: UInt64
        init(seed: Int) {
            self.state = UInt64(bitPattern: Int64(seed)) ^ 0x9E3779B97F4A7C15
            if self.state == 0 { self.state = 0xDEADBEEF }
        }
        mutating func nextDouble() -> Double {
            state ^= state << 13
            state ^= state >> 7
            state ^= state << 17
            return Double(state & 0x1F_FFFF_FFFF_FFFF) / Double(0x20_0000_0000_0000)
        }
    }

    private static func kitOrdinal(_ kit: BuiltInKit) -> Int {
        BuiltInKit.allCases.firstIndex(of: kit) ?? 0
    }

    static func renderKit(_ kit: BuiltInKit) -> [DrumInstrument: [Float]] {
        var map: [DrumInstrument: [Float]] = [:]
        for inst in DrumInstrument.allCases {
            let raw: [Float]
            switch inst {
            case .KICK:
                raw = synthKick(kit)
            case .SNARE:
                raw = synthSnare(kit)
            case .RIM:
                raw = synthRim(kit)
            case .CLAP:
                raw = synthClap(kit)
            case .CHH:
                raw = synthHiHat(kit, open: false)
            case .OHH:
                raw = synthHiHat(kit, open: true)
            case .LOW_TOM:
                let baseFreq: Double = kit == .LATIN ? 175.0 : (kit == .TR_808 ? 92.0 : 88.0)
                raw = synthTom(kit, baseFreq: baseFreq)
            case .MID_TOM:
                let baseFreq: Double = kit == .LATIN ? 240.0 : (kit == .TR_808 ? 132.0 : 125.0)
                raw = synthTom(kit, baseFreq: baseFreq)
            case .HIGH_TOM:
                let baseFreq: Double = kit == .LATIN ? 320.0 : (kit == .TR_808 ? 185.0 : 175.0)
                raw = synthTom(kit, baseFreq: baseFreq)
            case .CRASH:
                raw = synthCymbal(kit, ride: false)
            case .RIDE:
                raw = synthCymbal(kit, ride: true)
            case .PERC:
                raw = synthPerc(kit)
            }
            map[inst] = kit == .LOFI ? applyLoFiFlavor(raw) : normalizePeak(raw, targetPeak: 0.92)
        }
        return map
    }

    static func renderMetronomeClick(accent: Bool) -> [Float] {
        let dur = 0.035
        let n = Int(Double(sampleRate) * dur)
        var out = [Float](repeating: 0, count: n)
        let freq = accent ? 1680.0 : 1120.0
        for i in 0..<n {
            let t = Double(i) / Double(sampleRate)
            let env = exp(-t * 140.0)
            out[i] = Float(sin(2.0 * .pi * freq * t) * env * 0.65)
        }
        return out
    }

    private static func synthKick(_ kit: BuiltInKit) -> [Float] {
        let dur: Double
        switch kit {
        case .TR_808: dur = 0.72
        case .ELECTRONIC: dur = 0.48
        case .JAZZ_BRUSH: dur = 0.24
        default: dur = 0.38
        }
        let n = Int(Double(sampleRate) * dur)
        var out = [Float](repeating: 0, count: n)
        var rng = SeededRNG(seed: 1001 + kitOrdinal(kit))

        let startFreq: Double
        switch kit {
        case .TR_808: startFreq = 145.0
        case .TRAP_808: startFreq = 135.0
        case .TR_909: startFreq = 220.0
        case .TECHNO_PSY: startFreq = 250.0
        case .ROCK_METAL: startFreq = 260.0
        case .MODERN_METAL: startFreq = 285.0
        case .JAZZ_BRUSH, .BRUSH: startFreq = 150.0
        case .ELECTRONIC: startFreq = 210.0
        case .SYNTHWAVE_80S, .LINN_SYNTHWAVE: startFreq = 175.0
        case .LATIN, .AFRO_LATIN: startFreq = 160.0
        case .LOFI, .BOOM_BAP: startFreq = 155.0
        case .INDIE_GARAGE: startFreq = 168.0
        case .REGGAE_DUB: startFreq = 140.0
        case .VINTAGE_FUNK: startFreq = 162.0
        default: startFreq = 185.0
        }

        let endFreq: Double
        switch kit {
        case .TR_808: endFreq = 41.0
        case .TRAP_808: endFreq = 38.0
        case .TR_909: endFreq = 49.0
        case .TECHNO_PSY: endFreq = 46.0
        case .ROCK_METAL: endFreq = 54.0
        case .MODERN_METAL: endFreq = 58.0
        case .JAZZ_BRUSH, .BRUSH: endFreq = 64.0
        case .ELECTRONIC: endFreq = 44.0
        case .SYNTHWAVE_80S, .LINN_SYNTHWAVE: endFreq = 48.0
        case .LATIN, .AFRO_LATIN: endFreq = 58.0
        case .LOFI, .BOOM_BAP: endFreq = 50.0
        case .INDIE_GARAGE: endFreq = 56.0
        case .REGGAE_DUB: endFreq = 43.0
        case .VINTAGE_FUNK: endFreq = 60.0
        default: endFreq = 52.0
        }

        let pitchDecay: Double
        switch kit {
        case .TR_808: pitchDecay = 24.0
        case .TRAP_808: pitchDecay = 20.0
        case .TR_909: pitchDecay = 42.0
        case .TECHNO_PSY: pitchDecay = 48.0
        case .ROCK_METAL: pitchDecay = 55.0
        case .MODERN_METAL: pitchDecay = 64.0
        case .SYNTHWAVE_80S, .LINN_SYNTHWAVE: pitchDecay = 34.0
        case .BOOM_BAP: pitchDecay = 32.0
        case .REGGAE_DUB: pitchDecay = 26.0
        case .INDIE_GARAGE, .VINTAGE_FUNK: pitchDecay = 44.0
        default: pitchDecay = 38.0
        }

        let ampDecay: Double
        switch kit {
        case .TR_808: ampDecay = 4.2
        case .TRAP_808: ampDecay = 3.6
        case .REGGAE_DUB: ampDecay = 6.0
        case .TECHNO_PSY: ampDecay = 7.2
        case .SYNTHWAVE_80S, .LINN_SYNTHWAVE: ampDecay = 8.0
        case .BOOM_BAP: ampDecay = 10.5
        case .INDIE_GARAGE, .VINTAGE_FUNK: ampDecay = 12.5
        case .MODERN_METAL: ampDecay = 11.0
        case .JAZZ_BRUSH: ampDecay = 14.0
        case .ELECTRONIC: ampDecay = 6.8
        default: ampDecay = 9.5
        }

        let clickAmount: Double
        switch kit {
        case .MODERN_METAL: clickAmount = 0.72
        case .ROCK_METAL: clickAmount = 0.55
        case .TECHNO_PSY: clickAmount = 0.48
        case .TR_909: clickAmount = 0.42
        case .SYNTHWAVE_80S, .LINN_SYNTHWAVE: clickAmount = 0.36
        case .ACOUSTIC: clickAmount = 0.30
        case .INDIE_GARAGE, .BOOM_BAP, .VINTAGE_FUNK: clickAmount = 0.25
        case .TR_808, .TRAP_808: clickAmount = 0.14
        case .REGGAE_DUB: clickAmount = 0.12
        case .JAZZ_BRUSH: clickAmount = 0.18
        default: clickAmount = 0.28
        }

        let drive: Double
        switch kit {
        case .MODERN_METAL: drive = 2.6
        case .TRAP_808: drive = 2.4
        case .ROCK_METAL: drive = 2.3
        case .TECHNO_PSY: drive = 2.2
        case .TR_909: drive = 2.1
        case .ELECTRONIC: drive = 2.0
        case .TR_808, .BOOM_BAP: drive = 1.8
        case .SYNTHWAVE_80S, .LINN_SYNTHWAVE: drive = 1.75
        case .INDIE_GARAGE, .VINTAGE_FUNK: drive = 1.65
        default: drive = 1.5
        }

        var phase = 0.0
        let sr = Double(sampleRate)
        for i in 0..<n {
            let t = Double(i) / sr
            let freq = endFreq + (startFreq - endFreq) * exp(-t * pitchDecay)
            phase += 2.0 * .pi * freq / sr
            let body = sin(phase)
            let env = exp(-t * ampDecay)
            let clickEnv = exp(-t * 320.0)
            let click = (sin(2.0 * .pi * 1400.0 * t) * 0.6 + (rng.nextDouble() * 2.0 - 1.0) * 0.4) * clickEnv * clickAmount
            out[i] = Float(tanh((body * env + click) * drive))
        }
        return out
    }

    private static func synthSnare(_ kit: BuiltInKit) -> [Float] {
        let dur: Double
        switch kit {
        case .JAZZ_BRUSH: dur = 0.32
        case .SYNTHWAVE_80S, .LINN_SYNTHWAVE: dur = 0.36
        default: dur = 0.28
        }
        let n = Int(Double(sampleRate) * dur)
        var out = [Float](repeating: 0, count: n)
        var rng = SeededRNG(seed: 2002 + kitOrdinal(kit))

        let toneFreq: Double
        switch kit {
        case .TR_808, .TRAP_808: toneFreq = 180.0
        case .TR_909, .TECHNO_PSY: toneFreq = 195.0
        case .ROCK_METAL: toneFreq = 215.0
        case .MODERN_METAL: toneFreq = 245.0
        case .REGGAE_DUB: toneFreq = 260.0
        case .JAZZ_BRUSH: toneFreq = 230.0
        case .SYNTHWAVE_80S, .LINN_SYNTHWAVE: toneFreq = 165.0
        case .VINTAGE_FUNK: toneFreq = 208.0
        case .INDIE_GARAGE: toneFreq = 188.0
        case .LOFI, .BOOM_BAP: toneFreq = 172.0
        default: toneFreq = 190.0
        }

        let noiseDecay: Double
        switch kit {
        case .TR_808, .TRAP_808: noiseDecay = 16.0
        case .SYNTHWAVE_80S, .LINN_SYNTHWAVE: noiseDecay = 8.5
        case .ROCK_METAL: noiseDecay = 12.0
        case .MODERN_METAL: noiseDecay = 15.0
        case .VINTAGE_FUNK, .INDIE_GARAGE: noiseDecay = 17.5
        case .BOOM_BAP: noiseDecay = 18.0
        case .JAZZ_BRUSH: noiseDecay = 9.0
        default: noiseDecay = 14.5
        }

        let toneMix = kit == .JAZZ_BRUSH ? 0.22 : 0.55
        let noiseMix = kit == .JAZZ_BRUSH ? 0.85 : 0.72

        var hpPrev = 0.0
        var hpOut = 0.0
        var phase = 0.0
        let sr = Double(sampleRate)
        for i in 0..<n {
            let t = Double(i) / sr
            let f = toneFreq + 90.0 * exp(-t * 60.0)
            phase += 2.0 * .pi * f / sr
            let tone = (sin(phase) + 0.35 * sin(phase * 1.62)) * exp(-t * 24.0)

            let white = rng.nextDouble() * 2.0 - 1.0
            hpOut = 0.82 * (hpOut + white - hpPrev)
            hpPrev = white

            let nEnv = kit == .JAZZ_BRUSH
                ? (1.0 - exp(-t * 140.0)) * exp(-t * noiseDecay)
                : exp(-t * noiseDecay)
            let snap = exp(-t * 180.0) * (rng.nextDouble() * 2.0 - 1.0) * 0.35
            out[i] = Float(tanh((tone * toneMix + hpOut * nEnv * noiseMix + snap) * 1.45))
        }
        return out
    }

    private static func synthRim(_ kit: BuiltInKit) -> [Float] {
        let dur = 0.09
        let n = Int(Double(sampleRate) * dur)
        var out = [Float](repeating: 0, count: n)
        var rng = SeededRNG(seed: 3003 + kitOrdinal(kit))
        let f1: Double = kit == .TR_808 ? 1680.0 : (kit == .LATIN ? 1850.0 : 1420.0)
        let f2 = f1 * 0.36
        let sr = Double(sampleRate)
        for i in 0..<n {
            let t = Double(i) / sr
            let env = exp(-t * 82.0)
            let body = sin(2.0 * .pi * f1 * t) * 0.65 + sin(2.0 * .pi * f2 * t) * 0.55
            let click = (rng.nextDouble() * 2.0 - 1.0) * exp(-t * 260.0) * 0.45
            out[i] = Float(tanh((body * env + click) * 1.6))
        }
        return out
    }

    private static func synthClap(_ kit: BuiltInKit) -> [Float] {
        let dur = 0.26
        let n = Int(Double(sampleRate) * dur)
        var out = [Float](repeating: 0, count: n)
        var rng = SeededRNG(seed: 4004 + kitOrdinal(kit))

        let bursts = [0.0, 0.011, 0.022, 0.034]
        var lp = 0.0
        var hp = 0.0
        var prev = 0.0
        let sr = Double(sampleRate)
        let tailDecay = kit == .TR_808 ? 15.0 : 19.0
        for i in 0..<n {
            let t = Double(i) / sr
            let white = rng.nextDouble() * 2.0 - 1.0
            hp = 0.78 * (hp + white - prev)
            prev = white
            lp += 0.32 * (hp - lp)

            var env = 0.0
            for b in bursts where t >= b {
                env += exp(-(t - b) * 115.0) * 0.65
            }
            if t >= 0.032 {
                env += exp(-(t - 0.032) * tailDecay) * 0.55
            }
            out[i] = Float(tanh(lp * env * 2.2))
        }
        return out
    }

    private static func synthHiHat(_ kit: BuiltInKit, open: Bool) -> [Float] {
        let dur: Double
        if open && kit == .TR_808 {
            dur = 0.52
        } else if open && (kit == .TECHNO_PSY || kit == .TR_909) {
            dur = 0.32
        } else if open {
            dur = 0.42
        } else if kit == .TR_808 {
            dur = 0.065
        } else {
            dur = 0.075
        }
        let n = Int(Double(sampleRate) * dur)
        var out = [Float](repeating: 0, count: n)
        var rng = SeededRNG(seed: (open ? 5100 : 5000) + kitOrdinal(kit))

        let ratios = [205.3, 304.4, 369.6, 522.7, 540.0, 800.0]
        let decay: Double
        if open {
            switch kit {
            case .TR_808: decay = 7.5
            case .TECHNO_PSY: decay = 11.5
            case .TR_909: decay = 10.5
            default: decay = 9.0
            }
        } else {
            switch kit {
            case .TR_808: decay = 58.0
            case .TECHNO_PSY, .TR_909: decay = 62.0
            default: decay = 52.0
            }
        }
        let metallicWeight: Double
        switch kit {
        case .TR_808, .TR_909, .TECHNO_PSY, .ELECTRONIC: metallicWeight = 0.58
        default: metallicWeight = 0.38
        }
        let isCrispTechno = kit == .TECHNO_PSY || kit == .TR_909
        let hpCoeff1 = isCrispTechno ? 0.94 : 0.90
        let hpCoeff2 = isCrispTechno ? 0.92 : 0.88

        var hp1 = 0.0
        var prev1 = 0.0
        var hp2 = 0.0
        var prev2 = 0.0
        let sr = Double(sampleRate)
        let drive = isCrispTechno ? 2.0 : 1.8
        for i in 0..<n {
            let t = Double(i) / sr
            var metal = 0.0
            for f in ratios {
                metal += sin(2.0 * .pi * f * t) >= 0.0 ? 1.0 : -1.0
            }
            metal /= Double(ratios.count)
            let noise = rng.nextDouble() * 2.0 - 1.0
            let raw = metal * metallicWeight + noise * (1.0 - metallicWeight)

            hp1 = hpCoeff1 * (hp1 + raw - prev1)
            prev1 = raw
            hp2 = hpCoeff2 * (hp2 + hp1 - prev2)
            prev2 = hp1

            let env = exp(-t * decay)
            out[i] = Float(tanh(hp2 * env * drive))
        }
        return out
    }

    private static func synthTom(_ kit: BuiltInKit, baseFreq: Double) -> [Float] {
        let dur = kit == .LATIN ? 0.24 : 0.34
        let n = Int(Double(sampleRate) * dur)
        var out = [Float](repeating: 0, count: n)
        var rng = SeededRNG(seed: 6000 + Int(baseFreq) + kitOrdinal(kit))

        let pitchDrop = kit == .LATIN ? 1.45 : 1.85
        let ampDecay = kit == .LATIN ? 13.5 : 9.2
        var phase = 0.0
        let sr = Double(sampleRate)
        for i in 0..<n {
            let t = Double(i) / sr
            let freq = baseFreq + baseFreq * (pitchDrop - 1.0) * exp(-t * 28.0)
            phase += 2.0 * .pi * freq / sr
            let body = sin(phase) + 0.22 * sin(phase * 2.01)
            let slap = (rng.nextDouble() * 2.0 - 1.0) * exp(-t * 160.0) * 0.22
            let env = exp(-t * ampDecay)
            out[i] = Float(tanh((body * env + slap) * 1.4))
        }
        return out
    }

    private static func synthCymbal(_ kit: BuiltInKit, ride: Bool) -> [Float] {
        let isTechno909 = kit == .TECHNO_PSY || kit == .TR_909
        let dur: Double
        if ride && isTechno909 {
            dur = 0.48
        } else if ride {
            dur = 0.75
        } else {
            dur = 1.15
        }
        let n = Int(Double(sampleRate) * dur)
        var out = [Float](repeating: 0, count: n)
        var rng = SeededRNG(seed: (ride ? 7100 : 7000) + kitOrdinal(kit))

        let freqs: [Double]
        if ride {
            freqs = isTechno909
                ? [512.0, 748.0, 1094.0, 1620.0, 2380.0, 3420.0]
                : [312.0, 487.0, 651.0, 912.0, 1340.0, 2240.0]
        } else {
            freqs = [240.0, 355.0, 498.0, 712.0, 1085.0, 1620.0]
        }
        let decay: Double
        if ride && isTechno909 {
            decay = 7.8
        } else if ride {
            decay = 4.8
        } else if isTechno909 {
            decay = 3.9
        } else {
            decay = 3.1
        }
        let hpCoeff = isTechno909 ? 0.93 : 0.87
        let sr = Double(sampleRate)
        let drive = isTechno909 ? 1.55 : 1.25

        var hp = 0.0
        var prev = 0.0
        var hp2 = 0.0
        var prev2 = 0.0
        for i in 0..<n {
            let t = Double(i) / sr
            var metal = 0.0
            for f in freqs {
                metal += sin(2.0 * .pi * f * t + 1.4 * sin(2.0 * .pi * (f * 1.41) * t))
            }
            metal /= Double(freqs.count)
            let noise = rng.nextDouble() * 2.0 - 1.0
            let mix: Double
            if ride && isTechno909 {
                mix = metal * 0.34 + noise * 0.66
            } else if ride {
                mix = metal * 0.58 + noise * 0.42
            } else {
                mix = metal * 0.35 + noise * 0.65
            }
            hp = hpCoeff * (hp + mix - prev)
            prev = mix
            let filtered: Double
            if isTechno909 {
                hp2 = 0.91 * (hp2 + hp - prev2)
                prev2 = hp
                filtered = hp2
            } else {
                filtered = hp
            }
            let ping: Double
            if ride {
                let pingFreq = isTechno909 ? 4200.0 : 2850.0
                let pingAmp = isTechno909 ? 0.28 : 0.45
                ping = sin(2.0 * .pi * pingFreq * t) * exp(-t * 42.0) * pingAmp
            } else {
                ping = 0.0
            }
            let attack = 1.0 - exp(-t * 240.0)
            let env = attack * exp(-t * decay)
            out[i] = Float(tanh((filtered * env + ping) * drive))
        }
        return out
    }

    private static func synthPerc(_ kit: BuiltInKit) -> [Float] {
        let dur = 0.22
        let n = Int(Double(sampleRate) * dur)
        var out = [Float](repeating: 0, count: n)
        let sr = Double(sampleRate)
        switch kit {
        case .LATIN:
            for i in 0..<n {
                let t = Double(i) / sr
                let env = exp(-t * 55.0)
                let sig = sin(2.0 * .pi * 2520.0 * t) * 0.7 + sin(2.0 * .pi * 3780.0 * t) * 0.3
                out[i] = Float(sig * env)
            }
        case .JAZZ_BRUSH, .LOFI:
            var rng = SeededRNG(seed: 8008 + kitOrdinal(kit))
            var hp = 0.0
            var prev = 0.0
            for i in 0..<n {
                let t = Double(i) / sr
                let white = rng.nextDouble() * 2.0 - 1.0
                hp = 0.88 * (hp + white - prev)
                prev = white
                let env = (1.0 - exp(-t * 120.0)) * exp(-t * 24.0)
                out[i] = Float(hp * env * 1.3)
            }
        default:
            var lp = 0.0
            for i in 0..<n {
                let t = Double(i) / sr
                let s1 = sin(2.0 * .pi * 545.0 * t) >= 0.0 ? 1.0 : -1.0
                let s2 = sin(2.0 * .pi * 815.0 * t) >= 0.0 ? 1.0 : -1.0
                let raw = (s1 + s2) * 0.5
                lp += 0.28 * (raw - lp)
                let env = exp(-t * 17.5)
                out[i] = Float(tanh(lp * env * 1.4))
            }
        }
        return out
    }

    private static func applyLoFiFlavor(_ samples: [Float]) -> [Float] {
        var out = [Float](repeating: 0, count: samples.count)
        var lp: Float = 0
        var lp2: Float = 0
        let crushSteps: Float = 512.0 // subtle 10-12 bit MPC/SP-404 warmth without harsh digital fuzz
        for i in 0..<samples.count {
            let crushed = (samples[i] * crushSteps + 0.5).rounded(.down) / crushSteps
            lp += 0.26 * (crushed - lp)
            lp2 += 0.34 * (lp - lp2)
            out[i] = lp2
        }
        return normalizePeak(out, targetPeak: 0.88)
    }

    private static func normalizePeak(_ samples: [Float], targetPeak: Float) -> [Float] {
        var maxAbs: Float = 0
        for s in samples {
            let a = abs(s)
            if a > maxAbs { maxAbs = a }
        }
        if maxAbs < 1e-6 { return samples }
        let scale = targetPeak / maxAbs
        return samples.map { $0 * scale }
    }
}
