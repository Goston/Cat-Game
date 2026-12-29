import Foundation

/// 畫出房屋內的一格畫面。繪製順序與網頁版相同。
final class SceneRenderer {
    let game: Game
    /// 主畫布、低解析度光照圖、窗光（提亮與染色各一張）、擋在陽台天空前面的東西
    let main = Canvas(), light = Canvas(), beams = [Canvas(), Canvas()], skyline = Canvas()
    let lightTarget = RenderTarget(), beamTargets = [RenderTarget(), RenderTarget()], skylineTarget = RenderTarget()
    let closeUp: CloseUpRenderer
    let endingRenderer = EndingRenderer()

    /// 光照圖左上角對應的世界座標
    var origin = Point(0, 0)
    /// 發光物外圍的光暈，最後疊在畫面上
    var bloom: [(x: Double, y: Double, radius: Double, color: RGB, strength: Double)] = []

    private var store: SpriteStore { .shared }

    init(game: Game) {
        self.game = game
        closeUp = CloseUpRenderer(game: game)
    }

    /// 站著的東西：會擋住窗光，也會被窗光照亮
    struct Standing {
        let sprite: Sprite
        let x, y, base: Double
        let room: RoomID
        var exposure: [Double]?
        let draw: (Canvas, Sprite) -> Void
    }
    private struct Item { let z: Double; let draw: () -> Void }
    private struct Grounded { let sprite: Sprite; let x, base: Double; let room: RoomID; var exposure: [Double]? }
    private var grounded: [Grounded] = [], standing: [Standing] = []
    /// 可能擋在陽台天空前面的東西，要另外乘上環境光
    private(set) var overSky: [(Canvas) -> Void] = []

    func resize(_ renderer: Renderer, _ v: Viewport) {
        lightTarget.resize(renderer.device, Int(v.worldWidth.rounded(.up)) + 2, Int(v.worldHeight.rounded(.up)) + 2)
        for t in beamTargets { t.resize(renderer.device, Int(v.pixelWidth), Int(v.pixelHeight)) }
        skylineTarget.resize(renderer.device, Int(Self.skyArea.w * v.zoom), Int(Self.skyArea.h * v.zoom))
    }

    /// 收集這一格的所有繪圖指令
    func record() {
        for c in [main, light, skyline] + beams { c.reset() }
        bloom.removeAll(keepingCapacity: true)
        if let e = game.ending { return endingRenderer.draw(main, game, e) }
        origin = game.moveCamera()
        drawHouse()
        if game.closeUp != nil { closeUp.draw(main) }
    }

    /// 依時段比重把三個時段的圖疊在一起
    func blendSky(_ x: Canvas, _ body: (Int) -> Void) { game.blendSky(x, body) }

    private func snap(_ v: Double) -> Double { let z = game.viewport.zoom; return jsRound(v * z) / z }

    private func drawHouse() {
        let g = game, v = g.viewport, x = main
        x.rect(0, 0, v.pixelWidth, v.pixelHeight, 0x120c18)
        x.setTransform(scale: v.zoom, x: -v.x * v.zoom, y: -v.y * v.zoom)
        blendSky(x) { x.draw(store.backgrounds[$0], 0, 0) }
        drawBalconySky()

        var items: [Item] = []
        grounded.removeAll(keepingCapacity: true)
        standing.removeAll(keepingCapacity: true)
        overSky.removeAll(keepingCapacity: true)
        collectFurniture(&items)
        collectCharacters(&items)
        collectDetails(&items)
        for i in items.enumerated().sorted(by: { ($0.element.z, $0.offset) < ($1.element.z, $1.offset) }) { i.element.draw() }

        drawLighting()
        x.blend = .multiply
        x.draw(lightTarget, origin.x, origin.y)
        x.blend = .sourceOver
        shadeSkyline()
        drawSunlight(standing)
        drawMotes()
        x.blend = .lighter
        for b in bloom { x.alpha = min(0.34, b.strength * 0.3); x.draw(Glow.sprite(b.color), b.x - b.radius, b.y - b.radius, b.radius * 2, b.radius * 2) }
        x.alpha = 1; x.blend = .sourceOver
        for p in g.particles {
            x.alpha = p.kind == .puff || p.kind == .dust ? 0.55 * (1 - p.age / p.life) : min(1, (p.life - p.age) * 3)
            x.draw(store["p." + p.kind.rawValue], jsRound(p.x - 4), jsRound(p.y))
        }
        x.alpha = 1
        drawGoal()
        drawDoorHint()

        x.setTransform()
        x.alpha = 0.3 * g.skyWeights[0] + 0.62 * g.skyWeights[1] + 0.85 * g.skyWeights[2]
        x.draw(Glow.vignette, 0, 0, v.pixelWidth, v.pixelHeight, linear: true)
        x.alpha = 1
        for b in g.bubbles { drawBubble(b) }
        for c in g.confetti {
            let z = v.zoom, h = max(1, jsRound(abs(sin(g.time * 5 + c.phase)) * 3))
            x.rect(jsRound(c.x * v.pixelWidth / z) * z, jsRound(c.y * v.pixelHeight / z) * z, 2 * z, h * z, c.color)
        }
    }

