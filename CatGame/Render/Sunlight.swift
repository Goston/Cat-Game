import Foundation

/// 窗光：條紋只落在地板；站著的東西擋住光，並依腳下的位置整個變亮，靠窗側多一道亮邊。
extension SceneRenderer {
    private struct Beam { let window: SunBeam.Window; let time: Int; let x, windowX, width: Double }

    private func visibleBeams() -> [Beam] {
        SunBeam.windows.flatMap { n -> [Beam] in
            let x = jsRound(n.left(game.house)), w = n.right - x
            guard w >= 3 else { return [] }
            return (0..<3).filter { game.skyWeights[$0] > 0.01 }.map { t in
                let b = SunBeam.all[t]
                return Beam(window: n, time: t, x: b.slant > 0 ? x : x + jsRound(b.slant * Double(b.length)), windowX: x, width: w)
            }
        }
    }

    /// 開燈時窗光比較不明顯
    private func strength(_ r: RoomID, _ t: Int, tint: Bool) -> Double {
        let l = game.lightLevel[r, default: 0]
        return tint ? SunBeam.all[t].tint * (1 - l * [0.1, 0.2, 0.8][t]) : SunBeam.all[t].dodge * (1 - l * [0.4, 0.75, 0.95][t])
    }

    func drawSunlight(_ items: [Standing]) {
        let g = game, v = g.viewport, z = v.zoom, w = g.skyWeights
        var x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9
        func include(_ a: Double, _ b: Double, _ c: Double, _ d: Double) { x0 = min(x0, a); y0 = min(y0, b); x1 = max(x1, c); y1 = max(y1, d) }
        let beams = visibleBeams().filter { b in
            let s = SunBeam.all[b.time], l = Double(s.length), full = (b.width + abs(s.slant) * l).rounded(.up), room = House.area(b.window.room), y = b.window.y
            if b.x > v.x + v.worldWidth || b.x + full < v.x || y > v.y + v.worldHeight || y + l < v.y { return false }
            include(max(b.x, room.x) - 30, y - 70, min(b.x + full, room.maxX) + 30, min(y + l, room.maxY) + 6)
            return true
        }
        for (e, x, y) in [(g.me.exposure, g.me.x, g.me.y), (g.pet.exposure, g.pet.x, g.pet.y)] where e.max()! > 0.02 { include(x - 16, y - 34, x + 16, y + 3) }
        guard x1 >= x0 else { return }
        let dx = max(0, ((x0 - v.x) * z).rounded(.down)), dy = max(0, ((y0 - v.y) * z).rounded(.down))
        let dw = min(v.pixelWidth, ((x1 - v.x) * z).rounded(.up)) - dx, dh = min(v.pixelHeight, ((y1 - v.y) * z).rounded(.up)) - dy
        guard dw >= 1, dh >= 1 else { return }

        for (k, tint) in [false, true].enumerated() {
            let c = self.beams[k]
            c.setTransform(scale: z, x: -v.x * z, y: -v.y * z)
            for b in beams {
                let room = House.area(b.window.room), top = max(b.window.y, room.y)
                c.clipped(to: [Rect(room.x, top, room.w, room.maxY - top)]) {
                    c.alpha = min(1, strength(b.window.room, b.time, tint: tint) * w[b.time])
                    c.draw(SunBeam.sprite(width: Int(b.width), b.time, framed: b.window.framed, tint: tint), b.x, b.window.y)
                }
            }
            for i in items where i.x <= x1 && i.x + i.sprite.w >= x0 && i.y <= y1 && i.y + i.sprite.h >= y0 {
                c.blend = .destinationOut
                c.alpha = 1
                i.draw(c, i.sprite)
                c.blend = .sourceOver
                for t in 0..<3 {
                    let e = i.exposure?[t] ?? (w[t] > 0.01 ? g.sunExposure(i.x + i.sprite.w / 2, i.base - 4, halfWidth: i.sprite.w / 2, t) : 0)
                    let a = e * w[t] * strength(i.room, t, tint: tint) * (tint ? 1.05 : 1.3)
                    if a > 0.015 { c.alpha = min(1, a); i.draw(c, i.sprite.lit(t, tint: tint)) }
                }
            }
            c.alpha = 1
            main.setTransform()
            main.blend = tint ? .screen : .colorDodge
            main.clipped(to: [Rect(dx, dy, dw, dh)]) { main.draw(beamTargets[k], 0, 0) }
        }
        main.blend = .sourceOver
        main.setTransform(scale: z, x: -v.x * z, y: -v.y * z)
    }

    /// 光柱裡的灰塵
    func drawMotes() {
        let g = game
        if g.calm { return }
        for b in visibleBeams() where b.time < 2 {
            let s = SunBeam.all[b.time], l = Double(s.length) * 0.85, room = House.area(b.window.room)
            for i in 0..<9 {
                let k = Double(i), j = (hash01(k, b.windowX) + g.time * 0.018 * (1 + hash01(k, 3))).truncatingRemainder(dividingBy: 1) * l
                let u = (hash01(k, b.windowX + 5) + sin(g.time * 0.3 + k) * 0.08) * b.width, x = jsRound(b.windowX + u + j * s.slant)
                if x > room.maxX - 2 { continue }
                main.alpha = g.skyWeights[b.time] * max(0, sin(g.time * 0.9 + k * 2.1)) * 0.7
                main.rect(x, jsRound(b.window.y + l - j - 8), 1, 1, 0xfff3cf)
            }
        }
        main.alpha = 1
    }
}
