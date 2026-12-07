import DzynCore
import Metal
import MetalKit

/// The top of a screen around the notch, with the overlay's shade and ripple over the desktop picture. The shade and
/// the ripple come from `NotchShade` and `WaveField`, as in the overlay itself.
final class ScreenScene: NSObject, MTKViewDelegate {
    static let window = CGSize(width: 880, height: 270)
    static let notch = CGSize(width: 186, height: 32)
    /// How much of the screen's width is shown, in points: the window's middle part.
    static let shownWidth = 560.0

    private static let maskGrid = (columns: 220, rows: 68)
    private static let waveStep = 3.0
    private static let radii: [Float] = [3.25, 6.5, 13, 26]

    private struct Uniforms {
        var resolution: SIMD2<Float>, pointScale: Float, windowOffset: Float
        var coverOrigin: SIMD2<Float>, coverSize: SIMD2<Float>
        var windowSize: SIMD2<Float>, notchSize: SIMD2<Float>
        var maskGrid: SIMD2<Float>, waveGrid: SIMD2<Float>
    }

    private let gpu: GPU
    private let clock: DemoClock
    private let pipeline: MTLRenderPipelineState
    private let wallpaper: MTLTexture
    private let shade = NotchShade(width: window.width, height: window.height, notchWidth: notch.width, notchHeight: notch.height)
    private let field = WaveField(width: window.width, height: window.height, notchWidth: notch.width, notchHeight: notch.height)
    private let mask: MTLTexture, wave: MTLTexture
    private let waveGrid: (columns: Int, rows: Int)
    private var levels: [MTLTexture] = []
    private var levelsFor: CGSize = .zero
    private var shownWave = (progress: -1.0, strength: -1.0), shownSpread = -1.0

    init?(clock: DemoClock) {
        guard let gpu = GPU.shared,
              let pipeline = try? gpu.pipelines(source: ScreenShader.source, fragments: [("screen", .bgra8Unorm)]).first,
              let wallpaper = try? MTKTextureLoader(device: gpu.device).newTexture(cgImage: Wallpaper.current(), options: [
                  .origin: MTKTextureLoader.Origin.topLeft, .SRGB: false, .textureUsage: MTLTextureUsage.shaderRead.rawValue,
              ])
        else { return nil }
        waveGrid = (Int(Self.window.width / Self.waveStep), Int(Self.window.height / Self.waveStep))
        guard let mask = gpu.texture(width: Self.maskGrid.columns, height: Self.maskGrid.rows, format: .rg8Unorm, writable: false),
              let wave = gpu.texture(width: waveGrid.columns, height: waveGrid.rows, format: .rg16Float, writable: false)
        else { return nil }
        (self.gpu, self.clock, self.pipeline, self.wallpaper, self.mask, self.wave) = (gpu, clock, pipeline, wallpaper, mask, wave)
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        let size = view.drawableSize
        guard size.width > 0, let target = view.currentRenderPassDescriptor, let drawable = view.currentDrawable,
              let buffer = gpu.queue.makeCommandBuffer() else { return }
        let pointScale = size.width / Self.shownWidth
        let cover = max(size.width / Double(wallpaper.width), size.height / Double(wallpaper.height))
        if levelsFor != size { blurWallpaper(pixelsPerPoint: pointScale / cover, on: buffer, size: size) }
        let frame = clock.frame
        updateMask(spread: frame.spread)
        updateWave(progress: frame.wave, strength: frame.waveStrength)
        let shown = SIMD2(Float(size.width / cover / Double(wallpaper.width)), Float(size.height / cover / Double(wallpaper.height)))
        var uniforms = Uniforms(
            resolution: SIMD2(Float(size.width), Float(size.height)), pointScale: Float(pointScale),
            windowOffset: Float((Self.window.width - Self.shownWidth) / 2),
            coverOrigin: (SIMD2(1, 1) - shown) * 0.5, coverSize: shown,
            windowSize: SIMD2(Float(Self.window.width), Float(Self.window.height)),
            notchSize: SIMD2(Float(Self.notch.width), Float(Self.notch.height)),
            maskGrid: SIMD2(Float(Self.maskGrid.columns), Float(Self.maskGrid.rows)),
            waveGrid: SIMD2(Float(waveGrid.columns), Float(waveGrid.rows)))
        withUnsafeBytes(of: &uniforms) {
            gpu.draw(pipeline, into: target, on: buffer, uniforms: $0, textures: levels + [mask, wave])
        }
        buffer.present(drawable)
        buffer.commit()
    }

