import Foundation

/// 房間燈光：在低解析度的光照圖上疊燈，再乘到畫面上。
extension SceneRenderer {
    /// 環境光：每個時段 [關燈, 開燈]
    private static let ambient: [RoomID: [(off: RGB, on: RGB)]] = [
        .study: [(0xe6ded6, 0xfbf3e2), (0xa56f7e, 0xe6bd96), (0x3a3f86, 0xd3b98f)], .bed: [(0xe9e1d8, 0xfaf0e0), (0xa06a78, 0xdfb18c), (0x363d85, 0xcda57f)],
        .living: [(0xebe3d6, 0xfbf1de), (0xb0727a, 0xe2b48a), (0x30357a, 0xcfab7e)], .hall: [(0xbdb3bf, 0xefe3d0), (0x74587c, 0xd9ad80), (0x33346f, 0xc9a273)],
        .bath: [(0xd5dcde, 0xf4f6f2), (0x8e6c86, 0xd9c7b4), (0x33447c, 0xc4cdc4)], .kit: [(0xc6bcc2, 0xf3e7d2), (0x755a7e, 0xdcb285), (0x33366f, 0xd6b07c)],
        .entry: [(0xbfb4be, 0xf0e2cf), (0x735678, 0xd8a981), (0x363a74, 0xc9a37b)], .balc: [(0xffffff, 0xffffff), (0xe39c86, 0xe8a890), (0x6d74c4, 0x8f8fd0)],
    ]

    /// 陽台的天空：自己會亮，不受環境光影響
    static let skyArea = Rect(560, 16, 288, 48)

    private func level(_ r: RoomID) -> Double { game.lightLevel[r, default: 0] }

    private func ambientColor(_ r: RoomID) -> RGB {
        let l = level(r), w = game.skyWeights, total = w.reduce(0, +)
        var sum = (0.0, 0.0, 0.0)
        for (t, c) in Self.ambient[r]!.enumerated() where w[t] >= 0.004 {
            sum.0 += w[t] * lerp(Double(c.off.r), Double(c.on.r), l)
            sum.1 += w[t] * lerp(Double(c.off.g), Double(c.on.g), l)
            sum.2 += w[t] * lerp(Double(c.off.b), Double(c.on.b), l)
        }
        func channel(_ v: Double) -> Int { Int(jsRound(clamp(v / total, 0, 255))) }
        return RGB(channel(sum.0), channel(sum.1), channel(sum.2))
    }

    private func glow(_ x: Double, _ y: Double, _ r: Double, _ c: RGB, _ strength: Double = 1, squash: Double = 1) {
        guard strength >= 0.01 else { return }
        light.alpha = min(1, strength)
        light.draw(Glow.sprite(c), x - r, y - r * squash, r * 2, r * 2 * squash)
        light.alpha = 1
    }
    /// 自己會發光的東西，直接打到全亮
    private func bright(_ x: Double, _ y: Double, _ w: Double, _ h: Double) { light.rect(x, y, w, h, 0xffffff) }

    /// 房間之間互相漏光的開口
    private struct Leak { let a, b: RoomID; let atA, atB: Point; let vertical, needsStudyDoor: Bool }
    private static let leaks: [Leak] = House.doors.map { d in
        let x = Double(d.x) * 16 + 16, b = Double(d.base) * 16
        return Leak(a: d.up, b: d.down, atA: Point(x, b - 66), atB: Point(x, b + 4), vertical: true, needsStudyDoor: d.up == .study)
    } + House.gaps.map { g in
        let x = Double(g.x) * 16, y = (Double(g.y) + Double(g.h) / 2) * 16
        return Leak(a: g.left, b: g.right, atA: Point(x - 2, y), atB: Point(x + 18, y), vertical: false, needsStudyDoor: false)
    }

