import simd

/// 混色方式，名稱與意義都對應 Canvas 2D。
nonisolated enum Blend: CaseIterable { case sourceOver, multiply, screen, lighter, sourceIn, destinationOut, colorDodge }

nonisolated struct Vertex {
    var position, uv: SIMD2<Float>
    var color: SIMD4<Float>
}

/// 立即模式的 2D 繪圖介面：把方塊收集成批次，最後一次交給 Metal。
final class Canvas {
    struct Batch {
        let source: TextureSource?
        let blend: Blend
        let linear: Bool
        var range: Range<Int>
    }
    private(set) var vertices: [Vertex] = []
    private(set) var batches: [Batch] = []

    var alpha = 1.0
    var blend = Blend.sourceOver
    /// 裁切區：互不重疊的矩形集合（目前座標系），nil 表示不裁切。
    private var clipRects: [Rect]?
    private var scale = 1.0, tx = 0.0, ty = 0.0
    /// 以 90 度為單位的旋轉（只有指路箭頭會用到）
    private var turns = 0

    func reset() {
        vertices.removeAll(keepingCapacity: true)
        batches.removeAll(keepingCapacity: true)
        alpha = 1; blend = .sourceOver; clipRects = nil
        setTransform()
    }

    func setTransform(scale: Double = 1, x: Double = 0, y: Double = 0) { self.scale = scale; tx = x; ty = y; turns = 0 }

    /// 在裁切範圍內繪圖。
    func clipped(to rects: [Rect], _ body: () -> Void) {
        let old = clipRects
        clipRects = rects.map { Rect($0.x * scale + tx, $0.y * scale + ty, $0.w * scale, $0.h * scale) }
        body()
        clipRects = old
    }

    /// 以某一點為原點、旋轉 90 度的倍數後繪圖。
    func rotated(at x: Double, _ y: Double, quarterTurns: Int, _ body: () -> Void) {
        let old = (tx, ty, turns)
        tx += x * scale; ty += y * scale; turns = ((quarterTurns % 4) + 4) % 4
        body()
        (tx, ty, turns) = old
    }

    func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ c: RGB, _ a: Double = 1) {
        quad(nil, Rect(0, 0, 0, 0), Rect(x, y, w, h), color: c, a: a, linear: false)
    }
    func draw(_ s: Sprite, _ x: Double, _ y: Double) { draw(s, x, y, s.w, s.h) }
    func draw(_ s: Sprite, _ x: Double, _ y: Double, _ w: Double, _ h: Double, linear: Bool = false) {
        quad(s.source, Rect(Double(s.x), Double(s.y), s.w, s.h), Rect(x, y, w, h), color: 0xffffff, a: 1, linear: linear)
    }
    /// 只畫素材的一部分
    func draw(_ s: Sprite, from r: Rect, _ x: Double, _ y: Double, _ w: Double, _ h: Double) {
        quad(s.source, Rect(Double(s.x) + r.x, Double(s.y) + r.y, r.w, r.h), Rect(x, y, w, h), color: 0xffffff, a: 1, linear: false)
    }
    func draw(_ t: RenderTarget, _ x: Double, _ y: Double) {
        quad(t, Rect(0, 0, Double(t.width), Double(t.height)), Rect(x, y, Double(t.width), Double(t.height)), color: 0xffffff, a: 1, linear: false)
    }

    private func quad(_ src: TextureSource?, _ uv: Rect, _ r: Rect, color c: RGB, a: Double, linear: Bool) {
        let a = Float(clamp(alpha * a, 0, 1))
        guard a > 0, r.w > 0, r.h > 0 else { return }
        let color = SIMD4(Float(c.r) / 255 * a, Float(c.g) / 255 * a, Float(c.b) / 255 * a, a)
        let start = vertices.count
        if turns != 0 {
            emitRotated(uv, r, color)
        } else {
            let d = Rect(r.x * scale + tx, r.y * scale + ty, r.w * scale, r.h * scale)
            if let clipRects { for k in clipRects { emit(uv, d, color, clip: k) } } else { emit(uv, d, color) }
        }
        guard vertices.count > start else { return }
        if let l = batches.last, l.source === src, l.blend == blend, l.linear == linear { batches[batches.count - 1].range = l.range.lowerBound..<vertices.count }
        else { batches.append(Batch(source: src, blend: blend, linear: linear, range: start..<vertices.count)) }
    }

    private func emit(_ uv: Rect, _ d: Rect, _ color: SIMD4<Float>, clip: Rect? = nil) {
        var (x0, y0, x1, y1) = (d.x, d.y, d.maxX, d.maxY)
        if let k = clip { x0 = max(x0, k.x); y0 = max(y0, k.y); x1 = min(x1, k.maxX); y1 = min(y1, k.maxY) }
        guard x1 > x0, y1 > y0 else { return }
        let u = { (x: Double) in uv.x + (x - d.x) / d.w * uv.w }, v = { (y: Double) in uv.y + (y - d.y) / d.h * uv.h }
        push((x0, y0), (x1, y0), (x0, y1), (x1, y1), u(x0), v(y0), u(x1), v(y1), color)
    }

    private func emitRotated(_ uv: Rect, _ r: Rect, _ color: SIMD4<Float>) {
        let (c, s) = [(1.0, 0.0), (0.0, 1.0), (-1.0, 0.0), (0.0, -1.0)][turns]
        let p = { [scale, tx, ty] (x: Double, y: Double) in ((x * c - y * s) * scale + tx, (x * s + y * c) * scale + ty) }
        push(p(r.x, r.y), p(r.maxX, r.y), p(r.x, r.maxY), p(r.maxX, r.maxY), uv.x, uv.y, uv.maxX, uv.maxY, color)
    }

    private func push(_ a: (Double, Double), _ b: (Double, Double), _ c: (Double, Double), _ d: (Double, Double),
                      _ u0: Double, _ v0: Double, _ u1: Double, _ v1: Double, _ color: SIMD4<Float>) {
        func vertex(_ p: (Double, Double), _ u: Double, _ v: Double) -> Vertex {
            Vertex(position: SIMD2(Float(p.0), Float(p.1)), uv: SIMD2(Float(u), Float(v)), color: color)
        }
        let (va, vb, vc, vd) = (vertex(a, u0, v0), vertex(b, u1, v0), vertex(c, u0, v1), vertex(d, u1, v1))
        vertices.append(contentsOf: [va, vb, vc, vc, vb, vd])
    }
}
