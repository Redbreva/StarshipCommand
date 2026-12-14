// Procedural 22,050 Hz mono PCM WAV sound synthesis for Starship Command:
// - BBC Sound Set: SN76489 square-wave + LFSR noise implementing OSWORD envelopes 1–4,
//   sounds 1–11, and 16 seamless loop bands of hexwab's VIA Timer 2 engine rumble.
// - Hi-Res Sound Set: rich sci-fi thruster hum, photon torpedoes, plasma bolts,
//   shield impacts, layered explosions, and alert beacons.

import Foundation

public enum SoundSynth {
    public static let sampleRate = 22050
    public static let engineBands = 16

    @inline(__always)
    private static func lcg(_ s: inout UInt64) {
        s = s &* 6364136223846793005 &+ 1
    }

    @inline(__always)
    private static func clampSample(_ v: Double) -> Int16 {
        let c = min(max(v, -32767.0), 32767.0)
        return Int16(c.isNaN ? 0 : c.rounded(.towardZero))
    }

    public static func wav(_ samples: [Int16]) -> Data {
        var d = Data(capacity: 44 + samples.count * 2)
        func u32(_ v: UInt32) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        func u16(_ v: UInt16) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        let dataSize = UInt32(samples.count * 2)
        d.append(contentsOf: Array("RIFF".utf8)); u32(36 + dataSize)
        d.append(contentsOf: Array("WAVE".utf8))
        d.append(contentsOf: Array("fmt ".utf8)); u32(16); u16(1); u16(1)
        u32(UInt32(sampleRate)); u32(UInt32(sampleRate * 2)); u16(2); u16(16)
        d.append(contentsOf: Array("data".utf8)); u32(dataSize)
        for s in samples { u16(UInt16(bitPattern: s)) }
        return d
    }

    /// BBC pitch number (0..255) to frequency in Hz (approx SN76489 musical table).
    private static func bbcFreq(_ pitch: Double) -> Double {
        let p = max(0.0, min(255.0, pitch))
        return 110.0 * pow(2.0, (p - 48.0) / 48.0)
    }

    // MARK: - Engine Loops (16 bands)

    public static func engineBBC(band: Int) -> [Int16] {
        let b = Double(min(max(band, 0), engineBands - 1)) / Double(engineBands - 1)
        let baseFreq = 38.0 + b * 110.0
        let cycles = max(4, Int((baseFreq * 0.18).rounded()))
        let n = max(256, Int((Double(cycles) / baseFreq * Double(sampleRate)).rounded()))
        var out = [Int16](); out.reserveCapacity(n)
        var rng = UInt64(1000 + band * 137)
        var noise = 1.0
        let amp = 0.14 + 0.14 * b
        for i in 0..<n {
            let phase = Double(i) * Double(cycles) / Double(n)
            // Emulate hexwab's VIA Timer 2 pseudo-random shift-register pulse train
            let sq = fmod(phase, 1.0) < 0.45 ? 1.0 : -1.0
            let sub = fmod(phase * 0.5, 1.0) < 0.5 ? 1.0 : -1.0
            if i % max(4, 14 - band / 2) == 0 {
                lcg(&rng)
                noise = (rng >> 32) & 1 == 1 ? 1.0 : -1.0
            }
            let sig = sq * 0.52 + sub * 0.25 + noise * 0.23
            out.append(clampSample(sig * amp * 32767.0))
        }
        return out
    }

    public static func engineHiRes(band: Int) -> [Int16] {
        let b = Double(min(max(band, 0), engineBands - 1)) / Double(engineBands - 1)
        let f0 = 48.0 + b * 95.0
        let cycles = max(6, Int((f0 * 0.35).rounded()))
        let n = max(512, Int((Double(cycles) / f0 * Double(sampleRate)).rounded()))
        let actualF0 = Double(cycles) * Double(sampleRate) / Double(n)
        var out = [Int16](); out.reserveCapacity(n)
        let pi2 = 2.0 * Double.pi
        var rng = UInt64(9001 + band * 73)
        let amp = 0.14 + 0.12 * b
        var lp = 0.0
        for i in 0..<n {
            let t = Double(i) / Double(sampleRate)
            let w = pi2 * actualF0 * t
            let sub = sin(w * 0.5) * 0.40 + sin(w) * 0.35 + sin(w * 2.0) * 0.15 + sin(w * 3.0) * 0.08
            lcg(&rng)
            let white = (Double(rng >> 32) / 4294967296.0) * 2.0 - 1.0
            lp = lp * 0.85 + white * 0.15
            let sig = sub + lp * (0.25 + 0.35 * b)
            out.append(clampSample(sig * amp * 32767.0))
        }
        return out
    }

