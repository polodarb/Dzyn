import Metal
import MetalKit
import MetalPerformanceShaders
import SwiftUI

/// The device, the command queue and the drawing steps the two demo scenes share.
final class GPU {
    static let shared = GPU()

    let device: MTLDevice
    let queue: MTLCommandQueue

    private init?() {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { return nil }
        (self.device, self.queue) = (device, queue)
    }

    static let fullScreenVertex = """
    #include <metal_stdlib>
    using namespace metal;
    struct VOut { float4 position [[position]]; float2 uv; };
    vertex VOut fullScreen(uint id [[vertex_id]]) {
        float2 p = float2((id << 1) & 2, id & 2);
        VOut o;
        o.position = float4(p * 2 - 1, 0, 1);
        o.uv = float2(p.x, 1 - p.y);
        return o;
    }
    """

    func pipelines(source: String, fragments: [(name: String, format: MTLPixelFormat)]) throws -> [MTLRenderPipelineState] {
        let library = try device.makeLibrary(source: Self.fullScreenVertex + source, options: nil)
        return try fragments.map { fragment in
            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.vertexFunction = library.makeFunction(name: "fullScreen")
            descriptor.fragmentFunction = library.makeFunction(name: fragment.name)
            descriptor.colorAttachments[0].pixelFormat = fragment.format
            return try device.makeRenderPipelineState(descriptor: descriptor)
        }
    }

    func texture(width: Int, height: Int, format: MTLPixelFormat, writable: Bool = true) -> MTLTexture? {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: max(width, 1),
                                                                  height: max(height, 1), mipmapped: false)
        descriptor.usage = writable ? [.shaderRead, .shaderWrite, .renderTarget] : .shaderRead
        descriptor.storageMode = .private
        if !writable { descriptor.storageMode = .shared }
        return device.makeTexture(descriptor: descriptor)
    }

    /// Fills `levels[1...]` with ever blurrier copies of `levels[0]`, each blurred from the one before.
    func blur(_ levels: [MTLTexture], sigmas: [Float], on buffer: MTLCommandBuffer) {
        var previous: Float = 0
        for (index, sigma) in sigmas.enumerated() {
            let step = (sigma * sigma - previous * previous).squareRoot()
            MPSImageGaussianBlur(device: device, sigma: max(step, 0.01))
                .encode(commandBuffer: buffer, sourceTexture: levels[index], destinationTexture: levels[index + 1])
            previous = sigma
        }
    }

    func draw(_ pipeline: MTLRenderPipelineState, into target: MTLRenderPassDescriptor, on buffer: MTLCommandBuffer,
              uniforms: UnsafeRawBufferPointer, textures: [MTLTexture?]) {
        guard let encoder = buffer.makeRenderCommandEncoder(descriptor: target) else { return }
        encoder.setRenderPipelineState(pipeline)
        encoder.setFragmentBytes(uniforms.baseAddress!, length: uniforms.count, index: 0)
        for (index, texture) in textures.enumerated() { encoder.setFragmentTexture(texture, index: index) }
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
    }

    static func pass(into texture: MTLTexture) -> MTLRenderPassDescriptor {
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        return pass
    }
}

/// An `MTKView` driven by a scene that draws one frame for a moment of the demo.
struct MetalView: NSViewRepresentable {
    let scene: () -> (any MTKViewDelegate)?

    func makeNSView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: GPU.shared?.device)
        view.colorPixelFormat = .bgra8Unorm
        view.framebufferOnly = true
        view.preferredFramesPerSecond = 60
        view.layer?.isOpaque = true
        context.coordinator.scene = scene()
        view.delegate = context.coordinator.scene
        return view
    }

    func updateNSView(_ view: MTKView, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator {
        var scene: (any MTKViewDelegate)?
    }
}
