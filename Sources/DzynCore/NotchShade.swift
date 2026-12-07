import Foundation

/// What pours out of the notch under the text: black that swallows the notch, thinning into a blur of the screen.
/// Points; `x` runs right and `y` down from the window's top left, the notch hanging at the top centre.
public struct NotchShade {
    private static let reachAcross = 300.0, reachDown = 220.0

    public let width, height, notchWidth, notchHeight: Double

    public init(width: Double, height: Double, notchWidth: Double, notchHeight: Double) {
        self.width = width
        self.height = height
        self.notchWidth = notchWidth
        self.notchHeight = notchHeight
    }

    /// How strong the blur and the black are at a point, 0–1. `spread` is how far both have grown out of the notch.
    public func strength(x: Double, y: Double, spread: Double) -> (blur: Double, dim: Double) {
        guard spread > 0 else { return (0, 0) }
        let across = max(abs(x - width / 2) - notchWidth / 2 + 8, 0) / Self.reachAcross
        let down = max(y - notchHeight * 0.55, 0) / Self.reachDown
        let distance = min((across * across + down * down).squareRoot() / spread, 1)
        let arriving = min(spread * 2.5, 1)
        // the blur spends most of the way at small radii, where the eye reads the change: no edge to be found
        let blur = min(1.6 * pow(1 - distance, 2), 1)
        // the black holds where the words are and then lets go, long and soft
        return (blur * arriving, (1 - smoothstep(0.16, 0.98, distance)) * arriving)
    }
}

func smoothstep(_ from: Double, _ to: Double, _ value: Double) -> Double {
    let t = min(max((value - from) / (to - from), 0), 1)
    return t * t * (3 - 2 * t)
}