    // MARK: - One-Shot Effects (BBC + Hi-Res)

    public static func starshipTorpedo(hires: Bool) -> [Int16] {
        let dur = hires ? 0.14 : 0.18
        let n = Int(dur * Double(sampleRate))
        var out = [Int16](); out.reserveCapacity(n)
        var phase = 0.0
        for i in 0..<n {
            let t = Double(i) / Double(n)
            if hires {
                let freq = 1400.0 * pow(0.18, t)
                phase += 2.0 * .pi * freq / Double(sampleRate)
                let env = (1.0 - t) * exp(-t * 4.5)
                let sig = (sin(phase) * 0.7 + sin(phase * 2.0) * 0.3) * env * 0.45
                out.append(clampSample(sig * 32767.0))
            } else {
                // Envelope 1: pitch $80 sweeping down steeply then stepping
                let freq = bbcFreq(128.0 - t * 90.0)
                phase += freq / Double(sampleRate)
                let sq = fmod(phase, 1.0) < 0.5 ? 1.0 : -1.0
                let env = max(0.0, 1.0 - t * 1.05)
                out.append(clampSample(sq * env * 0.30 * 32767.0))
            }
        }
        return out
    }

    public static func enemyTorpedo(hires: Bool) -> [Int16] {
        let dur = hires ? 0.16 : 0.22
        let n = Int(dur * Double(sampleRate))
        var out = [Int16](); out.reserveCapacity(n)
        var phase = 0.0
        for i in 0..<n {
            let t = Double(i) / Double(n)
            if hires {
                let freq = 920.0 - 520.0 * t + 80.0 * sin(t * 28.0)
                phase += 2.0 * .pi * freq / Double(sampleRate)
                let env = (1.0 - t) * exp(-t * 3.0)
                out.append(clampSample(sin(phase) * env * 0.35 * 32767.0))
            } else {
                // Envelope 2: echo-swept BBC pulse
                let freq = bbcFreq(192.0 - t * 110.0)
                phase += freq / Double(sampleRate)
                let sq = fmod(phase, 1.0) < 0.5 ? 1.0 : -1.0
                let env = max(0.0, 1.0 - t) * (fmod(t * 6.0, 1.0) < 0.7 ? 1.0 : 0.4)
                out.append(clampSample(sq * env * 0.24 * 32767.0))
            }
        }
        return out
    }

    public static func enemyHit(hires: Bool) -> [Int16] {
        hitSound(basePitch: 64.0, hiresBase: 440.0, hires: hires)
    }

    public static func starshipHit(hires: Bool) -> [Int16] {
        hitSound(basePitch: 190.0, hiresBase: 260.0, hires: hires)
    }

    private static func hitSound(basePitch: Double, hiresBase: Double, hires: Bool) -> [Int16] {
        let dur = 0.22
        let n = Int(dur * Double(sampleRate))
        var out = [Int16](); out.reserveCapacity(n)
        var phase = 0.0
        var rng = UInt64(Int(basePitch) * 77 + 123)
        for i in 0..<n {
            let t = Double(i) / Double(n)
            let env = exp(-t * 7.0)
            if hires {
                let freq = hiresBase * (1.0 + 0.35 * sin(t * 35.0))
                phase += 2.0 * .pi * freq / Double(sampleRate)
                lcg(&rng)
                let noise = (Double(rng >> 32) / 4294967296.0) * 2.0 - 1.0
                let sig = (sin(phase) * 0.6 + noise * 0.4) * env * 0.45
                out.append(clampSample(sig * 32767.0))
            } else {
                // Envelope 4: +16, -16, +16 rapid warble
                let step = Int(t * 20.0) % 3
                let offset = step == 0 ? 16.0 : (step == 1 ? -16.0 : 16.0)
                let freq = bbcFreq(basePitch + offset * 0.8)
                phase += freq / Double(sampleRate)
                let sq = fmod(phase, 1.0) < 0.5 ? 1.0 : -1.0
                out.append(clampSample(sq * env * 0.30 * 32767.0))
            }
        }
        return out
    }

