import DzynCore
import Metal
import MetalKit
import simd

/// A close-up of the dictation key on the keyboard, drawn by ray marching, with a shallow depth of field and the light
/// of the key bleeding out from under it.
final class KeyboardScene: NSObject, MTKViewDelegate {
    private struct SceneUniforms {
        var resolution: SIMD2<Float>, fieldOfView: Float, keyCount: Float
        var eye: SIMD3<Float>, forward: SIMD3<Float>, right: SIMD3<Float>, up: SIMD3<Float>
        var depth: Float, light: Float, dark: Float, target: Float
        var edge: Float, hasEdge: Float, padding: SIMD2<Float> = .zero
        var x: (Float, Float, Float, Float, Float, Float, Float, Float, Float, Float)
        var z: (Float, Float, Float, Float, Float, Float, Float, Float, Float, Float)
        var width: (Float, Float, Float, Float, Float, Float, Float, Float, Float, Float)
        var keyDepth: (Float, Float, Float, Float, Float, Float, Float, Float, Float, Float)
    }

    private struct FinishUniforms {
        var resolution: SIMD2<Float>, glow: SIMD2<Float>
        var focus: Float, aperture: Float, light: Float, glowSize: Float
    }

    private static let blurSigmas: [Float] = [2, 4, 8, 16]  // per 260 pixels of width

    private let gpu: GPU
    private let clock: DemoClock
    private let row: KeyRow
    private let dark: Bool
    private let scenePipeline, finishPipeline: MTLRenderPipelineState
    private let legends: MTLTexture
    private var levels: [MTLTexture] = []

    init?(clock: DemoClock, key: DictationKey, dark: Bool) {
        let row = KeyRow(for: key)
        guard let gpu = GPU.shared,
              let pipelines = try? gpu.pipelines(source: KeyboardShader.source,
                                                 fragments: [("scene", .rgba16Float), ("finish", .bgra8Unorm)]),
              let legends = try? MTKTextureLoader(device: gpu.device).newTexture(cgImage: KeyLegends.atlas(row), options: [
                  .origin: MTKTextureLoader.Origin.topLeft, .SRGB: false,
              ])
        else { return nil }
        (self.gpu, self.clock, self.row, self.dark, self.legends) = (gpu, clock, row, dark, legends)
        (scenePipeline, finishPipeline) = (pipelines[0], pipelines[1])
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        let size = view.drawableSize
        guard size.width > 0, let target = view.currentRenderPassDescriptor, let drawable = view.currentDrawable,
              let buffer = gpu.queue.makeCommandBuffer() else { return }
        if levels.first?.width != Int(size.width) || levels.first?.height != Int(size.height) {
            levels = (0...Self.blurSigmas.count).compactMap { _ in
                gpu.texture(width: Int(size.width), height: Int(size.height), format: .rgba16Float)
            }
        }
        guard levels.count == Self.blurSigmas.count + 1 else { return }
        let time = clock.time, frame = clock.script.frame(at: time)
        let resolution = SIMD2(Float(size.width), Float(size.height))
        let camera = Camera(time: time)
        var scene = sceneUniforms(resolution: resolution, camera: camera, frame: frame)
        withUnsafeBytes(of: &scene) {
            gpu.draw(scenePipeline, into: GPU.pass(into: levels[0]), on: buffer, uniforms: $0, textures: [legends])
        }
        gpu.blur(levels, sigmas: Self.blurSigmas.map { $0 * resolution.x / 260 }, on: buffer)
        let key = row.keys[row.target]
        let top = SIMD3(key.x, 0.07 - Float(frame.keyDepth) * 0.042, key.z + key.depth * 0.08)
        let legend = camera.project(top, aspect: resolution.x / resolution.y)
        var finish = FinishUniforms(resolution: resolution, glow: legend.position, focus: legend.distance, aperture: 1.6,
                                    light: Float(frame.keyLight), glowSize: 0.065)
        withUnsafeBytes(of: &finish) {
            gpu.draw(finishPipeline, into: target, on: buffer, uniforms: $0, textures: levels)
        }
        buffer.present(drawable)
        buffer.commit()
    }

