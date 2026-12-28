import Foundation

/// 結局動畫：一起散步，走到山坡上看星星。
final class EndingRenderer {
    /// 依視窗大小產生的背景
    private struct Scenery {
        let w, h, groundY, centerX, hillY: Double
        let sky, city: [Sprite]
        let hills, ground, grass, night, slope: Sprite
        /// 路邊的東西（名稱、x、上緣 y）
        let props: [(name: String, x: Double, y: Double)]
    }
    private var scenery: Scenery?
    private var store: SpriteStore { .shared }

    func draw(_ x: Canvas, _ g: Game, _ e: Ending) {
        let v = g.viewport, w = Int(v.worldWidth.rounded(.up)), h = Int(v.worldHeight.rounded(.up))
        if scenery.map({ Int($0.w) != w || Int($0.h) != h }) ?? true { scenery = Self.build(w, h) }
        guard let s = scenery else { return }
        x.rect(0, 0, v.pixelWidth, v.pixelHeight, 0x0b0710)
        x.setTransform(scale: v.zoom)
        if e.t < Ending.nightStart { drawWalk(x, g, e, s) } else { drawHill(x, g, e.t, s) }
        x.setTransform()
        x.alpha = 0.45
        x.draw(Glow.vignette, 0, 0, v.pixelWidth, v.pixelHeight, linear: true)
        x.alpha = 1
    }

    // MARK: 背景