    // MARK: 擺設

    /// 躺平或太矮的東西不會擋住窗光
    private static let flat: Set<Thing> = [.bed, .table, .tub, .dining, .stool, .mat]
    private var rooms: [ObjectIdentifier: RoomID] = [:]

    private func collectFurniture(_ items: inout [Item]) {
        let g = game, v = g.viewport, x = main
        for o in g.placements {
            if o.isRobot {
                let bot = store["bot"], bx = jsRound(g.robot.x - 10), by = jsRound(g.robot.y - 13)
                grounded.append(Grounded(sprite: bot, x: bx, base: jsRound(g.robot.y + 1), room: .hall))
                items.append(Item(z: o.z) { [unowned self] in
                    contactShadow(jsRound(g.robot.x), jsRound(g.robot.y + 1), 8)
                    x.draw(bot, bx, by)
                })
                continue
            }
            guard let s = o.sprite(g), o.x <= v.x + v.worldWidth + 4, o.x + s.w >= v.x - 4, o.base - s.h <= v.y + v.worldHeight + 4, o.base >= v.y - 28 else { continue }
            let id = ObjectIdentifier(o), room = rooms[id] ?? House.room(at: o.x + s.w / 2, o.base + 4)
            rooms[id] = room
            let solid = o.z > 0 && o.grounded
            if solid { grounded.append(Grounded(sprite: s, x: o.x, base: o.base, room: room)) }
            let y = o.base - s.h + 1, sky = Self.skyArea
            if o.x + s.w > sky.x, o.x < sky.maxX, y < sky.maxY, o.base >= sky.y {
                overSky.append { [unowned self] c in drawHalo(c, o, s); place(c, o, s) }
            }
            items.append(Item(z: o.z) { [unowned self] in
                drawHalo(x, o, s)
                if o.followsSky { blendSky(x) { _ in if let s = o.sprite(g) { x.draw(s, o.x, y) } } } else { place(x, o, s) }
                if solid, o.thing.map({ !Self.flat.contains($0) }) ?? true {
                    standing.append(Standing(sprite: s, x: o.x, y: y, base: o.base, room: room) { [unowned self] c, q in place(c, o, q) })
                }
            })
        }
    }

    /// 目前可以互動的擺設外圍有一圈閃爍的描邊
    private func drawHalo(_ c: Canvas, _ o: Placement, _ s: Sprite) {
        let g = game
        guard let t = g.target, t.placement === o, g.mode == .play, g.closeUp == nil else { return }
        c.alpha = 0.65 + 0.3 * sin(g.time * 5)
        c.draw(s.halo, o.x - 1, o.base - s.h)
        c.alpha = 1
    }

    /// 畫一件擺設，包含被碰到時的搖晃
    private func place(_ c: Canvas, _ o: Placement, _ s: Sprite) {
        let g = game, y = o.base - s.h + 1
        if o.sway > 0, !g.calm {
            let pushed = o.swayUntil > g.time ? sin(g.time * 20) * 3 * (o.swayUntil - g.time) : 0
            let amount = pushed + (o.sway < 1 ? 1.2 : 0.75) * sin(g.time * 1.3 + o.x)
            // 每三列一段，越上面擺動越大
            for j in stride(from: 0, to: s.h, by: 3) {
                let h = min(3, s.h - j)
                c.draw(s, from: Rect(0, j, s.w, h), o.x + jsRound(amount * pow(1 - j / s.h, 1.4)), y + j, s.w, h)
            }
            return
        }
        var x = o.x
        if let t = o.thing, let until = g.shakeUntil[t], until > g.time, o.sway == 0 { x += jsRound(sin(g.time * 42) * 1.4 * min(1, (until - g.time) * 2.4)) }
        c.draw(s, x, y)
    }

