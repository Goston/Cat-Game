import Metal

/// 串起場景與 Metal：把遊戲目前的狀態畫到指定的貼圖。
final class FrameRenderer {
    let renderer: Renderer
    let scene: SceneRenderer

    init(game: Game) throws {
        renderer = try Renderer()
        scene = SceneRenderer(game: game)
    }

    func draw(to target: MTLTexture, present drawable: MTLDrawable? = nil, wait: Bool = false) {
        scene.resize(renderer, scene.game.viewport)
        scene.record()
        // 光照圖與窗光先畫好，主畫面才能當成貼圖使用
        var passes: [(canvas: Canvas, target: MTLTexture)] = []
        if scene.game.ending == nil {
            for (c, t) in [(scene.light, scene.lightTarget), (scene.beams[0], scene.beamTargets[0]), (scene.beams[1], scene.beamTargets[1])] {
                if let texture = t.texture { passes.append((c, texture)) }
            }
            // 看不到陽台或白天時不用畫
            if !scene.skyline.vertices.isEmpty, let texture = scene.skylineTarget.texture { passes.append((scene.skyline, texture)) }
        }
        passes.append((scene.main, target))
        renderer.render(passes, present: drawable, wait: wait)
    }

    /// 畫到記憶體，供截圖與測試使用。
    func snapshot() -> PixelBuffer? {
        let v = scene.game.viewport, w = Int(v.pixelWidth), h = Int(v.pixelHeight), target = RenderTarget()
        target.resize(renderer.device, w, h)
        guard let texture = target.texture else { return nil }
        draw(to: texture, wait: true)
        var p = PixelBuffer(width: w, height: h)
        p.data.withUnsafeMutableBytes { texture.getBytes($0.baseAddress!, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0) }
        for i in stride(from: 0, to: p.data.count, by: 4) { p.data.swapAt(i, i + 2) }
        return p
    }
}