    private static func build(_ width: Int, _ height: Int) -> Scenery {
        let w = Double(width), h = Double(height), gy = jsRound(h * 0.68), cx = jsRound(w * 0.42), hy = jsRound(h * 0.76)
        var random = SeededRandom(seed: 606)
        /// 接續同一串亂數作畫
        func paint(_ pw: Double, _ ph: Double, _ body: (inout Painter) -> Void) -> Sprite {
            var p = Painter(Int(pw), Int(ph), random: random)
            body(&p)
            random = p.random
            return Sprite(p.buffer)
        }
        let (green, red, teal, plum, honey, walnut, cream) = (Ramp.green, Ramp.red, Ramp.teal, Ramp.plum, Ramp.honey, Ramp.walnut, Ramp.cream)

        let hills = paint(w + 600, 74) { p in
            func ridge(_ x: Double) -> Double { jsRound(24 + sin(x * 0.017) * 9 + sin(x * 0.041 + 1) * 4) }
            for i in 0..<width + 600 {
                let x = Double(i), y = ridge(x)
                p.rect(x, y, 1, 74 - y, green[2]); p.rect(x, y, 1, 2, green[4]); p.rect(x, y + 2, 1, 3, green[3])
                if i * 7 % 5 == 0 { p.dot(x, y + 9 + Double(i * 13 % 28), green[3]) }
            }
            var x = 12.0
            while x < w + 580 {
                let y = ridge(x)
                if p.random.unit() < 0.45 {
                    let c = p.random.pick([red, teal, plum, honey])
                    p.rect(x, y - 12, 20, 16, cream[4]); p.rect(x, y - 12, 2, 16, cream[5])
                    for j in 0..<8 { let n = Double(j); p.rect((x + 10 - 3 - n * 1.3).rounded(.towardZero), y - 20 + n, (6 + n * 2.6).rounded(.towardZero), 1, j == 7 ? c[1] : c[3]) }
                    p.rect(x + 4, y - 7, 4, 5, 0x7fb6d8); p.rect(x + 12, y - 7, 4, 5, 0x7fb6d8)
                } else {
                    var q = 0
                    while q < p.random.int(1, 3) {
                        let u = x + Double(q) * 11
                        p.rect(u + 4, y - 4, 2, 7, walnut[2])
                        p.ellipse(u + 5, y - 10, 6, 7, green[1]); p.ellipse(u + 4, y - 11, 4, 5, green[3])
                        p.dot(u + 2, y - 13, green[5])
                        q += 1
                    }
                }
                x += Double(p.random.int(34, 70))
            }
        }
        let depth = h - gy + 2
        let ground = paint(64, depth) { p in
            p.rect(0, 0, 64, depth, green[2]); p.rect(0, 0, 64, 2, green[4])
            for _ in 0..<34 { let x = Double(p.random.int(0, 62)), y = Double(p.random.int(2, 8)); p.rect(x, y, 1, 2, p.random.pick([green[3], green[4], green[1]])) }
            // 磚道
            for j in 0..<4 { for i in -1..<5 {
                let x = Double(i * 16 + j % 2 * 8), b: RGB = p.random.pick([0xc9b9a6, 0xbfae9b, 0xd2c3b0]), y = Double(10 + j * 7), a = max(0, x), z = min(64, x + 16)
                if z <= a { continue }
                let gap = x + 16 <= 64 ? 1.0 : 0
                p.rect(a, y, z - a, 7, 0x8d7b72); p.rect(a, y, z - a - gap, 6, b); p.rect(a, y, z - a - gap, 1, 0xe6d9c8)
            } }
            p.rect(0, 38, 64, 4, 0xa9a4a8); p.rect(0, 38, 64, 1, 0xd6d2d4); p.rect(0, 41, 64, 1, 0x5d5866)
            p.rect(0, 42, 64, depth - 42, 0x5a5768)
            for _ in 0..<40 { let x = Double(p.random.int(0, 63)), y = Double(p.random.int(43, max(44, depth - 1))); p.dot(x, y, p.random.pick([0x4e4b5c, 0x67647a])) }
            if depth > 62 { p.rect(8, 58, 28, 3, 0xe8dfc8) }
        }
        let grass = paint(w + 700, 16) { p in
            var x = 0
            while x < width + 700 {
                let tall = x % 160 < 70 ? p.random.int(6, 15) : 0
                if tall > 0 { let to = x + p.random.int(-3, 3); p.line(Double(x), 16, Double(to), Double(16 - tall), p.random.pick([0x122a20, 0x17352a, 0x0f231c])) }
                x += p.random.int(2, 4)
            }
        }
        let night = paint(w, h) { p in
            p.paste(SkyPalette.sky(width, Int(jsRound(hy * 1.12)), 2, seed: 707), 0, 0)
            // 銀河，避開小紫座的位置
            for _ in 0..<Int((w * hy / 34).rounded(.up)) {
                let x = Double(p.random.int(0, w - 1)), m = hy * 0.62 - x * 0.34 * hy / w + sin(x * 0.05) * 5
                let y = jsRound(m + (p.random.unit() + p.random.unit() + p.random.unit() - 1.5) * hy * 0.17)
                if y > 0, y < hy * 0.8, hypot((x - w * 0.36) / 62, (y - hy * 0.57) / 44) > 1 { p.dot(x, y, p.random.pick([0x5a4f9c, 0x6a5cab, 0x7a6ab8, 0x4a4590, 0x4a4590])) }
            }
            let mx = jsRound(w * 0.82), my = jsRound(hy * 0.16)
            for (r, c) in [(19.0, 0x1c2159), (16, 0x2a2f72), (12, 0xfdf0b8)] as [(Double, RGB)] { p.ellipse(mx, my, r, r, c) }
            p.ellipse(mx - 2, my - 2, 9, 9, 0xfff9dc)
            for (a, b, r) in [(-4.0, -3.0, 2.0), (4, 3, 3), (3, -5, 1), (-3, 5, 1.5)] { p.ellipse(mx + a, my + b, r, r, 0xdcc685) }
            p.paste(SkyPalette.city(Int((w * 1.4).rounded(.up)), 84, 2, seed: 708), 0, Int(hy) - 70)
        }
        let slope = paint(w, h - hy + 26) { p in
            for i in 0..<width {
                let x = Double(i), k = (x - w * 0.44) / (w * 0.62), y = jsRound(4 + 18 * k * k)
                if y >= h - hy + 26 { continue }
                p.rect(x, y, 1, h - hy + 26 - y, 0x15352f); p.dot(x, y, 0x4f8f6a); p.rect(x, y + 1, 1, 3, 0x24553f)
                if i * 11 % 7 < 2 { p.rect(x, y + 6 + Double(i * 17 % 30), 1, 2, 0x1d463a) }
            }
        }
        let roadside: [(String, Double, Double)] = [
            ("bush", -118, 12), ("lamp", 112, 13), ("bush", 140, 12), ("tree", 190, 12), ("post", 262, 13), ("vend", 310, 13), ("scoot", 348, 15), ("lamp", 404, 13), ("pine", 436, 12), ("pine", 462, 10),
            ("bush", 500, 12), ("tree", 556, 12), ("lamp", 630, 13), ("bush", 662, 12), ("pine", 712, 12), ("tree", 762, 12), ("lamp", 846, 13), ("bush", 880, 12), ("pine", 930, 12), ("tree", 968, 12),
            ("lamp", 1052, 13), ("bush", 1090, 12),
        ]
        let props = [(name: "e.house", x: cx - 76, y: gy + 14 - 134)] + roadside.map { (name: "e." + $0.0, x: cx + $0.1, y: gy + $0.2 - SpriteStore.shared["e." + $0.0].h + 1) }
        return Scenery(w: w, h: h, groundY: gy, centerX: cx, hillY: hy, sky: (0..<3).map { Sprite(SkyPalette.sky(width, Int(gy) + 10, $0, seed: 501)) },
                       city: (0..<3).map { Sprite(SkyPalette.city(width + 240, 112, $0, seed: 502)) }, hills: hills, ground: ground, grass: grass, night: night, slope: slope, props: props)
    }