    private func contactShadow(_ x: Double, _ y: Double, _ w: Double) {
        main.rect(x - w, y - 2, w * 2, 3, 0x1e0a2d, 0.34)
        main.rect(x - w + 1, y - 3, w * 2 - 2, 5, 0x1e0a2d, 0.34)
    }

    // MARK: 人物

    private func collectCharacters(_ items: inout [Item]) {
        let g = game, x = main
        let s = g.playerSprite, px = snap(g.me.x), py = snap(g.me.y)
        if g.house.seat == nil { grounded.append(Grounded(sprite: s, x: jsRound(g.me.x) - 11, base: jsRound(g.me.y), room: g.room, exposure: g.me.exposure)) }
        items.append(Item(z: -1) { [unowned self] in drawGround() })
        items.append(Item(z: g.house.seat == .tub ? 287.2 : g.me.y) { [unowned self] in
            drawPlayer(s, px, py)
            let sitting = g.house.seat != nil, h = sitting ? (g.house.seat == .tub ? 17.0 : 26) : 31, y = py - (sitting ? 27 : 29)
            overSky.append { $0.draw(s, from: Rect(0, 0, 22, h), px - 11, y, 22, h) }
            standing.append(Standing(sprite: s, x: px - 11, y: y, base: g.me.y, room: g.room, exposure: g.me.exposure) { $0.draw($1, from: Rect(0, 0, 22, h), px - 11, y, 22, h) })
        })
        if let spot = g.hidingSpot {
            let draw = { (x: Canvas) in
                guard let p = spot.position, g.catIsVisible else { return }
                let c = g.catIdle
                if let h = spot.visibleHeight { x.draw(c, from: Rect(0, 0, 22, h), p.x - 1, p.y, 22, h) } else { x.draw(c, p.x - 1, p.y) }
            }
            overSky.append(draw)
            items.append(Item(z: spot.z) { draw(x) })
        }
        if g.pet.following {
            let c = g.petSprite, cx = snap(g.pet.x), cy = snap(g.pet.y), left = cx - Double(c.width >> 1), top = cy - c.h + 1 - g.pet.lift
            overSky.append { $0.draw(c, left, top) }
            items.append(Item(z: g.pet.z) { [unowned self] in
                if g.pet.perch == nil { contactShadow(cx, cy, 6) }
                x.draw(c, left, top)
                standing.append(Standing(sprite: c, x: left, y: top, base: g.pet.y, room: g.room, exposure: g.pet.exposure) { $0.draw($1, left, top) })
            })
            if g.pet.perch == nil, g.pet.jump == nil {
                grounded.append(Grounded(sprite: c, x: jsRound(g.pet.x) - Double(c.width >> 1), base: jsRound(g.pet.y), room: g.room, exposure: g.pet.exposure))
            }
        }
        if let h = g.hop {
            let draw = { [store] (x: Canvas) in
                let u = h.t / 0.95, turn = cos(u * .pi * 4), w = max(4, jsRound(22 * abs(turn))), c = store["cat3"]
                x.draw(turn < 0 ? c.mirrored : c, jsRound(h.x - w / 2), jsRound(h.y - 21 - sin(u * .pi) * 30 - u * 8), w, 21)
            }
            overSky.append(draw)
            items.append(Item(z: 955) { draw(x) })
        }
    }