    private func sceneUniforms(resolution: SIMD2<Float>, camera: Camera, frame: DemoScript.Frame) -> SceneUniforms {
        func ten(_ value: (KeyRow.Key) -> Float) -> (Float, Float, Float, Float, Float, Float, Float, Float, Float, Float) {
            let v = row.keys.map(value) + Array(repeating: 0, count: 10 - row.keys.count)
            return (v[0], v[1], v[2], v[3], v[4], v[5], v[6], v[7], v[8], v[9])
        }
        return SceneUniforms(
            resolution: resolution, fieldOfView: camera.fieldOfView, keyCount: Float(row.keys.count),
            eye: camera.eye, forward: camera.forward, right: camera.right, up: camera.up,
            depth: Float(frame.keyDepth), light: Float(frame.keyLight), dark: dark ? 1 : 0, target: Float(row.target),
            edge: row.edge ?? 0, hasEdge: row.edge == nil ? 0 : 1,
            x: ten(\.x), z: ten(\.z), width: ten(\.width), keyDepth: ten(\.depth))
    }
}

/// A low, long lens on the key, drifting a little.
private struct Camera {
    let eye, forward, right, up: SIMD3<Float>
    let fieldOfView: Float = 0.34

    init(time: Double) {
        let look = SIMD3<Float>(0.05, 0, 0.32)
        let angle = Float(-0.55 + sin(time * 2 * .pi / 8) * 0.06), distance: Float = 4.1
        eye = SIMD3(look.x + sin(angle) * distance, 1.25 + Float(sin(time * 0.9)) * 0.02, look.z - cos(angle) * distance)
        forward = simd_normalize(look - eye)
        right = simd_normalize(simd_cross(SIMD3(0, 1, 0), forward))
        up = simd_cross(forward, right)
    }

    /// Where a point lands on the picture, 0–1 from the top left, and how far it is from the eye.
    func project(_ point: SIMD3<Float>, aspect: Float) -> (position: SIMD2<Float>, distance: Float) {
        let d = point - eye, depth = simd_dot(d, forward), scale = tan(fieldOfView / 2)
        let x = simd_dot(d, right) / depth / scale, y = simd_dot(d, up) / depth / scale
        return (SIMD2((x / aspect + 1) / 2, (1 - y) / 2), simd_length(d))
    }
}