    // MARK: 散步

    /// 依時段染色後畫出；isLead 讓主角在夜晚亮一點
    private func tinted(_ x: Canvas, _ g: Game, _ s: Sprite, _ px: Double, _ py: Double, _ w: Double, isLead: Bool = false) {
        if px > w + 4 || px + s.w < -4 { return }
        g.blendSky(x) { x.draw(s.tinted(isLead && $0 == 2 ? 3 : $0), px, py) }
    }
    private func disc(_ x: Canvas, _ cx: Double, _ cy: Double, _ r: Double, _ c: RGB) {
        for j in stride(from: -r, through: r, by: 1) { let q = jsRound((r * r - j * j).squareRoot()); x.rect(jsRound(cx) - q, jsRound(cy) + j, q * 2, 1, c) }
    }

    private func drawWalk(_ x: Canvas, _ g: Game, _ e: Ending, _ s: Scenery) {
        let t = e.t, w = s.w, gy = s.groundY, sky = g.skyWeights, scroll = e.scroll
        g.blendSky(x) { x.draw(s.sky[$0], 0, 0) }
        drawSunAndMoon(x, t, s, sky)
        for i in 0..<7 {
            let k = Double(i), span = w + 120, raw = (hash01(k, 41) * span + t * (2 + k * 0.7) - scroll * 0.04).truncatingRemainder(dividingBy: span)
            let cx = (raw + span).truncatingRemainder(dividingBy: span) - 60, cy = 8 + hash01(k, 42) * gy * 0.34
            g.blendSky(x) { q in x.alpha *= q == 2 ? 0.6 : 0.95; x.draw(store["cld\(q)\(i % 2)"], jsRound(cx), jsRound(cy), i % 3 != 0 ? 40 : 60, i % 3 != 0 ? 14 : 21) }
        }
        if sky[1] > 0.3 {
            x.alpha = sky[1]
            for i in 0..<9 {
                let k = Double(i), bx = jsRound(w * 1.1 - (t - 12) * 20 + (k - 4) * 9), by = jsRound(gy * 0.3 + abs(k - 4) * 4 + sin(t + k)), f = (t * 5 + k).rounded(.down).truncatingRemainder(dividingBy: 2)
                x.rect(bx - 3, by - f, 2, 1, 0x4a2748); x.rect(bx - 1, by, 2, 1, 0x4a2748); x.rect(bx + 1, by - f, 2, 1, 0x4a2748)
            }
            x.alpha = 1
        }
        g.blendSky(x) { x.draw(s.city[$0], jsRound(-scroll * 0.09 - 6), gy - 98) }
        tinted(x, g, s.hills, jsRound(-scroll * 0.34 - 20), gy - 56, w)
        for u in stride(from: -scroll.rounded(.down).truncatingRemainder(dividingBy: 64), to: w, by: 64) { tinted(x, g, s.ground, u, gy, w) }
        drawProps(x, g, t, s, scroll, sky)
        drawWalkers(x, g, e, s)
        if t > 6, t < 13.5 {
            let u = t - 6, away = max(0, u - 5)
            tinted(x, g, store["e.fly\(Int(t * 9) % 2)"], jsRound(s.centerX + 50 + sin(u * 1.7) * 16 + away * 34), jsRound(gy - 6 + sin(u * 3.1) * 8 - away * 16), w)
        }
        if sky[2] > 0.3 {
            drawFireflies(x, 14) { i in
                let span = w + 80, raw = (hash01(i, 61) * span - scroll * 1.05 + sin(t * 0.8 + i) * 9).truncatingRemainder(dividingBy: span)
                return ((raw + span).truncatingRemainder(dividingBy: span) - 40, gy - 12 + hash01(i, 62) * 50 + sin(t * 1.1 + i * 2) * 6, max(0, sin(t * 1.7 + i * 1.3)) * sky[2])
            }
        }
        x.draw(s.grass, jsRound(-scroll * 1.45).truncatingRemainder(dividingBy: 600), s.h - 15)
    }

