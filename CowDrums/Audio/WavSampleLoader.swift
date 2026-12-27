import Foundation

/// Pure-Swift WAV audio sample loader supporting 8/16/24/32-bit PCM and 32-bit IEEE float WAVs
/// (mono or stereo), linearly resampled to 44.1 kHz for single-pad custom sample loading.
enum WavSampleLoader {
    private static let maxSeconds: Double = 4.0

    static func decodeWavToMono44k(data: Data, targetSampleRate: Int = BuiltInKitSynthesizer.sampleRate) -> [Float]? {
        let bytes = [UInt8](data)
        guard bytes.count >= 44 else { return nil }
        let riff = String(bytes: bytes[0..<4], encoding: .ascii)
        let wave = String(bytes: bytes[8..<12], encoding: .ascii)
        guard riff == "RIFF", wave == "WAVE" else { return nil }

        var pos = 12
        var audioFormat = 0
        var numChannels = 0
        var sampleRate = 0
        var bitsPerSample = 0
        var dataOffset = -1
        var dataSize = 0

        while pos + 8 <= bytes.count {
            let chunkId = String(bytes: bytes[pos..<(pos + 4)], encoding: .ascii) ?? ""
            let chunkSize = Int(readUInt32LE(bytes, at: pos + 4))
            if chunkSize < 0 || pos + 8 + chunkSize > bytes.count { break }
            if chunkId == "fmt ", chunkSize >= 16 {
                audioFormat = Int(readUInt16LE(bytes, at: pos + 8))
                numChannels = Int(readUInt16LE(bytes, at: pos + 10))
                sampleRate = Int(readUInt32LE(bytes, at: pos + 12))
                bitsPerSample = Int(readUInt16LE(bytes, at: pos + 22))
            } else if chunkId == "data" {
                dataOffset = pos + 8
                dataSize = chunkSize
            }
            pos += 8 + chunkSize + (chunkSize & 1)
        }

        guard dataOffset >= 0, numChannels > 0, sampleRate > 0, bitsPerSample > 0 else { return nil }
        let bytesPerSample = bitsPerSample / 8
        let frameSize = bytesPerSample * numChannels
        guard frameSize > 0 else { return nil }

        let maxInputFrames = Int(Double(sampleRate) * maxSeconds)
        let totalFrames = min(dataSize / frameSize, maxInputFrames)
        guard totalFrames >= 16 else { return nil }

        var mono = [Float](repeating: 0, count: totalFrames)
        var p = dataOffset
        for f in 0..<totalFrames {
            var sum: Float = 0
            for _ in 0..<numChannels {
                let sample: Float
                if audioFormat == 3 && bitsPerSample == 32 {
                    sample = readFloat32LE(bytes, at: p)
                } else if audioFormat == 1 && bitsPerSample == 8 {
                    sample = (Float(bytes[p]) - 128.0) / 128.0
                } else if audioFormat == 1 && bitsPerSample == 16 {
                    sample = Float(Int16(bitPattern: readUInt16LE(bytes, at: p))) / 32768.0
                } else if audioFormat == 1 && bitsPerSample == 24 {
                    let b0 = Int32(bytes[p])
                    let b1 = Int32(bytes[p + 1]) << 8
                    let b2 = Int32(Int8(bitPattern: bytes[p + 2])) << 16
                    sample = Float(b0 | b1 | b2) / 8388608.0
                } else if audioFormat == 1 && bitsPerSample == 32 {
                    sample = Float(Int32(bitPattern: readUInt32LE(bytes, at: p))) / 2147483648.0
                } else {
                    return nil
                }
                sum += sample
                p += bytesPerSample
            }
            mono[f] = sum / Float(numChannels)
        }

        let resampled: [Float]
        if sampleRate == targetSampleRate {
            resampled = mono
        } else {
            let ratio = Double(sampleRate) / Double(targetSampleRate)
            let outLen = max(Int(Double(mono.count) / ratio), 16)
            var out = [Float](repeating: 0, count: outLen)
            for i in 0..<outLen {
                let srcPos = Double(i) * ratio
                let idx = min(max(Int(srcPos), 0), mono.count - 1)
                let next = min(idx + 1, mono.count - 1)
                let frac = Float(srcPos - Double(idx))
                out[i] = mono[idx] * (1.0 - frac) + mono[next] * frac
            }
            resampled = out
        }

        var peak: Float = 0
        for v in resampled {
            let a = abs(v)
            if a > peak { peak = a }
        }
        guard peak >= 1e-5 else { return nil }
        let gain: Float = 0.92 / peak
        return resampled.map { min(max($0 * gain, -1.0), 1.0) }
    }

    private static func readUInt16LE(_ b: [UInt8], at i: Int) -> UInt16 {
        UInt16(b[i]) | (UInt16(b[i + 1]) << 8)
    }

    private static func readUInt32LE(_ b: [UInt8], at i: Int) -> UInt32 {
        UInt32(b[i]) | (UInt32(b[i + 1]) << 8) | (UInt32(b[i + 2]) << 16) | (UInt32(b[i + 3]) << 24)
    }

    private static func readFloat32LE(_ b: [UInt8], at i: Int) -> Float {
        Float(bitPattern: readUInt32LE(b, at: i))
    }
}