    private func drawPlayer(_ s: Sprite, _ px: Double, _ py: Double) {
        let g = game, x = main
        if g.house.seat == .bed { return }
        if let seat = g.house.seat {
            let h = seat == .tub ? 17.0 : 26
            x.draw(s, from: Rect(0, 0, 22, h), px - 11, py - 27, 22, h)
            if seat == .tub {
                x.rect(px - 10, py - 11, 20, 2, 0x9fe2ec)
                for i in 0..<7 { x.rect(px - 13 + Double(i) * 4, py - 12 + jsRound(sin(g.time * 1.6 + Double(i) * 2)), 3, 2, 0xffffff) }
            }
            return
        }
        contactShadow(px, py, 6)
        x.draw(s, px - 11, py - 29)
        guard let lift = g.house.lift else { return }
        let u = min(1, (g.time - lift.start) * 5), y = py - 43 - jsRound(sin(u * .pi * 0.8) * 5)
        for a in 0..<8 {
            let r = Double(a) * .pi / 4 + g.time * 0.9
            x.rect(px + jsRound(cos(r) * 13) - 1, y + 8 + jsRound(sin(r) * 13) - 1, 2, 2, 0xffec96, 0.5)
            x.rect(px + jsRound(cos(r) * 10), y + 8 + jsRound(sin(r) * 10), 1, 1, 0xffec96, 0.5)
        }
        x.draw(store["i." + lift.icon], px - 8, y)
    }

    /// 地板的光澤，決定倒影多明顯
    private static let gloss: [RoomID: Double] = [.study: 0.30, .bath: 0.24, .kit: 0.16, .entry: 0.10, .living: 0.07, .hall: 0.07, .bed: 0.05]

    /// 倒影、濕腳印與影子，只落在地板上
    private func drawGround() {
        let g = game, x = main
        drawDoorGap()
        x.clipped(to: House.floorRects) {
            drawDoorLight()
            for o in grounded { if let a = Self.gloss[o.room] { x.alpha = a; x.draw(o.sprite.reflection, o.x, o.base) } }
            for p in g.footprints {
                x.alpha = min(0.55, (p.expires - g.time) * 0.12)
                if p.vertical { x.rect(p.x - 1, p.y - 3, 2, 3, 0x8fd4ee); x.rect(p.x - 1, p.y + 1, 2, 1, 0x8fd4ee) }
                else { x.rect(p.x - 2, p.y - 1, 3, 2, 0x8fd4ee); x.rect(p.x + 2, p.y - 1, 1, 2, 0x8fd4ee) }
            }
            for o in grounded {
                for t in 0..<3 where g.skyWeights[t] > 0.02 {
                    x.alpha = ShadowStyle.all[t].alpha * g.skyWeights[t] * (1 + (o.exposure?[t] ?? 0) * 0.9)
                    x.draw(o.sprite.shadow(t), o.x, o.base - 1)
                }
            }
            x.alpha = 1
        }
    }

    // MARK: 細節

    static let fairyLights: [(x: Double, y: Double, color: RGB)] = (0..<15).map { i in
        let u = Double(i) / 14, colors: [RGB] = [0xffd873, 0xff9d8a, 0x9fe0c0, 0xa9baff]
        return (jsRound(432 + u * 100), jsRound(20 + abs(sin(u * .pi * 2)) * 7), colors[i % 4])
    }

    private func collectDetails(_ items: inout [Item]) {
        let g = game, x = main
        // 門楣要蓋住走過門洞的人
        for d in House.doors {
            let r = Rect(Double(d.x) * 16 - 2, Double(d.base) * 16 - 48, 36, 13)
            items.append(Item(z: Double(d.base) * 16 + 0.2) { [unowned self] in blendSky(x) { x.draw(store.backgrounds[$0], from: r, r.x, r.y, r.w, r.h) } })
        }
        items.append(Item(z: 240.5) { [unowned self] in drawFishTank() })
        items.append(Item(z: 387.5) { [unowned self] in drawKitchenEffects() })
        items.append(Item(z: 49) {
            let lights = Self.fairyLights, on = g.lampStrength > 0.3
            for (a, b) in zip(lights, lights.dropFirst()) {
                for q in 0..<7 { x.rect(jsRound(lerp(a.x, b.x, Double(q) / 7)), jsRound(lerp(a.y, b.y, Double(q) / 7)) - 1, 1, 1, 0x4a3a30) }
            }
            for (i, l) in lights.enumerated() { x.rect(l.x, l.y, 2, 2, on ? (sin(g.time * 2 + Double(i) * 1.9) > -0.6 ? l.color : 0xc9a878) : 0xd8ccb8) }
        })
        items.append(Item(z: 410.5) { [unowned self] in drawMirror(Rect(602, 370, 14, 34), standAt: Point(608, 419)) })
        items.append(Item(z: 240.2) { [unowned self] in drawMirror(Rect(134, 217, 24, 20), standAt: Point(146, 283)) })
    }

