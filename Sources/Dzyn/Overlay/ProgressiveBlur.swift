import AppKit
import DzynCore

/// The shade of `NotchShade`: a live blur of whatever lies behind it under a black that pours out of the notch. The
/// window server does the blurring; nothing is captured.
///
/// The variable radius comes from private Core Animation classes (`CABackdropLayer`, the `variableBlur` filter).
/// Where they are missing, a system material faded out by the same mask stands in.
final class ProgressiveBlurView: NSView {
    private static let radius = 26.0
    private static let columns = 220, rows = 68
    private static let steps = 42  // pictures of the shade growing: one a frame at 120 Hz over its 0.35 s

    private let shade: NotchShade

    private let backdrop: CALayer?
    private let fallback: NSVisualEffectView?
    private let dim = NSView()  // a view, so that it stacks above the fallback and below the content

    private var pictures: [(blur: CGImage, dim: CGImage)] = []  // from nothing to all of it
    private var playback = Playback(last: ProgressiveBlurView.steps)

    init(frame: NSRect, shade: NotchShade) {
        self.shade = shade
        let backdropClass = NSClassFromString("CABackdropLayer") as? CALayer.Type
        if backdropClass != nil, Self.filter(mask: nil) != nil {
            backdrop = backdropClass!.init()
            fallback = nil
        } else {
            backdrop = nil
            let effect = NSVisualEffectView()
            effect.material = .hudWindow
            effect.blendingMode = .behindWindow
            effect.state = .active
            fallback = effect
        }
        super.init(frame: frame)
        wantsLayer = true
        if let backdrop {
            backdrop.setValue(true, forKey: "windowServerAware")
            backdrop.setValue("dev.dzyn.strip", forKey: "groupName")
            layer!.addSublayer(backdrop)
        }
        if let fallback {
            fallback.autoresizingMask = [.width, .height]
            fallback.frame = bounds
            addSubview(fallback)
        }
        dim.wantsLayer = true
        dim.autoresizingMask = [.width, .height]
        dim.frame = bounds
        addSubview(dim)
        set(0)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        backdrop?.frame = bounds
        CATransaction.commit()
    }

    /// Draws the pictures ahead of time.
    func prepare() {
        guard pictures.isEmpty else { return }
        pictures = (0...Self.steps).map { step in
            let t = Double(step) / Double(Self.steps)
            return images(spread: t * t * (3 - 2 * t))
        }
    }

    /// Grows the shade out of the notch (`spread` 1) or draws it back (0), from wherever it is.
    func move(to spread: Double, wholeDuration: Double, delay: Double = 0) {
        prepare()
        let run = playback.move(to: Int(spread * Double(Self.steps)), wholeDuration: wholeDuration, delay: delay,
                                now: CACurrentMediaTime())
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        set(run.pictures.last!)
        if let backdrop {
            play(run.pictures.map { pictures[$0].blur }, on: backdrop, keyPath: "filters.shade.inputMaskImage",
                 duration: run.duration, delay: delay)
        }
        play(run.pictures.map { pictures[$0].dim }, on: dim.layer!, keyPath: "contents",
             duration: run.duration, delay: delay)
        CATransaction.commit()
    }

    private func set(_ step: Int) {
        let (mask, black) = pictures.isEmpty ? images(spread: 0) : pictures[step]
        // a new filter each time: Core Animation does not notice a change inside one it already has
        if let backdrop { backdrop.filters = Self.filter(mask: mask).map { [$0] } ?? [] }
        fallback?.maskImage = NSImage(cgImage: mask, size: bounds.size)
        fallback?.isHidden = step == 0
        dim.layer!.contents = black
    }

    private static func filter(mask: CGImage?) -> NSObject? {
        let make = NSSelectorFromString("filterWithType:")
        guard let filterClass = NSClassFromString("CAFilter") as? NSObject.Type, filterClass.responds(to: make),
              let filter = filterClass.perform(make, with: "variableBlur")?.takeUnretainedValue() as? NSObject
        else { return nil }
        filter.setValue("shade", forKey: "name")  // by which the animation finds it
        filter.setValue(radius, forKey: "inputRadius")
        filter.setValue(true, forKey: "inputNormalizeEdges")
        if let mask { filter.setValue(mask, forKey: "inputMaskImage") }
        return filter
    }

    /// The blur's mask and the black over it, each black with its strength as opacity.
    private func images(spread: Double) -> (blur: CGImage, dim: CGImage) {
        var blur = [UInt8](repeating: 0, count: Self.columns * Self.rows * 4), dim = blur
        for row in 0..<Self.rows {  // the first row of the data is the top of the image
            for column in 0..<Self.columns {
                let s = shade.strength(x: Double(column) / Double(Self.columns - 1) * shade.width,
                                       y: Double(row) / Double(Self.rows - 1) * shade.height, spread: spread)
                let index = (row * Self.columns + column) * 4 + 3
                blur[index] = UInt8((s.blur * 255).rounded())
                // a long fade in eight bits shows steps; a fixed scatter of half a level hides them
                let scatter = s.dim > 0.004 && s.dim < 0.996 ? Double((column * 7 + row * 13) % 11) / 11 - 0.5 : 0
                dim[index] = UInt8(min(max(s.dim * 255 + scatter, 0), 255).rounded())
            }
        }
        return (Self.image(blur), Self.image(dim))
    }

    private static func image(_ pixels: [UInt8]) -> CGImage {
        CGImage(width: columns, height: rows, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: columns * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: CGDataProvider(data: Data(pixels) as CFData)!, decode: nil, shouldInterpolate: true,
                intent: .defaultIntent)!
    }
}
