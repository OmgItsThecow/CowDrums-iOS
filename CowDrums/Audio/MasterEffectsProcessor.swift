import Foundation

/// Lightweight, zero-allocation real-time stereo DSP Master Effects Rack (44.1 kHz):
/// Signal chain:
///   Analog Drive -> Resonant SVF Filter -> Half-Rate BPM Ping-Pong Delay -> Half-Rate Studio Reverb -> Master Vol
final class MasterEffectsProcessor {
    private let sampleRate: Int
    private let halfRate: Int

    private var smCutoff: Float = 1.0
    private var smReso: Float = 0.0
    private var smReverb: Float = 0.0
    private var smDelay: Float = 0.0
    private var smDelayFb: Float = 0.38
    private var smDrive: Float = 0.0
    private var smMaster: Float = 0.85

    // Cached SVF coefficients
    private var lastSvfCutoff: Float = -1.0
    private var lastSvfReso: Float = -1.0
    private var svfF: Float = 1.0
    private var svfQ: Float = 1.0
    private var svfLpL: Float = 0
    private var svfBpL: Float = 0
    private var svfLpR: Float = 0
    private var svfBpR: Float = 0

    // Half-rate Ping-Pong Delay (power-of-two ring buffer)
    private let delayBufSize = 32768
    private let delayMask = 32767
    private var delayBufL: [Float]
    private var delayBufR: [Float]
    private var delayWritePos = 0
    private var delayTailSamples = 0
    private var lastBpm = -1
    private var cachedTapL = 6615
    private var cachedTapR = 9922
    private var delayOutL: Float = 0
    private var delayOutR: Float = 0

    // Half-rate Studio Reverb (3 damped combs + 1 all-pass per channel)
    private var combBufL: [[Float]]
    private var combBufR: [[Float]]
    private var combIdxL: [Int]
    private var combIdxR: [Int]
    private var combLpL: [Float]
    private var combLpR: [Float]
    private var apBufL: [Float]
    private var apBufR: [Float]
    private var apIdxL = 0
    private var apIdxR = 0
    private var reverbTailSamples = 0
    private var revOutL: Float = 0
    private var revOutR: Float = 0

    private var halfRatePhase = false

    var outL: Float = 0
    var outR: Float = 0

    init(sampleRate: Int = SoundFont2Parser.sampleRate) {
        self.sampleRate = sampleRate
        self.halfRate = sampleRate / 2
        self.delayBufL = [Float](repeating: 0, count: delayBufSize)
        self.delayBufR = [Float](repeating: 0, count: delayBufSize)

        let combLensL = [558, 639, 745]
        let combLensR = [570, 651, 757]
        self.combBufL = combLensL.map { [Float](repeating: 0, count: $0) }
        self.combBufR = combLensR.map { [Float](repeating: 0, count: $0) }
        self.combIdxL = [0, 0, 0]
        self.combIdxR = [0, 0, 0]
        self.combLpL = [0, 0, 0]
        self.combLpR = [0, 0, 0]
        self.apBufL = [Float](repeating: 0, count: 278)
        self.apBufR = [Float](repeating: 0, count: 290)
    }