enum KeyboardShader {
    static let source = """
    struct Scene {
        float2 resolution; float fieldOfView; float keyCount;
        float3 eye; float3 forward; float3 right; float3 up;
        float depth; float light; float dark; float target;
        float edge; float hasEdge; float2 padding;
        float x[10]; float z[10]; float width[10]; float keyDepth[10];
    };

    float box(float3 p, float3 b, float r) {
        float3 q = abs(p) - b + r;
        return length(max(q, 0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r;
    }
    float hash(float2 p) { return fract(sin(dot(p, float2(127.1, 311.7))) * 43758.5453); }
    float capTop(constant Scene& s, int i) { return float(i) == s.target ? 0.026 - s.depth * 0.042 : 0.026; }

    float2 map(constant Scene& s, float3 p) {
        float wells = 1e5, caps = 1e5, id = -1;
        for (int i = 0; i < 10; i++) {
            if (float(i) >= s.keyCount) break;
            float3 c = float3(s.x[i], 0, s.z[i]);
            float2 h = float2(s.width[i], s.keyDepth[i]) * 0.5;
            wells = min(wells, box(p - c - float3(0, -0.12, 0), float3(h.x + 0.035, 0.13, h.y + 0.035), 0.07));
            float k = box(p - c - float3(0, capTop(s, i) - 0.04, 0), float3(h.x, 0.045, h.y), 0.03);
            if (k < caps) { caps = k; id = float(i); }
        }
        float deck = max(max(p.y, -wells), -p.y - 0.3);
        float screen = 1e5;
        if (s.hasEdge > 0.5) {
            deck = min(max(deck, p.z - s.edge), length(p.yz - float2(-0.1, s.edge + 0.02)) - 0.13);
            float lean = 0.3;
            float2 d = p.yz - float2(0.02, s.edge + 0.1);
            float up = d.x * cos(lean) + d.y * sin(lean), through = -d.x * sin(lean) + d.y * cos(lean);
            screen = box(float3(p.x, up - 2.2, through), float3(40, 2.2, 0.045), 0.03);
        }
        if (screen < min(caps, deck)) return float2(screen, 30);
        return caps < deck ? float2(caps, id + 1) : float2(deck, 0);
    }

    float3 normalAt(constant Scene& s, float3 p) {
        float2 e = float2(0.0006, -0.0006);
        return normalize(e.xyy * map(s, p + e.xyy).x + e.yyx * map(s, p + e.yyx).x
                       + e.yxy * map(s, p + e.yxy).x + e.xxx * map(s, p + e.xxx).x);
    }

    float softShadow(constant Scene& s, float3 p, float3 l) {
        float result = 1, t = 0.015;
        for (int i = 0; i < 40; i++) {
            float h = map(s, p + l * t).x;
            result = min(result, 10 * h / t);
            t += clamp(h, 0.01, 0.12);
            if (result < 0.002 || t > 3) break;
        }
        return clamp(result, 0.0, 1.0);
    }

    float occlusion(constant Scene& s, float3 p, float3 n) {
        float o = 0, w = 1;
        for (int i = 1; i <= 5; i++) { float h = 0.025 * float(i); o += w * (h - map(s, p + n * h).x); w *= 0.7; }
        return clamp(1 - 4 * o, 0.0, 1.0);
    }

    float3 sky(float3 d) {
        float top = smoothstep(-0.1, 0.9, d.y);
        float softbox = smoothstep(0.55, 0.95, d.y) * smoothstep(-0.9, 0.2, d.z);
        return mix(float3(0.05, 0.055, 0.06), float3(0.85, 0.88, 0.92), top) + softbox * 2.2;
    }

    float ggx(float3 n, float3 v, float3 l, float r) {
        float3 h = normalize(v + l);
        float a = r * r, nh = max(dot(n, h), 0.0);
        float d = a * a / (3.14159 * pow(nh * nh * (a * a - 1) + 1, 2.0));
        return d * 0.25 / max(dot(n, l), 0.05) / max(dot(n, v), 0.05) * max(dot(n, l), 0.0);
    }

    fragment float4 scene(VOut in [[stage_in]], constant Scene& s [[buffer(0)]], texture2d<float> legends [[texture(0)]]) {
        constexpr sampler linear(filter::linear, address::clamp_to_edge);
        float2 q = (in.uv * 2 - 1) * float2(s.resolution.x / s.resolution.y, -1);
        float3 rd = normalize(s.forward + (q.x * s.right + q.y * s.up) * tan(s.fieldOfView * 0.5));
        float t = 0; float2 hit = float2(-1);
        for (int i = 0; i < 140; i++) {
            float2 h = map(s, s.eye + rd * t);
            if (h.x < 0.0004) { hit = float2(t, h.y); break; }
            t += h.x * 0.9;
            if (t > 40) break;
        }
        if (hit.x < 0) return float4(0, 0, 0, 1);
        float3 p = s.eye + rd * hit.x, n = normalAt(s, p), v = -rd;
        float3 l = normalize(float3(-0.25, 1, 0.55));
        float shade = softShadow(s, p + n * 0.002, l), ao = occlusion(s, p, n);
        float fresnel = pow(1 - max(dot(n, v), 0.0), 5.0);
        float3 reflection = sky(reflect(rd, n));
        float3 glow = float3(0.62, 0.8, 1);
        float3 c;
        int target = int(s.target);
        if (hit.y > 25) {
            float lean = 0.3;
            float up = (p.y - 0.02) * cos(lean) + (p.z - s.edge - 0.1) * sin(lean);
            float lit = smoothstep(0.32, 0.36, up);
            float3 glass = reflection * mix(0.03, 0.4, fresnel) + float3(0.002);
            float3 picture = float3(0.03, 0.07, 0.12) * lit * (0.6 + 0.4 * smoothstep(0.4, 2.5, up));
            c = glass + picture + ggx(n, v, l, 0.12) * shade * 0.25;
            return float4(c, hit.x / 40);
        }
        if (hit.y < 0.5) {
            float grain = hash(floor(p.xz * 900)) - 0.5;
            float3 metal = mix(float3(0.80, 0.81, 0.83), float3(0.03, 0.032, 0.036), s.dark) * (1 + grain * 0.06);
            float3 diffuse = metal * (float3(0.2, 0.21, 0.23) * ao + float3(0.62) * max(dot(n, l), 0.0) * shade);
            float3 specular = ggx(n, v, l, 0.42 + grain * 0.08) * shade * 0.3 + reflection * mix(0.03, 0.12, fresnel) * ao;
            c = diffuse * 0.85 + specular * mix(1.0, 0.28, s.dark);
            float2 centre = float2(s.x[target], s.z[target]);
            float near = exp(-length((p.xz - centre) / float2(0.75, 0.5)) * 3.2);
            c += glow * s.light * near * (smoothstep(-0.005, -0.06, p.y) * 2.6 + 0.08);
        } else {
            int k = int(hit.y - 0.5);
            float lit = k == target ? 1 : 0;
            float3 centre = float3(s.x[k], capTop(s, k), s.z[k]);
            float w = s.width[k], d = s.keyDepth[k];
            float top = smoothstep(0.75, 0.95, n.y);
            float satin = 1 + (hash(floor(p.xz * 1400)) - 0.5) * 0.08 * top;
            float3 cap = float3(0.011, 0.011, 0.012) * satin;
            float3 diffuse = cap * (float3(0.5) * ao + 0.9 * max(dot(n, l), 0.0) * shade);
            float3 ambient = mix(reflection, sky(n), 0.75);
            float3 specular = ggx(n, v, l, 0.62) * shade * 0.07 + ambient * mix(0.002, 0.02, fresnel) * ao;
            c = diffuse + specular;
            if (top > 0) {
                float2 local = float2((p.x - centre.x) / w + 0.5, 0.5 - (p.z - centre.z) / d);
                float2 cell = float2((float(k) + local.x) / 10, 0.5 + (local.y - 0.5) * d / w);
                float ink = legends.sample(linear, cell).a * top * step(0.0, local.x) * step(local.x, 1.0);
                float3 printed = float3(0.55) * (0.35 + 0.65 * max(dot(n, l), 0.0) * shade) * 0.55 + 0.04;
                float3 backlit = float3(1.3 + 1.6 * s.light) + glow * 0.4;
                c = mix(c, lit > 0.5 ? backlit : printed, ink);
            }
            c += glow * s.light * lit * smoothstep(0.0, -0.03, p.y - centre.y + 0.07) * 1.4;
        }
        return float4(c, hit.x / 40);
    }

    struct Finish { float2 resolution; float2 glow; float focus; float aperture; float light; float glowSize; };

    fragment float4 finish(VOut in [[stage_in]], constant Finish& f [[buffer(0)]],
                           texture2d<float> l0 [[texture(0)]], texture2d<float> l1 [[texture(1)]],
                           texture2d<float> l2 [[texture(2)]], texture2d<float> l3 [[texture(3)]],
                           texture2d<float> l4 [[texture(4)]]) {
        constexpr sampler s(filter::linear, address::clamp_to_edge);
        float2 uv = in.uv;
        float depth = l0.sample(s, uv).a * 40;
        float r = clamp(abs(depth - f.focus) / depth * f.aperture, 0.0, 1.0) * 4;
        float3 c;
        if (r < 1) c = mix(l0.sample(s, uv).rgb, l1.sample(s, uv).rgb, r);
        else if (r < 2) c = mix(l1.sample(s, uv).rgb, l2.sample(s, uv).rgb, r - 1);
        else if (r < 3) c = mix(l2.sample(s, uv).rgb, l3.sample(s, uv).rgb, r - 2);
        else c = mix(l3.sample(s, uv).rgb, l4.sample(s, uv).rgb, r - 3);
        float2 d = (uv - f.glow) * float2(f.resolution.x / f.resolution.y, 1);
        float g = f.glowSize * f.glowSize;
        c += float3(0.55, 0.75, 1) * f.light * (exp(-dot(d, d) / g) * 0.2 + exp(-dot(d, d) / (g * 6)) * 0.04);
        c = c * (2.51 * c + 0.03) / (c * (2.43 * c + 0.59) + 0.14);
        return float4(pow(clamp(c, 0.0, 1.0), float3(1 / 2.2)), 1);
    }
    """
}
