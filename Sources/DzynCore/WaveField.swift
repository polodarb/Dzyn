import Foundation

/// The ring that bends the screen around the text: it leaves the outline of the notch and travels out, pushing the
/// screen ahead of it away as it passes. Points; `x` runs right and `y` down from the window's top left.
public struct WaveField {
    /// The furthest a pixel may be fetched from, which is all a displacement map can hold.
    public static let maximumShift = 14.0
    /// While a dictation listens, a fainter ripple leaves the notch again and again: from `pulseDelay` after the
    /// overlay appears, one every `pulsePeriod`, each `pulseDuration` long at `pulseStrength` of the first.
    public static let pulseDelay = 1.5, pulsePeriod = 1.8, pulseDuration = 1.1, pulseStrength = 0.35
    private static let amplitude = 13.0, ringWidth = 52.0
    private static let rise = 0.35  // the part of its run over which the ring gathers its strength
    private static let bow = 1.7  // flattens the ring, which would otherwise leave a low window at once

    public let width, height, notchWidth, notchHeight: Double

    public init(width: Double, height: Double, notchWidth: Double, notchHeight: Double) {
        self.width = width
        self.height = height
        self.notchWidth = notchWidth
        self.notchHeight = notchHeight
    }

    /// Where the pixel at a point is fetched from, relative to it; `y` of the result points up.
    public func displacement(x: Double, y: Double, progress: Double) -> (x: Double, y: Double) {
        guard progress > 0, progress < 1 else { return (0, 0) }
        // measured from the line along the middle of the notch, so that the ring has the notch's shape
        let half = notchWidth / 2, aside = x - width / 2
        let dx = aside - min(max(aside, -half), half), dy = (y - notchHeight / 2) * Self.bow
        let distance = (dx * dx + dy * dy).squareRoot()
        guard distance > 0 else { return (0, 0) }
        let start = notchHeight / 2 * Self.bow, reach = width / 2 - half - 40
        let front = start + (reach - start) * (1 - pow(1 - progress, 1.5))
        let off = (distance - front) / Self.ringWidth
        // nothing along the middle line itself, where the two sides pull opposite ways
        let outside = smoothstep(0, start, distance)
        // next to nothing as it leaves the notch, where it moves fastest and the eye is
        let energy = smoothstep(0, Self.rise, progress) * pow(1 - progress, 0.7)
        // still at the window's edges, where bent and unbent screen would meet in a seam
        let edge = smoothstep(0, 50, min(x, width - x)) * smoothstep(0, 50, height - y) * smoothstep(0, 16, y)
        let shift = Self.amplitude * exp(-off * off) * energy * edge * outside
        let ny = dy * Self.bow
        let length = (dx * dx + ny * ny).squareRoot()
        return (clamp(-dx / length * shift), clamp(ny / length * shift))
    }

    private func clamp(_ value: Double) -> Double { min(max(value, -Self.maximumShift), Self.maximumShift) }
}