    private func drawMirror(_ r: Rect, standAt p: Point) {
        let me = game.me
        guard abs(me.x - p.x) <= 18, me.y - p.y <= 26, me.y >= p.y - 20 else { return }
        main.clipped(to: [r]) {
            main.alpha = 0.75
            let d: Facing = me.facing == .up ? .down : me.facing == .down ? .up : me.facing
            main.draw(game.person(d, me.step), jsRound(r.x + r.w / 2 - 11 + (me.x - p.x)), jsRound(r.y + max(1, r.h - 29) + (me.y - p.y) * 0.3))
            main.alpha = 1
        }
    }

    private func drawFishTank() {
        let g = game, x = main
        for f in g.fishes {
            let fx = jsRound(f.x), fy = jsRound(f.y), right = f.v > 0
            x.rect(fx - 2, fy, 4, 2, f.colors.0)
            x.rect(fx + (right ? -4 : 2), fy - 1, 2, 1, f.colors.0)
            x.rect(fx + (right ? -4 : 2), fy + 2, 2, 1, f.colors.0)
            x.rect(fx + (right ? -3 : 2), fy, 1, 2, f.colors.0)
            x.rect(fx - 1, fy, 2, 1, f.colors.1)
            x.rect(fx + (right ? 1 : -2), fy, 1, 1, 0x1b1220)
        }
        for p in g.food { x.rect(jsRound(p.x), jsRound(p.y), 1, 1, 0xffe2a0) }
        for i in 0..<4 {
            let y = (g.time * 9 + Double(i) * 5).truncatingRemainder(dividingBy: 19)
            x.rect(836 + jsRound(sin(y * 0.7 + Double(i))), 221 - jsRound(y), 1, 1, 0xd8f6f8)
        }
        x.rect(802 + Double(g.frame(6, 38)), 199, 3, 1, 0xd8f6f8)
    }

    private func drawKitchenEffects() {
        let g = game, x = main
        if g.house.stoveOn {
            for i in 0..<5 {
                let h = 1 + (g.time * 11 + Double(i) * 1.7).rounded(.down).truncatingRemainder(dividingBy: 3)
                x.rect(433 + Double(i) * 3, 357 - h, 1, h, 0x58b6ff)
            }
            x.rect(436 + Double(g.frame(8, 6)), 355, 1, 1, 0xffd36b)
            x.draw(store["pot\((g.time > g.house.stewReadyAt && g.frame(7, 2) == 1).bit)"], 428, 342)
        }
        if g.house.sinkUntil > g.time {
            x.rect(292, 349, 1, 8, 0xbfe9f8)
            x.rect(291, 356 - Double(g.frame(12, 2)), 3, 1, 0xeafaff)
        }
    }

    /// 點地板後，目的地的四角記號
    private func drawGoal() {
        guard let path = game.path, !path.isEmpty, game.arrival == nil, let p = game.goal else { return }
        let q = 2 + Double(game.frame(6, 2))
        for (a, b) in [(-1.0, -1.0), (1, -1), (-1, 1), (1, 1)] {
            main.rect(p.x + a * (q + 2) - (a > 0 ? 2 : 0), p.y + b * (q + 1) - (b > 0 ? 1 : 0), 2, 1, 0xfff0be, 0.8)
            main.rect(p.x + a * (q + 2) - (a > 0 ? 1 : 0), p.y + b * (q + 1) - (b > 0 ? 1 : 0), 1, 1, 0xfff0be, 0.8)
        }
    }

    // MARK: 大門

    private var doorProgress: Double { min(1, game.exitTime / 0.9) }