    /// 太陽、月亮沿著弧線移動
    private func drawSunAndMoon(_ x: Canvas, _ t: Double, _ s: Scenery, _ sky: [Double]) {
        let w = s.w, gy = s.groundY, sx = w * 0.72, k = clamp((t - 10) / 7, 0, 1), sy = gy * (0.28 + 0.38 * k * k * (3 - 2 * k)) + max(0, t - 17) * 2.4
        if sky[0] > 0.01 { x.alpha = sky[0]; x.draw(Glow.sprite(0xfff3c0), sx - 34, sy - 34, 68, 68); disc(x, sx, sy, 11, 0xfff6d0) }
        if sky[1] > 0.01 {
            x.alpha = sky[1]
            x.draw(Glow.sprite(0xffb060), sx - 70, sy - 70, 140, 140)
            disc(x, sx, sy, 11 + 6 * k, 0xffe08a)
            disc(x, sx, sy, 7 + 5 * k, 0xfff3c4)
        }
        if sky[2] > 0.01 { x.alpha = sky[2]; disc(x, w * 0.2, gy * 0.24, 14, 0x3d3f86); disc(x, w * 0.2, gy * 0.24, 11, 0xfdf0b8) }
        x.alpha = 1
    }

    private func drawProps(_ x: Canvas, _ g: Game, _ t: Double, _ s: Scenery, _ scroll: Double, _ sky: [Double]) {
        let lamps = sky[2] + sky[1] * 0.5, gy = s.groundY
        for p in s.props {
            let c = store[p.name], px = jsRound(p.x - scroll), y = p.y
            if px > s.w + 4 || px + c.w < -4 { continue }
            tinted(x, g, c, px, y, s.w)
            if p.name == "e.house", t > 0.7, t < 3.3 {
                let k = clamp((t - 0.7) * 3, 0, 1) * clamp((3.3 - t) * 3, 0, 1), dw = max(1, jsRound(26 * k))
                x.draw(store["e.doorway"], from: Rect(0, 0, dw, 47), px + 63, y + 85, dw, 47)
            }
            guard lamps > 0.1 else { continue }
            x.blend = .lighter
            switch p.name {
            case "e.lamp":
                x.alpha = lamps * 0.9; x.draw(Glow.sprite(0xffc878), px - 30, y - 28, 80, 80)
                x.alpha = lamps * 0.35; x.draw(Glow.sprite(0xffb45a), px - 40, gy + 4, 100, 34)
                x.alpha = lamps; x.rect(px + 7, y + 7, 7, 8, 0xffe9b0)
            case "e.vend": x.alpha = lamps * 0.6; x.draw(Glow.sprite(0xbfe6ff), px - 24, y - 14, 80, 70)
            case "e.house": x.alpha = lamps; x.rect(px + 26, y + 66, 26, 22, 0x7a5520); x.rect(px + 104, y + 66, 26, 22, 0x7a5520)
            default: break
            }
            x.alpha = 1; x.blend = .sourceOver
        }
    }

