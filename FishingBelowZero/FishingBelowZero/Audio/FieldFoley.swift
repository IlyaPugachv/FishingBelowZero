import Foundation

nonisolated enum FieldFoley {
    private static let rate = 24_000

    static func record(_ cue: LakeCue) -> Data {
        let frames = Int(cue.duration * Double(rate))
        var bytes = Data(capacity: 44 + 2 * frames)
        bytes.append(contentsOf: "RIFF".utf8)
        bytes.writePCM(UInt32(36 + 2 * frames))
        bytes.append(contentsOf: "WAVEfmt ".utf8)
        bytes.writePCM(UInt32(16))
        bytes.writePCM(UInt16(1))
        bytes.writePCM(UInt16(1))
        bytes.writePCM(UInt32(rate))
        bytes.writePCM(UInt32(2 * rate))
        bytes.writePCM(UInt16(2))
        bytes.writePCM(UInt16(16))
        bytes.append(contentsOf: "data".utf8)
        bytes.writePCM(UInt32(2 * frames))
        var grain = Drift()
        for index in 0..<frames {
            let time = Double(index) / Double(rate)
            let level = Double(index) / Double(frames)
            let start = min(1, time * 1200)
            let finish = min(1, (cue.duration - time) * 145)
            grain.advance()
            let wave = effect(cue, at: time, phase: level, grain: grain)
            bytes.writePCM(Int16(tanh(wave * 1.15) * finish * start * 25_000))
        }
        return bytes
    }

    private nonisolated struct Drift {
        var seed: UInt64 = 17117
        var air = 0.0
        var snow = 0.0
        var edge = 0.0

        mutating func advance() {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            let sample = Double(seed >> 40) / 8_388_608 - 1
            snow += 0.38 * (sample - snow)
            air += 0.048 * (sample - air)
            edge = sample - snow
        }
    }

    private static func effect(_ cue: LakeCue, at t: Double, phase u: Double, grain: Drift) -> Double {
        switch cue {
        case .tap:
            return latch(t, grain) * 0.66
        case .select:
            return latch(t, grain) * 0.47 + latch(t - 0.032, grain) * 0.36
        case .mira:
            let glow = ring(t - 0.02, 2162, 45) * 0.24
            return latch(t, grain) * 0.66 + glow
        case .map, .journal:
            let angle = cue == .map ? u : 1 - u
            let slide = sin(Double.pi * u) * (0.32 + 0.28 * angle)
            let paper = (grain.snow + grain.air + grain.edge * 0.12) * slide
            return paper + latch(t, grain) * 0.3
        case .hint:
            let friction = grain.snow * (0.2 + u * 0.17)
            let tension = sin(2 * Double.pi * t * (550 + 1400 * t))
            return (tension * 0.12 + friction) * sin(Double.pi * u)
        case .find:
            return crystal(t, grain)
        case .miss:
            let breakage = grain.snow * (0.4 + 0.26 * cos(352 * t))
            return (breakage + grain.air * 1.3) * exp(-28 * t)
        case .soft:
            return (grain.air + 0.12 * grain.snow) * sin(Double.pi * u) * 0.65
        case .win, .badge:
            let breath = grain.air * sin(u * Double.pi) * exp(-u * 2.4)
            let shine = ring(t - 0.072, 2579, 8) * 0.13 + ring(t - 0.116, 3714, 10) * 0.09
            let metal = cue == .badge ? ring(t - 0.194, 1237, 5.2) * 0.15 : 0
            return crystal(t, grain) + 1.15 * breath + shine + metal
        case .error:
            return knock(t, grain) + 0.44 * knock(t - 0.068, grain)
        case .warning:
            return knock(t, grain) * 0.8 + latch(t - 0.047, grain) * 0.36
        }
    }

    private static func crystal(_ t: Double, _ grain: Drift) -> Double {
        let glass = ring(t, 1847, 18) * 0.36 + ring(t, 3106, 24) * 0.25
        let fracture = ring(t - 0.016, 4833, 35) * 0.12 + grain.edge * exp(-90 * t) * 0.21
        return glass + fracture + grain.air * exp(-14 * t) * 0.75
    }

    private static func latch(_ t: Double, _ grain: Drift) -> Double {
        guard t >= 0 else { return 0 }
        let edge = (grain.edge * 0.66 + grain.snow * 0.44) * exp(-180 * t)
        return edge + 0.48 * ring(t, 872, 90) + 0.31 * ring(t, 2397, 105)
    }

    private static func knock(_ t: Double, _ grain: Drift) -> Double {
        guard t >= 0 else { return 0 }
        let wood = ring(t, 195, 40) * 0.48 + ring(t, 422, 55) * 0.35
        return wood + (grain.snow + grain.air) * exp(-70 * t) * 0.68
    }

    private static func ring(_ t: Double, _ frequency: Double, _ damping: Double) -> Double {
        guard t >= 0 else { return 0 }
        return sin(2 * Double.pi * frequency * t) * exp(-damping * t)
    }
}

private extension Data {
    nonisolated mutating func writePCM<T: FixedWidthInteger>(_ value: T) {
        var sample = value.littleEndian
        Swift.withUnsafeBytes(of: &sample) { bytes in
            append(contentsOf: bytes)
        }
    }
}