    private func drawDoorGap() {
        guard game.exitTime > 0 else { return }
        let w = jsRound(12 * doorProgress)
        main.rect(640 - w, 480, w * 2, 14, 0xfff6dc)
        main.rect(640 - w - 3, 480, 3, 14, 0x8f5d2c)
        main.rect(640 + w, 480, 3, 14, 0x8f5d2c)
    }
    /// 門外的光灑在地板上，不蓋住人物
    private func drawDoorLight() {
        guard game.exitTime > 0 else { return }
        let k = doorProgress
        main.blend = .lighter
        for j in 0..<54 {
            let w = jsRound(24 * k + Double(j) * 0.95)
            main.rect(640 - Double(Int(w) >> 1), 479 - Double(j), w, 1, 0xffe2a0, 0.62 * k * pow(1 - Double(j) / 54, 1.2))
        }
        main.blend = .sourceOver
    }
    /// 可以出門時的指路箭頭：看得到大門就停在門墊上方，看不到就貼著畫面邊緣指方向
    private func drawDoorHint() {
        let g = game, x = main, v = g.viewport
        if g.exitTime > 0 {
            let k = doorProgress, w = jsRound(12 * k)
            x.blend = .screen
            x.rect(640 - w, 480, w * 2, 14, 0xffecbe, 0.85 * k)
            x.alpha = 0.7 * k
            x.draw(Glow.sprite(0xffd890), 592, 436, 96, 96)
            x.alpha = 1; x.blend = .sourceOver
            return
        }
        guard g.save.readyToLeave, g.mode == .play, g.closeUp == nil, abs(g.me.x - 640) >= 14 || g.me.y <= 462 else { return }
        let bob = g.calm ? 0 : sin(g.time * 5) * 2.5, point = v.density / v.zoom
        let ax = clamp(640, v.x + 16, v.x + v.worldWidth - 16), ay = clamp(446, v.y + 72 * point, v.y + v.worldHeight - 100 * point)
        let dx = 640 - ax, dy = 446 - ay
        let turns = dx == 0 && dy == 0 ? 0 : Int(jsRound((atan2(dy, dx) - .pi / 2) / (.pi / 2)))
        x.rotated(at: jsRound(ax), jsRound(ay), quarterTurns: turns) { x.draw(store["arrow"], -7, jsRound(-7 + bob)) }
    }

    // MARK: 陽台的天空

    private func drawBalconySky() {
        let g = game, x = main, v = g.viewport, w = g.skyWeights
        if origin.y > 70 || origin.x > 852 || origin.x + v.worldWidth < 556 { return }
        let left = 560.0, top = 16.0
        x.clipped(to: [Rect(left, top, 288, 48)]) {
            blendSky(x) { x.draw(store["skb\($0)"], left, top) }
            for i in 0..<6 {
                let k = Double(i), cx = left - 44 + (hash01(k, 1) * 340 + g.time * (1.6 + k * 0.5)).truncatingRemainder(dividingBy: 336), cy = top + 1 + (hash01(k, 2) * 13).rounded(.down)
                blendSky(x) { t in x.alpha *= t == 2 ? 0.7 : 0.92; x.draw(store["cld\(t)\(i % 2)"], jsRound(cx), cy) }
            }
            // 鳥：黃昏是一整排，白天只有兩隻
            if w[1] > 0.1 || w[0] > 0.1 {
                x.alpha = max(w[1], w[0])
                let dusk = w[1] > 0.5, c: RGB = dusk ? 0x3a2348 : 0x4a5a70
                for i in 0..<(dusk ? 7 : 2) {
                    let k = Double(abs(i - 3)), bx = jsRound(left - 30 + (g.time * 11 + Double(i - 3) * 8).truncatingRemainder(dividingBy: 350))
                    let by = jsRound(top + 9 + k * 3 + sin(g.time * 0.7 + Double(i)) * 1.5), f = (g.time * 5 + Double(i)).rounded(.down).truncatingRemainder(dividingBy: 2)
                    x.rect(bx - 2, by - f, 2, 1, c); x.rect(bx, by, 1, 1, c); x.rect(bx + 1, by - f, 2, 1, c)
                }
                x.alpha = 1
            }
            // 飛機、閃爍的星星與流星
            if w[2] > 0.1 {
                x.alpha = w[2]
                x.rect(jsRound(left + 300 - (g.time * 7).truncatingRemainder(dividingBy: 330)), top + 7, 1, 1, g.frame(2, 2) == 1 ? 0xff6b5e : 0xffffff)
                for i in 0..<9 where sin(g.time * 2.3 + Double(i) * 4) > 0.2 {
                    x.rect(left + (hash01(Double(i), 7) * 286).rounded(.down), top + 1 + (hash01(Double(i), 8) * 20).rounded(.down), 1, 1, 0xffffff)
                }
                let k = g.time.truncatingRemainder(dividingBy: 16) / 0.7
                if k < 1 { for i in 0..<12 {
                    x.alpha = w[2] * (1 - Double(i) / 12) * (1 - k)
                    x.rect(jsRound(left + 60 + k * 70 - Double(i) * 2), jsRound(top + 3 + k * 18 - Double(i) * 0.5), 2, 1, 0xffffff)
                } }
                x.alpha = 1
            }
            blendSky(x) { x.draw(store["skf\($0)"], left, top) }
            // 會亮會暗的窗
            let n = w[2] + w[1] * 0.7
            if n > 0.1 {
                x.alpha = n
                for i in 0..<22 where hash01(Double(i), (g.time / Double(4 + i % 5)).rounded(.down) + Double(i)) > 0.5 {
                    x.rect(left + 4 + (hash01(Double(i), 21) * 278).rounded(.down), top + 36 + (hash01(Double(i), 22) * 10).rounded(.down), 2, 1, i % 4 != 0 ? 0xffe08a : 0x9fd8ff)
                }
                x.alpha = 1
            }
        }
    }