    private func blurWallpaper(pixelsPerPoint: Double, on buffer: MTLCommandBuffer, size: CGSize) {
        levelsFor = size
        let copies = Self.radii.compactMap { _ in gpu.texture(width: wallpaper.width, height: wallpaper.height, format: .bgra8Unorm) }
        levels = [wallpaper] + copies
        gpu.blur(levels, sigmas: Self.radii.map { $0 * Float(pixelsPerPoint) }, on: buffer)
    }

    private func updateMask(spread: Double) {
        guard spread != shownSpread else { return }
        shownSpread = spread
        let (columns, rows) = Self.maskGrid
        var pixels = [UInt8](repeating: 0, count: columns * rows * 2)
        for row in 0..<rows {
            for column in 0..<columns {
                let s = shade.strength(x: Double(column) / Double(columns - 1) * shade.width,
                                       y: Double(row) / Double(rows - 1) * shade.height, spread: spread)
                pixels[(row * columns + column) * 2] = UInt8((s.blur * 255).rounded())
                pixels[(row * columns + column) * 2 + 1] = UInt8((s.dim * 255).rounded())
            }
        }
        mask.replace(region: MTLRegionMake2D(0, 0, columns, rows), mipmapLevel: 0, withBytes: pixels, bytesPerRow: columns * 2)
    }

    private func updateWave(progress: Double, strength: Double) {
        guard progress != shownWave.progress || strength != shownWave.strength else { return }
        shownWave = (progress, strength)
        let (columns, rows) = waveGrid
        var shifts = [Float16](repeating: 0, count: columns * rows * 2)
        if progress > 0, progress < 1 {
            for row in 0..<rows {
                for column in 0..<columns {
                    let shift = field.displacement(x: Double(column) / Double(columns - 1) * field.width,
                                                   y: Double(row) / Double(rows - 1) * field.height, progress: progress)
                    shifts[(row * columns + column) * 2] = Float16(shift.x * strength)
                    shifts[(row * columns + column) * 2 + 1] = Float16(shift.y * strength)
                }
            }
        }
        wave.replace(region: MTLRegionMake2D(0, 0, columns, rows), mipmapLevel: 0, withBytes: shifts, bytesPerRow: columns * 4)
    }
}

enum ScreenShader {
    static let source = """
    struct Uniforms {
        float2 resolution; float pointScale; float windowOffset;
        float2 coverOrigin; float2 coverSize;
        float2 windowSize; float2 notchSize;
        float2 maskGrid; float2 waveGrid;
    };

    float2 onGrid(float2 p, float2 n) { return (p * (n - 1) + 0.5) / n; }

    fragment float4 screen(VOut in [[stage_in]], constant Uniforms& u [[buffer(0)]],
                           texture2d<float> l0 [[texture(0)]], texture2d<float> l1 [[texture(1)]],
                           texture2d<float> l2 [[texture(2)]], texture2d<float> l3 [[texture(3)]],
                           texture2d<float> l4 [[texture(4)]], texture2d<float> mask [[texture(5)]],
                           texture2d<float> wave [[texture(6)]]) {
        constexpr sampler s(filter::linear, address::clamp_to_edge);
        float2 shownPoints = u.resolution / u.pointScale;
        float2 point = in.uv * shownPoints;
        float2 w = point + float2(u.windowOffset, 0);
        bool inside = w.x >= 0 && w.x <= u.windowSize.x && w.y <= u.windowSize.y;
        float2 shift = inside ? wave.sample(s, onGrid(w / u.windowSize, u.waveGrid)).rg : float2(0);
        float2 strength = inside ? mask.sample(s, onGrid(w / u.windowSize, u.maskGrid)).rg : float2(0);
        float2 at = u.coverOrigin + (point + float2(shift.x, -shift.y)) / shownPoints * u.coverSize;
        float r = 26 * strength.x;
        float3 c;
        if (r < 3.25) c = mix(l0.sample(s, at).rgb, l1.sample(s, at).rgb, r / 3.25);
        else if (r < 6.5) c = mix(l1.sample(s, at).rgb, l2.sample(s, at).rgb, (r - 3.25) / 3.25);
        else if (r < 13) c = mix(l2.sample(s, at).rgb, l3.sample(s, at).rgb, (r - 6.5) / 6.5);
        else c = mix(l3.sample(s, at).rgb, l4.sample(s, at).rgb, (r - 13) / 13);
        c *= 1 - strength.y;
        float radius = 9;
        float2 q = float2(abs(w.x - u.windowSize.x / 2) - (u.notchSize.x / 2 - radius), w.y - (u.notchSize.y - radius));
        float edge = length(max(q, 0)) - radius;
        float notch = w.y < u.notchSize.y - radius ? step(abs(w.x - u.windowSize.x / 2), u.notchSize.x / 2)
                                                    : 1 - smoothstep(-0.6, 0.6, edge);
        return float4(c * (1 - notch), 1);
    }
    """
}
