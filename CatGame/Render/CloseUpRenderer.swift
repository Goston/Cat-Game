import Foundation

/// 畫出書桌、層架、電子琴與望遠鏡的特寫。
final class CloseUpRenderer {
    private let game: Game
    private var store: SpriteStore { .shared }
    init(game: Game) { self.game = game }

    func draw(_ x: Canvas) {
        guard let k = game.closeUp else { return }
        let g = game, v = g.viewport, f = CloseUp.frame(in: v), s = f.scale, W = CloseUp.width, H = CloseUp.height, w = g.skyWeights
        x.setTransform()
        x.rect(0, 0, v.pixelWidth, v.pixelHeight, 0x100916, 0.72)
        // 木框
        x.setTransform(scale: s, x: f.x, y: f.y)
        x.rect(-5, -5, W + 10, H + 10, 0x2a1518)
        x.rect(-4, -4, W + 8, H + 8, 0x8f5529)
        x.rect(-4, -4, W + 8, 1, 0xd39a58)
        x.rect(-4, -4, 1, H + 8, 0xd39a58)
        x.rect(-1, -1, W + 2, H + 2, 0x4b2419)
        x.draw(store[k.spriteName], 0, 0)

        switch k {
        case .piano: drawPiano(x)
        case .scope: drawScope(x)
        case .desk: drawDesk(x)
        case .shelf:
            if sin(g.time * 2.2) > -0.2 { x.rect(25, 37, 2, 1, 0x5dff6a) }
            for i in 0..<8 where sin(g.time * (4 + Double(i) * 1.9) + Double(i) * 7) > -0.3 { x.rect(17 + Double(i) * 6, 122, 2, 1, 0x5dff6a) }
        }
        if g.pet.following {
            if k == .desk { x.draw(g.catIdle, 41, 101) }
            if k == .piano { x.draw(g.catIdle, 184, 20) }
        }
        // 房間燈光也影響特寫
        let dark = (1 - g.lightLevel[k == .piano ? .living : .study, default: 0]) * (w[2] + w[1] * 0.55 + w[0] * 0.08)
        if k != .scope, dark > 0.02 {
            x.blend = .multiply
            x.rect(0, 0, W, H, RGB.mix(k == .desk && g.house.screenBarOn ? 0xb9a08e : 0x5b5e9c, 0xc08078, w[1]), dark)
            x.blend = .sourceOver
        }
        if k == .desk {
            drawScreen(x, f)
            if g.house.screenPage < 2, w[0] < 0.5 {
                x.setTransform(scale: s, x: f.x, y: f.y)
                x.blend = .lighter
                x.rect(44, 84, 136, 42, 0x4650be, 0.10)
                x.blend = .sourceOver
            }
        }
        x.setTransform(scale: s, x: f.x, y: f.y)
        if let item = g.selection, !g.typing, let r = k.rect(of: item) { drawSelection(x, r) }
        x.setTransform()
    }

    /// 選取框的四個角
    private func drawSelection(_ x: Canvas, _ r: Rect) {
        let q = Double(game.frame(3, 2)), x0 = r.x - 2 - q, y0 = r.y - 2 - q, x1 = r.maxX + 1 + q, y1 = r.maxY + 1 + q
        for o in [1.0, 0] {
            let c: RGB = o == 1 ? 0x2a1518 : 0xffec96
            for (u, v, right, down) in [(x0, y0, true, true), (x1, y0, false, true), (x0, y1, true, false), (x1, y1, false, false)] {
                x.rect(right ? u + o : u - 4 + o, v + o, 5, 1, c)
                x.rect(u + o, down ? v + o : v - 4 + o, 1, 5, c)
            }
        }
    }

    // MARK: 書桌

    private func drawDesk(_ x: Canvas) {
        let g = game, h = g.house
        x.rect(74, 8, 76, 2, h.screenBarOn ? 0xfff1c8 : 0x4a463f)
        drawDigits(x, g.clockNow, 14, 98, 0x23262a)
        x.draw(store["c.mfan\(h.deskFanOn ? (g.calm ? 3 : g.frame(14, 4)) : 0)"], 180, 86)
        x.draw(store["c.cup"], 203, 103 - jsRound(h.cupLift))
        x.rect(198, 130, 20, 6, Ramp.iron[1])
        x.rect(198, 130, 20, 1, Ramp.iron[4])
        x.rect(207, 132, 9, 3, 0xc4cdbd)
        x.rect(200, 132, 2, 1, Ramp.white[3])
        x.rect(203, 133, 2, 1, Ramp.white[3])
    }