    // MARK: 對話泡泡

    /// 在畫面外時貼齊邊緣，並用紅點指出方向
    private func drawBubble(_ b: Game.Bubble) {
        let g = game, x = main, v = g.viewport, d = v.density
        let k = max(1, jsRound((v.width < 900 || d > 1.4 ? 18 : 24) * d / 12)), size = 12 * k
        let isMe = if case .me = b.anchor { true } else { false }
        let text = TextSprites.sprite(b.text, size: size, color: isMe ? 0x4a2417 : 0x8a3fa0)
        let w = jsRound(text.advance) + size, h = jsRound(size * 1.6)
        let at = switch b.anchor {
        case .me: Point(g.me.x, g.me.y - 32)
        case .pet: Point(g.pet.x, g.pet.y - 22)
        case .world(let x, let y): Point(x, y)
        }
        let px = (at.x - v.x) * v.zoom, py = (at.y - v.y) * v.zoom, W = v.pixelWidth, H = v.pixelHeight
        let cx = jsRound(clamp(px, w / 2 + 12 * d, W - w / 2 - 12 * d)), cy = jsRound(clamp(py - h / 2 - 6 * k, 110 * d, H * 0.74))
        let away = abs(cx - px) > 4 * d || abs(cy - (py - h / 2 - 6 * k)) > 4 * d
        let left = (cx - w / 2).rounded(.down), top = (cy - h / 2).rounded(.down)
        x.rect(left - 2 * k, top, w + 4 * k, h, 0x4a2417)
        x.rect(left, top - 2 * k, w, h + 4 * k, 0x4a2417)
        x.rect(left, top, w, h, 0xfffbe9)
        if away {
            let a = atan2(py - cy, px - cx), edge = min(w / 2 / max(0.01, abs(cos(a))), h / 2 / max(0.01, abs(sin(a))))
            for i in 0..<4 {
                let q = Double(5 - i) * k, r = edge + Double(4 + i * 2) * k
                x.rect(jsRound(cx + cos(a) * r - q / 2), jsRound(cy + sin(a) * r - q / 2), q, q, 0xe2506a)
            }
        } else {
            x.rect(cx - 3 * k, top + h + 2 * k, 6 * k, 2 * k, 0x4a2417)
            x.rect(cx - k, top + h + 4 * k, 2 * k, 2 * k, 0x4a2417)
            x.rect(cx - 2 * k, top + h, 4 * k, 2 * k, 0xfffbe9)
        }
        x.draw(text.sprite, jsRound(cx - text.advance / 2) - text.inset, jsRound(cy - text.sprite.h / 2))
    }
}

extension Game {
    /// 依三個時段的比重疊圖；body 會收到時段編號
    func blendSky(_ x: Canvas, _ body: (Int) -> Void) {
        var sum = 0.0
        for i in (0..<3).filter({ skyWeights[$0] > 0.004 }).sorted(by: { skyWeights[$0] > skyWeights[$1] }) {
            sum += skyWeights[i]
            x.alpha = skyWeights[i] / sum
            skyIndex = i
            body(i)
        }
        x.alpha = 1
        skyIndex = house.timeOfDay.rawValue
    }

    /// 人造光在這個時段有多明顯
    var lampStrength: Double { skyWeights[2] + 0.78 * skyWeights[1] + 0.12 * skyWeights[0] }
}
