import Foundation

/// 可以互動的目標
struct Target {
    let thing: Thing
    let stands: [Stand]
    let hit: Rect
    let z: Double
    var placement: Placement?
    /// 躲著的小紫、或跟在身邊的小紫
    var isCat = false, isPet = false
}

extension Game {
    // MARK: 小紫躲在哪裡

    var hidingSpot: HidingSpot? { save.allCatsFound ? nil : HidingSpot.all[save.order[save.cat]] }
    var catIsVisible: Bool { hidingSpot.map { $0.isRevealed?(house) ?? true } ?? false }
    func catIsHiding(at thing: Thing) -> Bool { hidingSpot?.thing == thing }
    var catRoom: RoomID {
        guard let s = hidingSpot?.stands.first else { return room }
        return House.room(at: s.x, s.y)
    }

    // MARK: 目標

    func targets() -> [Target] {
        var list: [Target] = []
        for p in placements {
            guard let thing = p.thing, let stands = p.stands else { continue }
            if p.isRobot {
                let (x, y) = (robot.x, robot.y)
                list.append(Target(thing: thing, stands: [Stand(x, y + 12, .up), Stand(x - 16, y, .right), Stand(x + 16, y, .left), Stand(x, y - 10, .down)],
                                   hit: Rect(x - 10, y - 13, 20, 15), z: y))
                continue
            }
            let s = p.sprite(self)
            // 書房門有開、關兩種擺設，瑜珈墊鋪開後才有地上那一張
            if s == nil, thing == .door || thing == .mat { continue }
            let hit = p.hit ?? Rect(p.x, p.base - (s?.h ?? 0) + 1, s?.w ?? 0, s?.h ?? 0)
            list.append(Target(thing: thing, stands: stands, hit: hit, z: p.hitZ, placement: p))
        }
        if catIsVisible, let s = hidingSpot {
            let hit = s.position.map { Rect($0.x - 1, $0.y, 22, s.visibleHeight ?? 20) } ?? Rect(478, 92, 24, 20)
            list.append(Target(thing: .cat, stands: s.stands, hit: hit, z: 950, isCat: true))
        }
        if pet.following, pet.jump == nil {
            list.append(Target(thing: .cat, stands: [Stand(pet.x - 16, pet.y, .right), Stand(pet.x + 16, pet.y, .left), Stand(pet.x, pet.y + 14, .up), Stand(pet.x, pet.y - 14, .down)],
                               hit: Rect(pet.x - 10, pet.y - 19, 20, 19), z: 940, isPet: true))
        }
        return list
    }

    /// 站在附近時按 E 會用到的東西
    func nearestTarget() -> Target? {
        var best: Target?, score = 21.0
        for t in targets() {
            for a in t.stands where !t.isPet || a.facing == me.facing {
                let d = hypot(me.x - a.x, (me.y - a.y) * 1.1) + (a.facing == me.facing ? 0 : 7) - (t.isCat ? 6 : 0) + (t.isPet ? 5 : 0)
                if d < score { score = d; best = t }
            }
        }
        return best
    }

    func name(of thing: Thing) -> String {
        switch thing {
        case .cat: hidingSpot?.name ?? "小紫"
        case .deskview: "書桌"
        case .shelf: "原木層架"
        default: Catalog.byThing[thing]?.name ?? ""
        }
    }

    /// 鏡頭跟著主角；標題畫面則慢慢繞著家裡看。回傳還沒對齊像素的左上角。
    @discardableResult func moveCamera() -> Point {
        let z = viewport.zoom
        var cx = me.x, cy = me.y - 24
        if mode == .title {
            let p = calm ? 0.4 : time * 0.05
            cx = 430 + cos(p) * 230
            cy = 200 + sin(p * 1.7) * 70 + viewport.worldHeight * 0.12
        }
        func limit(_ c: Double, _ size: Double, _ total: Double, _ pad: Double) -> Double { size >= total + pad * 2 ? total / 2 : clamp(c, size / 2 - pad, total - size / 2 + pad) }
        let x = limit(cx, viewport.worldWidth, House.width, 24) - viewport.worldWidth / 2
        let y = limit(cy, viewport.worldHeight, House.height, 84) - viewport.worldHeight / 2
        viewport.x = jsRound(x * z) / z
        viewport.y = jsRound(y * z) / z
        return Point(x.rounded(.down), y.rounded(.down))
    }

    /// 浮在目標上方的「E 互動」標籤
    func updateTag() {
        guard let t = target, mode == .play, closeUp == nil, !ui.bookOpen, path == nil else {
            if ui.tag != nil { ui.tag = nil }
            return
        }
        let mid = t.hit.x + t.hit.w / 2, top = max(t.hit.y, me.y - 70)
        let y = top > me.y - 34 && top < me.y + 4 && abs(mid - me.x) < 50 ? me.y - 34 : top
        let p = viewport.screen(mid, y)
        let tag = Interface.Tag(name: name(of: t.thing), action: actionLabel(t.thing), x: p.x, y: p.y - 10)
        if ui.tag != tag { ui.tag = tag }
    }
}

/// 畫面大小、放大倍率與鏡頭位置。
struct Viewport {
    /// 視窗大小（點）與每點像素數
    var width = 1280.0, height = 800.0, density = 1.0
    /// 鏡頭左上角（世界座標）
    var x = 0.0, y = 0.0

    var pixelWidth: Double { jsRound(width * density) }
    var pixelHeight: Double { jsRound(height * density) }
    /// 一個點陣像素放大成幾個螢幕像素，固定為整數
    var zoom: Double {
        let z = max(2, jsRound((pixelWidth * pixelHeight).squareRoot() / 300))
        return pixelWidth / z < 196 ? max(1, (pixelWidth / 196).rounded(.down)) : z
    }
    /// 看得到的世界範圍
    var worldWidth: Double { pixelWidth / zoom }
    var worldHeight: Double { pixelHeight / zoom }

    func world(_ px: Double, _ py: Double) -> Point { Point(px * density / zoom + x, py * density / zoom + y) }
    func screen(_ wx: Double, _ wy: Double) -> Point { Point((wx - x) * zoom / density, (wy - y) * zoom / density) }
}