    func drawLighting() {
        let g = game, l = light, w = g.skyWeights, width = Double(lightTarget.width), height = Double(lightTarget.height), q = g.lampStrength
        l.rect(0, 0, width, height, RGB.mix(RGB.mix(0x6a5f86, 0xb0848c, w[1]), 0xdcd3d6, w[0]))
        l.setTransform(x: -origin.x, y: -origin.y)
        for r in RoomID.allCases {
            let a = House.area(r), y = a.y - 72
            if a.x - origin.x > width || a.maxX < origin.x || y - origin.y > height || a.maxY < origin.y { continue }
            let top = [.hall, .bath, .kit, .entry, .living].contains(r) ? a.y - 48 : y
            var clip = [Rect(a.x, top, a.w, a.maxY - top)]
            if r == .hall { clip += [Rect(544, 208, 16, 96), Rect(176, 224, 16, 80)] }
            if r == .kit { clip.append(Rect(544, 368, 16, 80)) }
            l.clipped(to: clip) {
                l.blend = .sourceOver
                l.rect(a.x - 20, top, a.w + 40, a.maxY - top, ambientColor(r))
                if r == .balc { let s = Self.skyArea; bright(s.x, s.y, s.w, s.h) }
                l.blend = .lighter
                drawLamps(r, a, q)
                if q > 0.2 { drawLeaks(r, q) }
            }
        }
        l.blend = .sourceOver
        for d in House.doors {
            let x = Double(d.x) * 16, y = Double(d.base) * 16 - 64, up = ambientColor(d.up)
            l.rect(x, y, 32, 16, RGB.mix(up, ambientColor(d.down), 0.3))
            if d.up != .balc, d.up != .study || g.house.studyDoorOpen { l.rect(x + 4, y + 28, 24, 36, RGB.mix(up, 0xffffff, level(d.up) * 0.3)) }
        }
    }

    /// 光照圖在陽台的天空留白，所以擋在天空前面的東西要依輪廓另外乘上環境光，才不會上半截亮、下半截暗。
    func shadeSkyline() {
        let c = ambientColor(.balc), s = Self.skyArea, v = game.viewport, z = v.zoom
        guard c != 0xffffff, s.x < v.x + v.worldWidth, s.maxX > v.x, s.y < v.y + v.worldHeight, s.maxY > v.y else { return }
        skyline.setTransform(scale: z, x: -s.x * z, y: -s.y * z)
        for draw in overSky { draw(skyline) }
        skyline.blend = .sourceIn
        skyline.rect(s.x, s.y, s.w, s.h, c)
        main.setTransform()
        main.blend = .multiply
        main.draw(skylineTarget, jsRound((s.x - v.x) * z), jsRound((s.y - v.y) * z))
        main.blend = .sourceOver
        main.setTransform(scale: z, x: -v.x * z, y: -v.y * z)
    }

    private func drawLeaks(_ r: RoomID, _ q: Double) {
        for k in Self.leaks where !k.needsStudyDoor || game.house.studyDoorOpen {
            guard r == k.a || r == k.b else { continue }
            let other = k.a == r ? k.b : k.a, p = k.a == r ? k.atA : k.atB, strength = level(other) * (1 - level(r) * 0.85) * q
            if other == .balc || level(other) < 0.02 { continue }
            if k.vertical { glow(p.x, p.y, 42, 0x8a6c4c, strength * 0.85, squash: 0.7) } else { glow(p.x, p.y, 56, 0x7d664c, strength * 0.8, squash: 0.75) }
        }
    }