    public static func enemyCollision(hires: Bool) -> [Int16] {
        let dur = 0.20
        let n = Int(dur * Double(sampleRate))
        var out = [Int16](); out.reserveCapacity(n)
        var phase = 0.0
        for i in 0..<n {
            let t = Double(i) / Double(n)
            let freq = hires ? (340.0 - 180.0 * t) : bbcFreq(108.0 - t * 40.0)
            phase += (hires ? 2.0 * .pi : 1.0) * freq / Double(sampleRate)
            let wave = hires ? sin(phase) : (fmod(phase, 1.0) < 0.5 ? 1.0 : -1.0)
            let env = exp(-t * 5.0)
            out.append(clampSample(wave * env * 0.30 * 32767.0))
        }
        return out
    }

    public static func enemyExplosion(hires: Bool) -> [Int16] {
        let dur = hires ? 0.72 : 0.65
        let n = Int(dur * Double(sampleRate))
        var out = [Int16](); out.reserveCapacity(n)
        var rng = UInt64(0x5CA910DE)
        var lp = 0.0
        var subPhase = 0.0
        for i in 0..<n {
            let t = Double(i) / Double(n)
            lcg(&rng)
            if hires {
                let white = (Double(rng >> 32) / 4294967296.0) * 2.0 - 1.0
                lp = lp * 0.90 + white * 0.10
                subPhase += 2.0 * .pi * (95.0 * pow(0.3, t)) / Double(sampleRate)
                let env = exp(-t * 4.2)
                let sig = (lp * 0.72 + sin(subPhase) * 0.45) * env * 0.65
                out.append(clampSample(sig * 32767.0))
            } else {
                // BBC white noise channel 0 with decay envelope 3
                if i % 6 == 0 {
                    lp = (rng >> 32) & 1 == 1 ? 1.0 : -1.0
                }
                let env = max(0.0, 1.0 - t * 1.1)
                out.append(clampSample(lp * env * 0.32 * 32767.0))
            }
        }
        return out
    }

    public static func starshipExplosion(hires: Bool) -> [Int16] {
        let dur = 1.6
        let n = Int(dur * Double(sampleRate))
        var out = [Int16](); out.reserveCapacity(n)
        var rng = UInt64(0xDEADBEEF)
        var lp = 0.0
        var subPhase = 0.0
        for i in 0..<n {
            let t = Double(i) / Double(n)
            lcg(&rng)
            if hires {
                let white = (Double(rng >> 32) / 4294967296.0) * 2.0 - 1.0
                lp = lp * 0.92 + white * 0.08
                subPhase += 2.0 * .pi * (68.0 * pow(0.35, t)) / Double(sampleRate)
                let env = exp(-t * 2.1)
                out.append(clampSample((lp * 0.75 + sin(subPhase) * 0.5) * env * 0.72 * 32767.0))
            } else {
                let hold = max(4, Int(4.0 + t * 26.0))
                if i % hold == 0 {
                    lp = (rng >> 32) & 1 == 1 ? 1.0 : -1.0
                }
                let env = max(0.0, 1.0 - t * 0.95)
                out.append(clampSample(lp * env * 0.35 * 32767.0))
            }
        }
        return out
    }

    public static func lowEnergyBeep(hires: Bool) -> [Int16] {
        let dur = 0.08
        let n = Int(dur * Double(sampleRate))
        var out = [Int16](); out.reserveCapacity(n)
        var phase = 0.0
        let freq = hires ? 880.0 : bbcFreq(200.0)
        for i in 0..<n {
            let t = Double(i) / Double(n)
            phase += (hires ? 2.0 * .pi : 1.0) * freq / Double(sampleRate)
            let wave = hires ? (sin(phase) * 0.8 + sin(phase * 2.0) * 0.2) : (fmod(phase, 1.0) < 0.5 ? 1.0 : -1.0)
            let env = sin(min(1.0, t * 8.0) * .pi * 0.5) * min(1.0, (1.0 - t) * 8.0)
            out.append(clampSample(wave * env * 0.28 * 32767.0))
        }
        return out
    }

    public static func escapeCapsuleBeep(hires: Bool) -> [Int16] {
        let dur = 0.09
        let n = Int(dur * Double(sampleRate))
        var out = [Int16](); out.reserveCapacity(n)
        var phase = 0.0
        let freq = hires ? 660.0 : bbcFreq(100.0)
        for i in 0..<n {
            let t = Double(i) / Double(n)
            phase += (hires ? 2.0 * .pi : 1.0) * freq / Double(sampleRate)
            let wave = hires ? sin(phase) : (fmod(phase, 1.0) < 0.5 ? 1.0 : -1.0)
            let env = max(0.0, 1.0 - t * 1.1)
            out.append(clampSample(wave * env * 0.25 * 32767.0))
        }
        return out
    }
}