    private func drawWalkers(_ x: Canvas, _ g: Game, _ e: Ending, _ s: Scenery) {
        let t = e.t, w = s.w, gy = s.groundY, mx = s.centerX, out = clamp((t - 1.1) / 1.5, 0, 1), fy = jsRound(lerp(gy + 13, gy + 30, out)), walking = t > Ending.walkStart
        var bounce = 0.0
        if t > 1.05 {
            let me: Sprite
            if t < 3.6 { me = g.person(.down, out < 1 ? [1, 0, 2, 0][Int(t * 6) % 4] : 0, blink: t.truncatingRemainder(dividingBy: 3) < 0.13) }
            else {
                let step = walking && t < Ending.nightStart - 0.5 ? [1, 0, 2, 0][Int(e.scroll / 9) % 4] : 0
                me = g.person(.right, step)
                bounce = step > 0 ? 1 : 0
            }
            x.rect(mx - 6, fy - 2, 12, 3, 0x1e0a2d, 0.3)
            tinted(x, g, me, mx - 11, fy - 29, w, isLead: true)
        }
        // 小紫：跟著走 → 追蝴蝶 → 跳到你頭上
        guard t > 2 else { return }
        let out2 = clamp((t - 2) / 1.4, 0, 1), ride = clamp((t - 14.9) / 0.55, 0, 1), chase = clamp((t - 7.6) / 0.5, 0, 1) * clamp((11 - t) / 0.6, 0, 1)
        var px = mx - 28 * out2 + chase * 54, py = lerp(gy + 13, gy + 31, out2), hop = chase > 0.5 ? abs(sin((t - 8.1) * 4.4)) * 9 : 0
        let cat: Sprite
        if ride >= 1 {
            px = mx + 1
            py = fy - 20 + bounce
            cat = store[sin(t * 2.4) > -0.2 ? "cat" : "cat2"]
        } else {
            if ride > 0 { px = lerp(px, mx + 1, ride); py = lerp(py, fy - 20, ride); hop = sin(ride * .pi) * 22 }
            cat = t < 3.5 ? store["petF\(out2 < 1 ? Int(t * 7) % 2 : 0)"] : walking ? store["petS\(hop > 1 && ride > 0 ? 0 : Int(e.scroll / 5 + chase * t * 9) % 4)"] : store["cat"]
            if hop == 0 { x.rect(jsRound(px) - 7, jsRound(py) - 2, 14, 3, 0x1e0a2d, 0.3) }
        }
        tinted(x, g, cat, jsRound(px) - Double(cat.width >> 1), jsRound(py - hop) - cat.h + 1, w, isLead: true)
    }

    private func drawFireflies(_ x: Canvas, _ n: Int, _ at: (Double) -> (Double, Double, Double)) {
        x.blend = .lighter
        for i in 0..<n {
            let (px, py, a) = at(Double(i))
            x.alpha = a
            x.draw(Glow.sprite(0xc9ff8a), px - 6, py - 6, 13, 13)
            x.rect(jsRound(px), jsRound(py), 1, 1, 0xf4ffc8)
        }
        x.alpha = 1; x.blend = .sourceOver
    }

    // MARK: 山坡上看星星

