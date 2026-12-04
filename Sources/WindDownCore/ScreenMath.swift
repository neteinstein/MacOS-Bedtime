import Foundation

/// The screen's colours as Wind-down changes them: each display's gamma table, scaled per channel.
/// Dimming scales all three channels down; warmth scales green a little and blue more, as a
/// lower colour temperature does.
public enum ScreenMath {
    /// How much each channel is kept, 0 to 1.
    public struct Channels: Equatable, Sendable {
        public var red: Double
        public var green: Double
        public var blue: Double

        public init(red: Double, green: Double, blue: Double) {
            self.red = red
            self.green = green
            self.blue = blue
        }

        public static let identity = Channels(red: 1, green: 1, blue: 1)
    }

    /// The colour temperature of a screen with no warmth, in kelvin.
    public static let neutralKelvin = 6500.0
    /// The colour temperature at full warmth: about a candle's.
    public static let warmestKelvin = 2300.0

    /// The colour temperature for `warmth`, 0 to 1.
    public static func kelvin(forWarmth warmth: Double) -> Double {
        let warmth = min(max(warmth, 0), 1)
        return neutralKelvin - warmth * (neutralKelvin - warmestKelvin)
    }

    /// A blackbody's colour at `kelvin`, 0 to 1 per channel (Tanner Helland's fit).
    public static func blackbody(kelvin: Double) -> Channels {
        let t = min(max(kelvin, 1000), 40000) / 100
        let red = t <= 66 ? 255 : 329.698727446 * pow(t - 60, -0.1332047592)
        let green = t <= 66 ? 99.4708025861 * log(t) - 161.1195681661 : 288.1221695283 * pow(t - 60, -0.0755148492)
        let blue = t >= 66 ? 255 : t <= 19 ? 0 : 138.5177312231 * log(t - 10) - 305.0447927307
        func unit(_ value: Double) -> Double { min(max(value, 0), 255) / 255 }
        return Channels(red: unit(red), green: unit(green), blue: unit(blue))
    }

    /// How much of each channel to keep for `dim` (0 to `Rule.maxDim`) and `warmth` (0 to 1).
    /// No dim and no warmth keeps everything.
    public static func channels(dim: Double, warmth: Double) -> Channels {
        let brightness = 1 - min(max(dim, 0), Rule.maxDim)
        let neutral = blackbody(kelvin: neutralKelvin)
        let warm = blackbody(kelvin: kelvin(forWarmth: warmth))
        func ratio(_ a: Double, _ b: Double) -> Double { b > 0 ? min(1, a / b) : 1 }
        return Channels(red: brightness * ratio(warm.red, neutral.red),
                        green: brightness * ratio(warm.green, neutral.green),
                        blue: brightness * ratio(warm.blue, neutral.blue))
    }

    /// `table` (one channel of a display's own gamma table) scaled by `factor`.
    public static func scaled(_ table: [Float], by factor: Double) -> [Float] {
        let factor = Float(min(max(factor, 0), 1))
        return table.map { $0 * factor }
    }

    /// An identity table of `count` steps, for a display whose own table can't be read.
    public static func identityTable(count: Int) -> [Float] {
        guard count > 1 else { return [1] }
        return (0..<count).map { Float($0) / Float(count - 1) }
    }
}

/// The volume as a rule takes it down and brings it back.
public enum SoundMath {
    /// The volume to set for `silence` (0 to 1, 1 is muted) when it was `previous` before the rule.
    /// It goes down in a curve that sounds even to the ear, rather than in a straight line
    /// that drops off at the end.
    public static func volume(previous: Double, silence: Double) -> Double {
        let silence = min(max(silence, 0), 1)
        let kept = 1 - silence
        return min(max(previous, 0), 1) * kept * kept
    }

    /// Two volumes that differ by less than this are the same: devices round what they're given.
    public static let tolerance = 0.02

    public static func same(_ a: Double, _ b: Double) -> Bool { abs(a - b) < tolerance }
}
