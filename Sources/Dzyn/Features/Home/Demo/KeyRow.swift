import AppKit
import DzynCore

/// The keys around the dictation key, as the demo shows them: the row it is in and the one next to it. The function
/// row is the top one: in front of it lies the row of digits, behind it the hinge and the screen.
struct KeyRow {
    struct Key {
        let x, z, width, depth: Float
        let label: String
        let symbol: String?
        let glyph: String?
    }

    static let pitch: Float = 1.1, gap: Float = 0.1

    let keys: [Key]
    let target: Int
    /// Where the keyboard ends behind the row and the screen rises, for the top row; nil for the others.
    let edge: Float?

    init(for key: DictationKey) {
        let row: [(String, String?, String?)], next: [String], target: Int, depth: Float
        switch key {
        case .microphone:
            row = [("F3", "rectangle.3.group", nil), ("F4", "magnifyingglass", nil), ("F5", "mic", nil),
                   ("F6", "moon", nil), ("F7", "backward", nil)]
            next = ["# 3", "$ 4", "% 5", "^ 6", "& 7"]
            (target, depth) = (2, 0.55)
        case .fn:
            row = [("fn", "globe", nil), ("control", nil, "\u{2303}"), ("option", nil, "\u{2325}"), ("command", nil, "\u{2318}")]
            next = ["shift", "Z", "X", "C"]
            (target, depth) = (0, 1)
        case .rightOption:
            row = [("command", nil, "\u{2318}"), ("option", nil, "\u{2325}"), ("", "arrowtriangle.left.fill", nil),
                   ("", "arrowtriangle.up.fill", nil)]
            next = [".", "/", "shift", ""]
            (target, depth) = (1, 1)
        case .rightCommand:
            row = [("", nil, nil), ("command", nil, "\u{2318}"), ("option", nil, "\u{2325}"), ("", "arrowtriangle.left.fill", nil)]
            next = ["M", ",", ".", "/"]
            (target, depth) = (1, 1)
        }
        let isTop = key == .microphone
        let nextZ = (depth / 2 + Self.gap + 0.5) * (isTop ? -1 : 1)
        keys = row.enumerated().map { index, key in
            Key(x: Float(index - target) * Self.pitch, z: 0, width: 1, depth: depth, label: key.0, symbol: key.1, glyph: key.2)
        } + next.enumerated().map { index, label in
            Key(x: Float(index - target) * Self.pitch + (isTop ? -0.3 : 0.12), z: nextZ, width: 1, depth: 1,
                label: label, symbol: nil, glyph: nil)
        }
        self.target = target
        edge = isTop ? depth / 2 + 0.42 : nil
    }
}

/// The legends of a row, white on clear, one 256-pixel cell per key, for the keyboard shader.
enum KeyLegends {
    static let cell = 256, cells = 10

    static func atlas(_ row: KeyRow) -> CGImage {
        let width = cell * cells
        let context = CGContext(data: nil, width: width, height: cell, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.translateBy(x: 0, y: CGFloat(cell))
        context.scaleBy(x: 1, y: -1)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        for (index, key) in row.keys.enumerated() {
            let height = CGFloat(cell) * CGFloat(key.depth / key.width)
            let box = CGRect(x: CGFloat(index * cell), y: (CGFloat(cell) - height) / 2, width: CGFloat(cell), height: height)
            draw(key, in: box)
        }
        NSGraphicsContext.restoreGraphicsState()
        return context.makeImage()!
    }

    private static func draw(_ key: KeyRow.Key, in box: CGRect) {
        if let symbol = key.symbol {
            let size = box.height * (key.label.isEmpty ? 0.3 : 0.32)
            let configuration = NSImage.SymbolConfiguration(pointSize: size, weight: .regular)
                .applying(.init(paletteColors: [.white]))
            if let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?.withSymbolConfiguration(configuration) {
                let place = key.label.isEmpty || key.glyph != nil ? box.midY : box.minY + box.height * 0.38
                let x = key.label == "fn" ? box.minX + box.width * 0.14 : box.midX - image.size.width / 2
                let y = key.label == "fn" ? box.maxY - box.height * 0.2 - image.size.height : place - image.size.height / 2
                image.draw(in: CGRect(x: x, y: y, width: image.size.width, height: image.size.height))
            }
        }
        if let glyph = key.glyph {
            text(glyph, size: box.height * 0.16, right: box.maxX - box.width * 0.12, centreY: box.minY + box.height * 0.26)
            text(key.label, size: box.height * 0.13, right: box.maxX - box.width * 0.12, centreY: box.minY + box.height * 0.8)
        } else if key.label == "fn" {
            text("fn", size: box.height * 0.16, right: box.maxX - box.width * 0.12, centreY: box.minY + box.height * 0.26)
        } else if key.symbol != nil, !key.label.isEmpty {
            text(key.label, size: box.height * 0.17, centreX: box.midX, centreY: box.minY + box.height * 0.76)
        } else if key.label.contains(" ") {
            let parts = key.label.split(separator: " ").map(String.init)
            text(parts[0], size: box.height * 0.13, centreX: box.midX, centreY: box.minY + box.height * 0.32)
            text(parts[1], size: box.height * 0.13, centreX: box.midX, centreY: box.minY + box.height * 0.66)
        } else if !key.label.isEmpty {
            text(key.label, size: box.height * (key.label.count > 2 ? 0.11 : 0.16), centreX: box.midX, centreY: box.midY)
        }
    }

    private static func text(_ string: String, size: CGFloat, centreX: CGFloat? = nil, right: CGFloat? = nil, centreY: CGFloat) {
        let attributed = NSAttributedString(string: string, attributes: [
            .font: NSFont.systemFont(ofSize: size, weight: .medium), .foregroundColor: NSColor.white,
        ])
        let bounds = attributed.size()
        let x = right.map { $0 - bounds.width } ?? (centreX! - bounds.width / 2)
        attributed.draw(at: CGPoint(x: x, y: centreY - bounds.height / 2))
    }
}
