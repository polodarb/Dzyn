// Draws the app icon, white voice bars on black, and packs it: swift make_icon.swift <out.icns>
import AppKit

let out = URL(fileURLWithPath: CommandLine.arguments[1])
let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("dzyn-\(UUID().uuidString).iconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: iconset) }

func png(_ pixels: Int) -> Data {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                                  samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                  bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let unit = CGFloat(pixels) / 1024  // drawn on the 1024 grid: an 824 tile with room around it
    NSColor.black.setFill()
    NSBezierPath(roundedRect: NSRect(x: 100 * unit, y: 100 * unit, width: 824 * unit, height: 824 * unit),
                 xRadius: 186 * unit, yRadius: 186 * unit).fill()
    NSColor.white.setFill()
    for (i, height) in [150, 300, 430, 250, 130].enumerated() {
        let bar = NSRect(x: (272 + CGFloat(i) * 106) * unit, y: (512 - CGFloat(height) / 2) * unit,
                         width: 56 * unit, height: CGFloat(height) * unit)
        NSBezierPath(roundedRect: bar, xRadius: 28 * unit, yRadius: 28 * unit).fill()
    }
    NSGraphicsContext.current?.flushGraphics()
    return bitmap.representation(using: .png, properties: [:])!
}

for size in [16, 32, 128, 256, 512] {
    try png(size).write(to: iconset.appendingPathComponent("icon_\(size)x\(size).png"))
    try png(size * 2).write(to: iconset.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
let pack = try Process.run(URL(fileURLWithPath: "/usr/bin/iconutil"), arguments: ["-c", "icns", iconset.path, "-o", out.path])
pack.waitUntilExit()
guard pack.terminationStatus == 0 else { fatalError("iconutil failed") }