    private func drawLamps(_ r: RoomID, _ a: Rect, _ q: Double) {
        let g = game, h = g.house, t = g.time, w = g.skyWeights, on = level(r)
        /// 一盞燈；halo 大於 0 時，畫面上會再加一圈光暈
        func lamp(_ x: Double, _ y: Double, _ radius: Double, _ c: RGB, _ strength: Double = 1, squash: Double = 1, halo: Double = 0) {
            glow(x, y, radius, c, strength * q, squash: squash)
            if halo > 0 { bloom.append((x, y, halo, c, strength * q)) }
        }
        if on > 0.01, r != .balc { glow(a.x + a.w / 2, a.y + a.h / 2 - 8, max(a.w, a.h) / 16 * 9.5, 0x35454f, on * (0.25 * w[0] + 0.8 * w[1] + w[2]), squash: 0.72) }
        switch r {
        case .study:
            let s = h.deskRaised ? -12.0 : 0
            if h.screenPage < 2 { bright(85, 31 + s, 48, 23); lamp(109, 52 + s, 64, h.screenPage == 1 ? 0x6a70c8 : 0x6f7ff0, 0.75, halo: 44) }
            if h.screenBarOn { lamp(109, 62 + s, 46, 0xffd79a, 0.8); bright(93, 27 + s, 32, 2) }
            if h.airPurifierOn { bright(307, 157, 4, 1) }
            bright(136, 79, 3, 2)
            let curtain = Double(h.curtainWidth)
            if h.curtainStage < 2 { bright(170 + curtain - 1, 19, max(0, 31 - curtain + 1), 32) }
            bright(290, 28, 1, 1)
            for i in 0..<5 where sin(t * (5 + Double(i) * 2.7) + Double(i) * 9) > -0.3 { bright(289 + Double(i) * 2, 56, 1, 1) }
        case .bed:
            if h.bedLampOn { lamp(442, 58, 78, 0xffc777, halo: 34); bright(434, 45, 16, 11) }
            if !h.bedCurtainClosed { bright(465, 21, 38, 24) }
            bright(522, 54, 9, 4)
            if q > 0.3 { for f in Self.fairyLights { bright(f.x, f.y, 2, 2); lamp(f.x + 1, f.y + 1, 13, f.color, 0.5) } }
        case .living:
            if h.tvChannel > 0 {
                let c: RGB = h.tvChannel == 1 ? 0x7fc4e0 : h.tvChannel == 2 ? 0x8a62d8 : [0x8fc8f0, 0xe08a60, 0x5a62c0][h.timeOfDay.rawValue]
                bright(586, 132, 56, 33)
                lamp(614, 180, 96, c, 0.7 + 0.18 * sin(t * 7) + 0.1 * sin(t * 17), halo: 50)
            }
            if h.floorLampOn { lamp(675, 256, 92, 0xffc06a, halo: 40); bright(666, 232, 18, 17) }
            lamp(822, 222, 44, 0x4fb8d8, 0.7, halo: 26)
            bright(802, 199, 40, 22)
            if !h.livingCurtainClosed { bright(673, 138, 29, 34); bright(738, 138, 29, 34) }
            if h.acOn { bright(835, 137, 6, 1) }
        case .hall:
            if h.nightLightOn { lamp(460, 248, 42, 0xffcf7a, 0.9, halo: 16); bright(457, 242, 7, 8) }
            if on > 0.02 { for x in [294.0, 423] { lamp(x, 230, 46, 0xffc878, on * 0.8, halo: 20); bright(x - 5, 223, 12, 9) } }
            if h.robotOut { bright(jsRound(g.robot.x), jsRound(g.robot.y - 8), 1, 1) }
        case .kit:
            if h.pendantOn { lamp(342, 430, 76, 0xffbe6a, 0.62, squash: 0.8, halo: 20); bright(330, 394, 24, 7) }
            if h.fridgeOpen { lamp(258, 378, 52, 0xd8f0ff, 0.9); bright(245, 324, 24, 56) }
            if h.stoveOn { lamp(439, 358, 34, 0x5aa8ff, 0.8, halo: 16); bright(432, 354, 12, 5) }
            if h.microwaveUntil > t { lamp(410, 350, 34, 0xffc060, 0.9); bright(399, 345, 18, 11) }
            bright(433, 347, 26, 1)
            lamp(446, 364, 30, 0xffdf9a, 0.5)
        case .bath: bright(39, 214, 28, 18)
        case .balc: glow(720, 112, 50, 0xd8a468, level(.living) * 0.8 * q)
        case .entry: break
        }
    }
}