    /// 七段顯示器的數字
    private func drawDigits(_ x: Canvas, _ text: String, _ left: Double, _ y: Double, _ c: RGB) {
        let segments: [Character: Rect] = ["a": Rect(1, 0, 2, 1), "g": Rect(1, 3, 2, 1), "d": Rect(1, 7, 2, 1), "f": Rect(0, 1, 1, 2), "b": Rect(3, 1, 1, 2), "e": Rect(0, 4, 1, 3), "c": Rect(3, 4, 1, 3)]
        let shapes: [Character: String] = ["0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc", "5": "afgcd", "6": "afgedc", "7": "abc", "8": "abcdefg", "9": "abfgcd"]
        var u = left
        for ch in text {
            guard let shape = shapes[ch] else { x.rect(u, y + 2, 1, 1, c); x.rect(u, y + 5, 1, 1, c); u += 2; continue }
            for s in shape { let r = segments[s]!; x.rect(u + r.x, y + r.y, r.w, r.h, c) }
            u += 5
        }
    }

    private func drawScreen(_ x: Canvas, _ f: (x: Double, y: Double, scale: Double)) {
        let g = game, s = f.scale, r = CloseUp.screen, left = f.x + r.x * s, top = f.y + r.y * s, w = r.w * s, h = r.h * s
        x.setTransform()
        x.clipped(to: [Rect(left, top, w, h)]) {
            switch g.house.screenPage {
            case 0: drawWallpaper(x, left, top, s)
            case 1: drawCode(x, left, top, w, h, s)
            default: x.rect(left, top, w, h, 0x0b0a12)
            }
        }
        x.setTransform()
    }

    /// 桌布：星空、波浪，中間一個顯示數字的視窗
    private func drawWallpaper(_ x: Canvas, _ left: Double, _ top: Double, _ s: Double) {
        let r = CloseUp.screen, sky: [RGB] = [0x14104a, 0x1b1664, 0x251f7e, 0x302b9a, 0x3b3cb8, 0x5360d4]
        x.setTransform(scale: s, x: left, y: top)
        for j in 0..<Int(r.h) { x.rect(0, Double(j), r.w, 1, sky[Int(Double(j) / r.h * 6)]) }
        for i in 0..<40 { x.rect(Double(i * 37 % Int(r.w)), Double(i * 23 % 30), 1, 1, 0xffffff) }
        for i in 0..<Int(r.w) {
            let k = Double(i)
            x.rect(k, 46 + jsRound(sin(k * 0.09) * 3), 1, 20, 0x6f84ec)
            x.rect(k, 52 + jsRound(sin(k * 0.07 + 2) * 3), 1, 20, 0xa9baff)
        }
        x.rect(16, 7, 74, 43, 0x14151c)
        x.rect(18, 12, 70, 36, 0xe2eaf7)
        for (i, c) in ([0xff5f57, 0xfebc2e, 0x28c840] as [RGB]).enumerated() { x.rect(18 + Double(i) * 3, 9, 2, 2, c) }
        for i in stride(from: 0.0, to: 70, by: 7) { x.rect(18 + i, 12, 1, 36, 0xcbd6ea) }
        for i in stride(from: 0.0, to: 36, by: 6) { x.rect(18, 12 + i, 70, 1, 0xcbd6ea) }
        x.setTransform()
        text(x, game.screenNumber, 12 * max(1, jsRound(s * 14 / 12)), 0x2c3252, left + 53 * s, top + 25 * s, centered: true)
        text(x, "為什麼是這個數？", jsRound(s * 5.4), 0x8a7a5a, left + 53 * s, top + 40 * s, centered: true)
    }

