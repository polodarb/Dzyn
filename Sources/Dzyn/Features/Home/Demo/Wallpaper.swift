import AppKit
import ImageIO

/// The desktop picture of the main screen, at most 2048 pixels across, or a dark gradient when it cannot be read.
enum Wallpaper {
    static func current() -> CGImage {
        guard let screen = NSScreen.main, let url = NSWorkspace.shared.desktopImageURL(for: screen),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceThumbnailMaxPixelSize: 2048,
              ] as CFDictionary)
        else { return gradient() }
        return image
    }

    private static func gradient() -> CGImage {
        let size = 512
        let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let colors = [CGColor(red: 0.05, green: 0.12, blue: 0.2, alpha: 1), CGColor(red: 0.18, green: 0.38, blue: 0.5, alpha: 1)]
        let gradient = CGGradient(colorsSpace: nil, colors: colors as CFArray, locations: [0, 1])!
        context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: size, y: size), options: [])
        return context.makeImage()!
    }
}
