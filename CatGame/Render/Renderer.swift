import Metal

/// 把 Canvas 收集的批次畫到貼圖上。
final class Renderer {
    let device: MTLDevice
    private let queue: MTLCommandQueue
    private var pipelines: [Blend: MTLRenderPipelineState] = [:]
    private var buffers: [MTLBuffer?] = [nil, nil, nil]
    private var frame = 0
    private let inFlight = DispatchSemaphore(value: 3)

    init() throws {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { throw RendererError.noDevice }
        self.device = device
        self.queue = queue
        // 著色器很短，直接在啟動時編譯，建置時就不需要另外安裝 Metal Toolchain。
        let library = try device.makeLibrary(source: Self.shader, options: nil)
        for blend in Blend.allCases { pipelines[blend] = try makePipeline(library, blend) }
    }

    enum RendererError: Error { case noDevice }

    /// 依序繪製多個畫布，前面的結果可以當成後面的貼圖。
    func render(_ passes: [(canvas: Canvas, target: MTLTexture)], present drawable: MTLDrawable? = nil, wait: Bool = false) {
        inFlight.wait()
        guard let commands = queue.makeCommandBuffer() else { inFlight.signal(); return }
        frame = (frame + 1) % buffers.count
        let stride = MemoryLayout<Vertex>.stride, total = passes.reduce(0) { $0 + $1.canvas.vertices.count }
        if total * stride > buffers[frame]?.length ?? 0 { buffers[frame] = device.makeBuffer(length: max(1 << 20, total * stride * 3 / 2), options: .storageModeShared) }
        guard let buffer = buffers[frame] else { inFlight.signal(); return }

        var offset = 0
        for (canvas, target) in passes {
            let count = canvas.vertices.count
            canvas.vertices.withUnsafeBytes { if let p = $0.baseAddress { buffer.contents().advanced(by: offset).copyMemory(from: p, byteCount: $0.count) } }
            let pass = MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture = target
            pass.colorAttachments[0].loadAction = .clear
            pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
            pass.colorAttachments[0].storeAction = .store
            if let encoder = commands.makeRenderCommandEncoder(descriptor: pass) {
                encode(canvas, encoder, buffer, offset, target)
                encoder.endEncoding()
            }
            offset += count * stride
        }
        commands.addCompletedHandler { @Sendable [inFlight] _ in inFlight.signal() }
        if let drawable { commands.present(drawable) }
        commands.commit()
        if wait { commands.waitUntilCompleted() }
    }

    private func encode(_ canvas: Canvas, _ encoder: MTLRenderCommandEncoder, _ buffer: MTLBuffer, _ offset: Int, _ target: MTLTexture) {
        var size = SIMD2<Float>(Float(target.width), Float(target.height))
        encoder.setVertexBuffer(buffer, offset: offset, index: 0)
        encoder.setVertexBytes(&size, length: MemoryLayout<SIMD2<Float>>.size, index: 1)
        for b in canvas.batches {
            guard let pipeline = pipelines[b.blend] else { continue }
            let texture = b.source?.resolve(device)
            var mode: Int32 = texture == nil ? 0 : b.linear ? 2 : 1
            encoder.setRenderPipelineState(pipeline)
            encoder.setFragmentBytes(&mode, length: 4, index: 0)
            encoder.setFragmentTexture(texture ?? target, index: 0)
            if texture == nil { encoder.setFragmentTexture(blank, index: 0) }
            encoder.drawPrimitives(type: .triangle, vertexStart: b.range.lowerBound, vertexCount: b.range.count)
        }
    }

    private lazy var blank: MTLTexture? = PixelTexture(PixelBuffer(width: 1, height: 1)).resolve(device)

    private func makePipeline(_ library: MTLLibrary, _ blend: Blend) throws -> MTLRenderPipelineState {
        let d = MTLRenderPipelineDescriptor()
        d.vertexFunction = library.makeFunction(name: "quadVertex")
        d.fragmentFunction = library.makeFunction(name: blend == .colorDodge ? "dodgeFragment" : "quadFragment")
        guard let a = d.colorAttachments[0] else { throw RendererError.noDevice }
        a.pixelFormat = .bgra8Unorm
        // 所有顏色都已預乘 Alpha
        let factors: (MTLBlendFactor, MTLBlendFactor)? = switch blend {
        case .sourceOver: (.one, .oneMinusSourceAlpha)
        case .multiply: (.destinationColor, .oneMinusSourceAlpha)
        case .screen: (.one, .oneMinusSourceColor)
        case .lighter: (.one, .one)
        case .sourceIn: (.destinationAlpha, .zero)
        case .destinationOut: (.zero, .oneMinusSourceAlpha)
        case .colorDodge: nil // 由著色器讀取底色自行計算
        }
        if let (s, t) = factors {
            a.isBlendingEnabled = true
            (a.sourceRGBBlendFactor, a.destinationRGBBlendFactor) = (s, t)
            (a.sourceAlphaBlendFactor, a.destinationAlphaBlendFactor) = blend == .sourceIn || blend == .destinationOut ? (s, t) : (.one, .oneMinusSourceAlpha)
        }
        return try device.makeRenderPipelineState(descriptor: d)
    }

    private static let shader = """
    #include <metal_stdlib>
    using namespace metal;
    struct Vertex { float2 position; float2 uv; float4 color; };
    struct Varying { float4 position [[position]]; float2 uv; float4 color; };

    vertex Varying quadVertex(uint i [[vertex_id]], const device Vertex *v [[buffer(0)]], constant float2 &size [[buffer(1)]]) {
        float2 p = v[i].position / size * 2 - 1;
        return { float4(p.x, -p.y, 0, 1), v[i].uv, v[i].color };
    }

    // mode：0 純色、1 最近點取樣、2 線性取樣
    static float4 shade(Varying in, texture2d<float> t, int mode) {
        constexpr sampler nearestPixel(coord::pixel, filter::nearest), linearPixel(coord::pixel, filter::linear);
        if (mode == 0) return in.color;
        // 取樣點剛好落在兩個像素交界時取左上那一個，與瀏覽器相同
        return (mode == 1 ? t.sample(nearestPixel, in.uv - 0.001) : t.sample(linearPixel, in.uv)) * in.color;
    }

    fragment float4 quadFragment(Varying in [[stage_in]], texture2d<float> t [[texture(0)]], constant int &mode [[buffer(0)]]) {
        return shade(in, t, mode);
    }

    // 直接讀取畫面底色（Apple 晶片支援），算出 Canvas 2D 的 color-dodge
    fragment float4 dodgeFragment(Varying in [[stage_in]], float4 base [[color(0)]], texture2d<float> t [[texture(0)]], constant int &mode [[buffer(0)]]) {
        float4 s = shade(in, t, mode);
        if (s.a <= 0) return base;
        float3 c = s.rgb / s.a;
        float3 d = select(min(float3(1), base.rgb / max(1 - c, 1e-5)), float3(0), base.rgb <= 0);
        return float4(mix(base.rgb, d, s.a), base.a);
    }
    """
}