    private func drawCode(_ x: Canvas, _ left: Double, _ top: Double, _ w: Double, _ h: Double, _ s: Double) {
        let g = game
        x.rect(left, top, w, h, 0x1b1c26)
        x.rect(left, top, w, 6 * s, 0x2b2d40)
        let size = max(8, jsRound(s * 3.7)), lineHeight = jsRound(size * 1.24), rows = Int((h - 8 * s) / lineHeight)
        text(x, g.house.typedCount > StudyCode.secondFileStart ? "StudyRoom.vue" : "StudyController.java", size, 0x9aa0b8, left + 3 * s, top + 3 * s)
        let lines = StudyCode.text.prefix(max(g.house.typedCount, 1)).split(separator: "\n", omittingEmptySubsequences: false), from = max(0, lines.count - rows)
        for (i, line) in lines[from...].enumerated() {
            let y = top + 8 * s + lineHeight * (Double(i) + 0.5)
            text(x, String(format: "%2d", from + i + 1), size, 0x565a74, left + 2 * s, y)
            var u = left + 10 * s
            for token in StudyCode.highlight(String(line)) { u += text(x, token.text, size, token.color, u, y) }
            if i == lines.count - 1 - from, g.frame(2, 2) == 0 { x.rect(u + s * 0.4, y - lineHeight * 0.4, max(1, s * 0.6), lineHeight * 0.8, 0xffd36b) }
        }
    }

    /// 以垂直置中畫一段文字，回傳寬度。
    @discardableResult
    private func text(_ x: Canvas, _ s: String, _ size: Double, _ c: RGB, _ u: Double, _ y: Double, centered: Bool = false) -> Double {
        if s.isEmpty { return 0 }
        let t = TextSprites.sprite(s, size: size, color: c)
        x.draw(t.sprite, jsRound(u - (centered ? t.advance / 2 : 0)) - t.inset, jsRound(y - t.sprite.h / 2))
        return t.advance
    }

    // MARK: 電子琴

    private func drawPiano(_ x: Canvas) {
        let g = game, p = g.piano, top = Piano.top, height = Piano.whiteHeight
        func pressed(_ k: Piano.KeyShape) -> Bool { p.pressedUntil[k.semitone, default: 0] > g.time }
        for k in Piano.keys where !k.isBlack {
            if pressed(k) {
                x.rect(k.x, top, k.width - 1, height, 0xdcc8f4)
                x.rect(k.x, top + height - 2, k.width - 1, 2, Ramp.plum[4])
                // 白鍵變色後，把兩側的黑鍵補回來
                for z in Piano.keys where z.isBlack && abs(z.semitone - k.semitone) == 1 {
                    x.rect(z.x, top, z.width, 31, Ramp.iron[0])
                    x.rect(z.x + 1, top, z.width - 2, 27, Ramp.iron[2])
                    x.rect(z.x + 1, top + 25, z.width - 2, 2, Ramp.iron[4])
                }
            } else if k.semitone == Piano.song[p.progress] {
                let q = jsRound(sin(g.time * 6))
                x.rect(k.x + 4, top + 36 + q, 4, 4, 0xe2506a)
                x.rect(k.x + 4, top + 36 + q, 2, 1, 0xffb3c0)
            }
        }
        for k in Piano.keys where k.isBlack && pressed(k) {
            x.rect(k.x + 1, top, k.width - 2, 29, Ramp.plum[3])
            x.rect(k.x + 1, top + 27, k.width - 2, 2, Ramp.plum[5])
        }
        let playing = p.pressedUntil.values.contains { $0 > g.time - 0.3 }
        for i in 0..<23 {
            let h = playing ? jsRound(abs(sin(g.time * 9 + Double(i) * 1.7)) * 8) : 1
            x.rect(79 + Double(i) * 3, 60 - h, 2, h, 0x6ec8ff)
        }
    }

    // MARK: 望遠鏡

    private func drawScope(_ x: Canvas) {
        let g = game, W = CloseUp.width, H = CloseUp.height, from = Rect(jsRound(g.scope.x - W / 2), jsRound(g.scope.y - H / 2), W, H)
        x.rect(0, 0, W, H, 0x0b0710)
        // 鏡頭可能超出全景圖，超出的部分留黑
        let u = max(0, from.x), v = max(0, from.y), w = min(Scope.width, from.maxX) - u, h = min(Scope.height, from.maxY) - v
        g.blendSky(x) { x.draw(store["c.scope\($0)"], from: Rect(u, v, w, h), u - from.x, v - from.y, w, h) }
        // 夜晚偶爾有流星
        let k = g.time.truncatingRemainder(dividingBy: 9) / 0.8
        if g.house.timeOfDay == .night, k < 1 {
            for i in 0..<10 { x.rect(jsRound(60 + k * 90 - Double(i) * 2), jsRound(26 + k * 34 - Double(i) * 0.8), 2, 1, 0xffffff, (1 - Double(i) / 10) * (1 - k)) }
        }
        x.draw(store["c.mask"], 0, 0)
    }
}
