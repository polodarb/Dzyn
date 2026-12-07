import Foundation

/// The dictation the home screen plays over and over: the key goes down, the overlay pours out of the notch, words
/// arrive the way the recognizer sends them, the key goes down again and the overlay draws back. Times in seconds.
public struct DemoScript {
    public static let cycle = 8.0, firstPress = 0.6, secondPress = 5.4
    public static let pulseDelay = WaveField.pulseDelay, pulsePeriod = WaveField.pulsePeriod
    public static let pulseDuration = WaveField.pulseDuration, pulseStrength = WaveField.pulseStrength

    public struct Frame: Equatable {
        /// How far the shade has grown out of the notch, as `NotchShade` takes it.
        public let spread: Double
        /// How far the ripple has travelled, as `WaveField` takes it, and how strong it is.
        public let wave: Double
        public let waveStrength: Double
        public let overlayVisible: Bool
        public let level: Float
        public let committed, partial: String
        /// What has been typed into the field so far.
        public let typed: String
        /// 0 up, 1 all the way down; a little below 0 as it springs back.
        public let keyDepth: Double
        public let keyLight: Double
    }

    private static let speech: [(at: Double, committed: String, partial: String)] = [
        (1.15, "", "Let\u{2019}s"),
        (1.45, "", "Let\u{2019}s move the"),
        (1.75, "", "Let\u{2019}s move the release"),
        (2.05, "", "Let\u{2019}s move the release to Thursday"),
        (2.35, first, ""),
        (2.65, first, "I\u{2019}ll"),
        (2.95, first, "I\u{2019}ll sent the"),
        (3.25, first, "I\u{2019}ll send the notes"),
        (3.55, first, "I\u{2019}ll send the notes tonight"),
        (3.9, first + " " + second, ""),
    ]
    private static let first = "Let\u{2019}s move the release to Thursday.", second = "I\u{2019}ll send the notes tonight."
    private static let springBack: [(at: Double, depth: Double)] = [(0, 0), (0.16, 1), (0.42, 0.75), (0.66, -0.25), (0.84, 0.08), (1, 0)]
    private static let pressDuration = 0.62

    private let holdsKey: Bool

    public init(holdsKey: Bool) { self.holdsKey = holdsKey }

    public func frame(at time: Double) -> Frame {
        let t = time.truncatingRemainder(dividingBy: Self.cycle)
        let words = Self.speech.last { $0.at <= t }
        let ripple = wave(t)
        return Frame(spread: spread(t), wave: ripple.progress, waveStrength: ripple.strength, overlayVisible: t >= Self.firstPress && t < Self.secondPress,
                     level: level(t), committed: words?.committed ?? "", partial: words?.partial ?? "",
                     typed: words?.committed ?? "", keyDepth: keyDepth(t), keyLight: keyLight(t))
    }

    private func spread(_ t: Double) -> Double {
        if t < Self.firstPress { return 0 }
        if t < Self.secondPress + 0.15 { return smoothstep(0, 1, (t - Self.firstPress) / 0.35) }
        return smoothstep(0, 1, 1 - (t - Self.secondPress - 0.15) / 0.35)
    }

    private func wave(_ t: Double) -> (progress: Double, strength: Double) {
        if t < Self.firstPress { return (0, 1) }
        if t >= Self.secondPress { return (max(1 - (t - Self.secondPress) / 0.5, 0), 1) }
        let since = t - Self.firstPress - Self.pulseDelay
        guard since >= 0 else { return (min((t - Self.firstPress) / 0.75, 1), 1) }
        let phase = since.truncatingRemainder(dividingBy: Self.pulsePeriod)
        return phase < Self.pulseDuration ? (phase / Self.pulseDuration, Self.pulseStrength) : (1, 1)
    }

    private func level(_ t: Double) -> Float {
        guard t > Self.firstPress + 0.3, t < 3.95 else { return 0 }
        let speaking = 0.55 + 0.45 * sin(t * 7.3) * sin(t * 2.1 + 1)
        return Float(min(max(speaking * (0.6 + 0.4 * abs(sin(t * 13.7))), 0), 1))
    }

    private func keyDepth(_ t: Double) -> Double {
        let first = (t - Self.firstPress) / Self.pressDuration, second = (t - Self.secondPress) / Self.pressDuration
        guard holdsKey else { return Self.press(first) + Self.press(second) }
        if t < Self.firstPress { return 0 }
        if t < Self.secondPress { return first < 0.16 ? Self.press(first) : 0.8 }
        return Self.press(0.42 + second)
    }

    private func keyLight(_ t: Double) -> Double {
        let idle = 0.3 + 0.1 * sin(t * 2 * .pi / 3.2)
        guard t >= Self.firstPress, t < Self.secondPress + 0.4 else { return idle }
        let rise = min((t - Self.firstPress) / 0.12, 1), fall = max(min((t - Self.secondPress) / 0.4, 1), 0)
        let listening = max(1 - (t - Self.firstPress) * 0.35, 0.78)
        return idle + (listening - idle) * rise * (1 - fall)
    }

    private static func press(_ x: Double) -> Double {
        guard x > 0, x < 1 else { return 0 }
        let after = springBack.firstIndex { $0.at >= x }!
        let (a, b) = (springBack[after - 1], springBack[after])
        let k = (x - a.at) / (b.at - a.at)
        return a.depth + (b.depth - a.depth) * k * k * (3 - 2 * k)
    }
}