    private func drawHill(_ x: Canvas, _ g: Game, _ t: Double, _ s: Scenery) {
        let u = t - Ending.nightStart, w = s.w, h = s.h, hy = s.hillY, drift = jsRound(-6 * (1 - min(1, u / 9)))
        x.draw(s.night, 0, drift)
        for i in 0..<46 {
            let k = Double(i), a = sin(t * (1 + hash01(k, 5) * 2) + k * 3), px = (hash01(k, 71) * w).rounded(.down), py = (hash01(k, 72) * hy * 0.72).rounded(.down)
            guard a > 0.1, hypot((px - w * 0.36) / 62, (py - hy * 0.57) / 44) > 1 else { continue }
            x.rect(px, py, 1, 1, 0xffffff, a)
            if a > 0.8, i % 4 == 0 { x.rect(px - 1, py, 3, 1, 0xffffff, a * 0.5); x.rect(px, py - 1, 1, 3, 0xffffff, a * 0.5) }
        }
        for i in 0..<30 where hash01(Double(i), (t / Double(3 + i % 4)).rounded(.down) + Double(i)) > 0.5 {
            x.rect((hash01(Double(i), 81) * w).rounded(.down), hy - 26 + (hash01(Double(i), 82) * 22).rounded(.down) + drift, 2, 1, i % 4 != 0 ? 0xffe08a : 0x9fd8ff)
        }
        // 流星
        for (phase, left) in [(u.truncatingRemainder(dividingBy: 5.3), 0.52), ((u + 2.9).truncatingRemainder(dividingBy: 7.1), 0.2)] {
            let k = phase / 0.8
            if k < 1 { for i in 0..<16 { x.rect(jsRound(w * left + k * 70 - Double(i) * 2), jsRound(hy * 0.12 + k * 26 - Double(i) * 0.75), 2, 1, 0xffffff, (1 - Double(i) / 16) * (1 - k)) } }
        }
        drawConstellation(x, t, u, s)
        x.draw(s.slope, 0, hy - 24)
        x.draw(store["e.tree"].tinted(2), jsRound(w * 0.72), hy - 24 + 2 - 74)
        let bx = jsRound(w * 0.4), by = hy + 4, lean = clamp((u - 8) / 1.2, 0, 1)
        x.draw(g.person(.up, 0, sitting: true).tinted(3), from: Rect(0, 0, 22, 26), bx - 17, by - 41, 22, 26)
        x.draw(store["petB\(g.calm ? 0 : Int(t * 1.3) % 2)"].tinted(3), jsRound(bx + 6 - lean * 4), by - 37)
        x.draw(store["e.benchB"].tinted(2), bx - 33, by - 24)
        drawFireflies(x, 12) { i in
            (hash01(i, 91) * w + sin(t * 0.7 + i) * 8, hy - 12 + hash01(i, 92) * (h - hy) + sin(t + i * 2) * 5, max(0, sin(t * 1.5 + i * 1.7)))
        }
    }

    /// 小紫座：一段一段連起來，最後浮出眼睛、鬍鬚和鼻子
    private func drawConstellation(_ x: Canvas, _ t: Double, _ u: Double, _ s: Scenery) {
        let stars = Ending.constellation, kx = jsRound(s.w * 0.36), ky = jsRound(s.hillY * 0.57), z = min(1.6, s.w / 200), progress = clamp((u - 1.4) / 4.2, 0, 1) * Double(stars.count - 1)
        func at(_ i: Int) -> Point { Point(kx + stars[i].x * z * 1.4, ky + stars[i].y * z * 1.35) }
        for i in 1..<stars.count {
            let k = clamp(progress - Double(i) + 1, 0, 1)
            if k <= 0 { break }
            let a = at(i - 1), b = at(i), n = b.distance(to: a).rounded(.up)
            for q in stride(from: 0, to: n * k, by: 1) where Int(q) % 4 < 3 { x.rect(jsRound(lerp(a.x, b.x, q / n)), jsRound(lerp(a.y, b.y, q / n)), 1, 1, 0xaeb8ff) }
        }
        for i in 0..<stars.count - 1 {
            let p = at(i), px = jsRound(p.x), py = jsRound(p.y), on = progress >= Double(i), r = on ? 3 + (sin(t * 3 + Double(i)) > 0.3 ? 1.0 : 0) : 2
            x.alpha = on ? 1 : 0.55
            x.rect(px - 1, py - 1, 3, 3, 0xffffff)
            x.rect(px - r, py, r * 2 + 1, 1, 0xaab8ff)
            x.rect(px, py - r, 1, r * 2 + 1, 0xaab8ff)
        }
        x.alpha = 1
        guard u > 6.2 else { return }
        x.alpha = min(1, (u - 6.2) / 1.2)
        for side in [-1.0, 1] {
            let px = jsRound(kx + side * 11 * z), py = jsRound(ky - z)
            if sin(t * 1.3) > -0.85 { x.rect(px - 1, py - 2, 3, 4, 0xffe9b0) } else { x.rect(px - 2, py, 5, 1, 0xffe9b0) }
            for q in [0.0, 1] { for i in stride(from: 0, to: 11 * z, by: 2) {
                x.rect(jsRound(kx + side * (19 * z + i)), jsRound(ky + (4 + q * 4) * z + (q == 1 ? i * 0.22 : -i * 0.1)), 1, 1, 0x8f9cf0)
            } }
        }
        x.rect(kx - 1, jsRound(ky + 4 * z), 3, 2, 0xe6a5c4)
        x.alpha = 1
    }
}
