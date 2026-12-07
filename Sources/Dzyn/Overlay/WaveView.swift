import AppKit
import DzynCore

/// Bends whatever lies behind the window as the ripple of `WaveField` passes. The window server does it to the live
/// screen; nothing is captured.
///
/// Uses private Core Animation classes (`CABackdropLayer`, the `displacementMap` filter). Where they are missing there
/// is simply no ripple.
final class WaveView: NSView {
    private static let mapStep = 3.0  // points per pixel of the displacement map
    private static let steps = 90  // pictures of the ripple's way out: one a frame at 120 Hz over its 0.75 s
    /// The filter moves a pixel by `amount * (map - neutral)`, so this amount holds shifts of just over the field's
    /// largest either way.
    private static let amount = WaveField.maximumShift * 2 + 2
    private static let neutral = 128.0 / 255
    private static let mapPath = "filters.wave.inputMaskImage"

    private let field: WaveField
    private let backdrop: CALayer?
    private var maps: [CGImage] = []
    private var mapsSpace: CGColorSpace?
    private var playback = Playback(last: WaveView.steps)
    private var run = 0

    init(frame: NSRect, field: WaveField) {
        self.field = field
        let backdropClass = NSClassFromString("CABackdropLayer") as? CALayer.Type
        backdrop = Self.filter(map: nil) == nil ? nil : backdropClass?.init()
        super.init(frame: frame)
        wantsLayer = true
        guard let backdrop else { return }
        backdrop.setValue(true, forKey: "windowServerAware")
        backdrop.setValue("dev.dzyn.wave", forKey: "groupName")
        backdrop.frame = bounds
        backdrop.isHidden = true
        layer!.addSublayer(backdrop)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// Draws the maps ahead of time, for the colour space of the screen the view is going to be on.
    func prepare(for screen: NSScreen) {
        // in the screen's own colour space, so that no conversion bends the numbers on the way
        let space = screen.colorSpace?.cgColorSpace ?? CGColorSpaceCreateDeviceRGB()
        guard backdrop != nil, mapsSpace != space else { return }
        mapsSpace = space
        maps = (0...Self.steps).map { map(progress: Double($0) / Double(Self.steps), in: space) }
    }

    /// Sends the ripple out of the notch (`progress` 1) or draws it back in (0), from wherever it is. At either end the
    /// screen is left alone.
    func move(to progress: Double, wholeDuration: Double) {
        guard let backdrop, !maps.isEmpty else { return }
        let (pictures, duration) = playback.move(to: Int(progress * Double(Self.steps)),
                                                 wholeDuration: wholeDuration, now: CACurrentMediaTime())
        run += 1
        let mine = run
        guard duration > 0, let filter = Self.filter(map: maps[pictures.last!]) else { return rest() }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        CATransaction.setCompletionBlock { [weak self] in
            if self?.run == mine { self?.rest() }
        }
        backdrop.filters = [filter]
        backdrop.isHidden = false
        play(pictures.map { maps[$0] }, on: backdrop, keyPath: Self.mapPath, duration: duration)
        CATransaction.commit()
    }

    /// A fainter ripple out of the notch again and again, until the next `move` or `rest`.
    func pulse() {
        guard let backdrop, let still = maps.last, let filter = Self.filter(map: still) else { return }
        run += 1
        filter.setValue(Self.amount * WaveField.pulseStrength, forKey: "inputAmount")
        let animation = CAKeyframeAnimation(keyPath: Self.mapPath)
        animation.values = maps + [still]
        let share = WaveField.pulseDuration / WaveField.pulsePeriod
        animation.keyTimes = (0...Self.steps).map { NSNumber(value: Double($0) / Double(Self.steps) * share) } + [1]
        animation.calculationMode = .discrete
        animation.duration = WaveField.pulsePeriod
        animation.repeatCount = .infinity
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        backdrop.filters = [filter]
        backdrop.isHidden = false
        backdrop.add(animation, forKey: Self.mapPath)
        CATransaction.commit()
    }

    /// Nothing for the window server to do between ripples.
    func rest() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        backdrop?.removeAllAnimations()
        backdrop?.isHidden = true
        CATransaction.commit()
    }

    private static func filter(map: CGImage?) -> NSObject? {
        let make = NSSelectorFromString("filterWithType:")
        guard let filterClass = NSClassFromString("CAFilter") as? NSObject.Type, filterClass.responds(to: make),
              let filter = filterClass.perform(make, with: "displacementMap")?.takeUnretainedValue() as? NSObject
        else { return nil }
        filter.setValue("wave", forKey: "name")  // by which the animation finds it
        filter.setValue(amount, forKey: "inputAmount")
        filter.setValue(NSValue(point: NSPoint(x: neutral, y: neutral)), forKey: "inputOffset")
        if let map { filter.setValue(map, forKey: "inputMaskImage") }
        return filter
    }

    /// Red and green say where each pixel is fetched from, across and up; blue is how much of the result shows.
    private func map(progress: Double, in space: CGColorSpace) -> CGImage {
        let columns = Int(field.width / Self.mapStep), rows = Int(field.height / Self.mapStep)
        var pixels = [UInt8](repeating: 255, count: columns * rows * 4)
        func encode(_ shift: Double) -> UInt8 { UInt8(((Self.neutral + shift / Self.amount) * 255).rounded()) }
        for row in 0..<rows {  // the first row of the data is the top of the image
            for column in 0..<columns {
                let shift = field.displacement(x: Double(column) / Double(columns - 1) * field.width,
                                               y: Double(row) / Double(rows - 1) * field.height, progress: progress)
                pixels[(row * columns + column) * 4] = encode(shift.x)
                pixels[(row * columns + column) * 4 + 1] = encode(shift.y)
            }
        }
        return CGImage(width: columns, height: rows, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: columns * 4,
                       space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: CGDataProvider(data: Data(pixels) as CFData)!, decode: nil, shouldInterpolate: true,
                       intent: .defaultIntent)!
    }
}