    func processSample(_ inL: Float, _ inR: Float, fx: MixerEffects, bpm: Int) {
        if fx.bypass {
            outL = inL * fx.masterVolume
            outR = inR * fx.masterVolume
            return
        }

        let alpha: Float = 0.004
        smCutoff += (fx.filterCutoff - smCutoff) * alpha
        smReso += (fx.filterResoSafe - smReso) * alpha
        smReverb += (fx.reverbMix - smReverb) * alpha
        smDelay += (fx.delayMix - smDelay) * alpha
        smDelayFb += (fx.delayFeedback - smDelayFb) * alpha
        smDrive += (fx.drive - smDrive) * alpha
        smMaster += (fx.masterVolume - smMaster) * alpha

        var l = inL
        var r = inR

        // 1. Analog Drive
        if smDrive > 0.005 {
            let driveAmt = 1.0 + smDrive * 5.2
            let dryGain = 1.0 - smDrive * 0.45
            let wetGain = smDrive * 0.65
            l = l * dryGain + tanh(l * driveAmt) * wetGain
            r = r * dryGain + tanh(r * driveAmt) * wetGain
        }

        // 2. Resonant SVF Filter
        if smCutoff < 0.992 || smReso > 0.02 {
            if abs(smCutoff - lastSvfCutoff) > 0.0005 || abs(smReso - lastSvfReso) > 0.0005 {
                lastSvfCutoff = smCutoff
                lastSvfReso = smReso
                let freqHz = 90.0 * pow(185.0, Double(smCutoff))
                svfF = Float(min(max(2.0 * sin(.pi * freqHz / Double(sampleRate)), 0.015), 1.35))
                svfQ = max(1.0 - smReso * 0.86, 0.14)
            }
            let hpL = l - svfLpL - svfQ * svfBpL
            svfBpL += svfF * hpL
            svfLpL += svfF * svfBpL
            l = svfLpL

            let hpR = r - svfLpR - svfQ * svfBpR
            svfBpR += svfF * hpR
            svfLpR += svfF * svfBpR
            r = svfLpR
        }

        // Half-rate phase for Delay & Reverb
        halfRatePhase.toggle()
        if halfRatePhase {
            // 3. Half-rate Ping-Pong Delay
            if smDelay > 0.005 {
                if bpm != lastBpm {
                    lastBpm = bpm
                    let safeBpm = Double(min(max(bpm, 40), 240))
                    let eighth = Int((60.0 / safeBpm) * 0.5 * Double(halfRate))
                    cachedTapL = min(max(eighth, 64), delayBufSize - 64)
                    cachedTapR = min(max(Int(Double(eighth) * 1.5), 64), delayBufSize - 64)
                }
                let readL = (delayWritePos - cachedTapL) & delayMask
                let readR = (delayWritePos - cachedTapR) & delayMask
                let dL = delayBufL[readL]
                let dR = delayBufR[readR]
                let fb = min(max(smDelayFb, 0.0), 0.78)
                delayBufL[delayWritePos] = l + dR * fb
                delayBufR[delayWritePos] = r + dL * fb
                delayWritePos = (delayWritePos + 1) & delayMask
                delayOutL = dL
                delayOutR = dR
                delayTailSamples = halfRate * 2
            } else if delayTailSamples > 0 {
                delayBufL[delayWritePos] = 0
                delayBufR[delayWritePos] = 0
                delayWritePos = (delayWritePos + 1) & delayMask
                delayOutL = 0
                delayOutR = 0
                delayTailSamples -= 1
            }

            // 4. Half-rate Studio Reverb
            if smReverb > 0.005 {
                let monoIn = (l + r) * 0.5
                let fb: Float = 0.76
                let damp: Float = 0.28
                var sumL: Float = 0
                var sumR: Float = 0

                for c in 0..<3 {
                    let iL = combIdxL[c]
                    let yL = combBufL[c][iL]
                    combLpL[c] = yL * (1.0 - damp) + combLpL[c] * damp
                    combBufL[c][iL] = monoIn + combLpL[c] * fb
                    combIdxL[c] = (iL + 1) % combBufL[c].count
                    sumL += yL

                    let iR = combIdxR[c]
                    let yR = combBufR[c][iR]
                    combLpR[c] = yR * (1.0 - damp) + combLpR[c] * damp
                    combBufR[c][iR] = monoIn + combLpR[c] * fb
                    combIdxR[c] = (iR + 1) % combBufR[c].count
                    sumR += yR
                }

                let apInL = sumL * 0.34
                let apBufValL = apBufL[apIdxL]
                apBufL[apIdxL] = apInL + apBufValL * 0.5
                apIdxL = (apIdxL + 1) % apBufL.count
                revOutL = apBufValL - apInL * 0.5

                let apInR = sumR * 0.34
                let apBufValR = apBufR[apIdxR]
                apBufR[apIdxR] = apInR + apBufValR * 0.5
                apIdxR = (apIdxR + 1) % apBufR.count
                revOutR = apBufValR - apInR * 0.5

                reverbTailSamples = halfRate * 2
            } else if reverbTailSamples > 0 {
                revOutL = 0
                revOutR = 0
                reverbTailSamples -= 1
            }
        }

        if smDelay > 0.005 {
            l += delayOutL * smDelay * 0.75
            r += delayOutR * smDelay * 0.75
        }
        if smReverb > 0.005 {
            l += revOutL * smReverb * 0.65
            r += revOutR * smReverb * 0.65
        }

        outL = l * smMaster
        outR = r * smMaster
    }
}

private extension MixerEffects {
    var filterResoSafe: Float { min(max(filterResonance, 0.0), 0.92) }
}
