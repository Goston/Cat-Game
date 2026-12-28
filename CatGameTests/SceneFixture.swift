import Foundation
@testable import CatGame

/// 把網頁版匯出時用的場景設定（scenes.json）套用到原生版。
struct SceneFixture {
    private let json: [String: Any]

    /// 全部場景的名稱
    nonisolated static let names: [String] = load().map { $0["name"] as! String }
    init(_ name: String) { json = Self.load().first { $0["name"] as? String == name }! }

    private nonisolated static func load() -> [[String: Any]] {
        try! JSONSerialization.jsonObject(with: Data(contentsOf: resource("scenes", "json"))) as! [[String: Any]]
    }
    nonisolated static func resource(_ name: String, _ ext: String) -> URL { Bundle(for: BundleToken.self).url(forResource: name, withExtension: ext)! }
    private nonisolated final class BundleToken {}

    private func number(_ d: [String: Any], _ k: String) -> Double? { (d[k] as? NSNumber)?.doubleValue }
    private func facing(_ s: Any?) -> Facing { ["u": .up, "d": .down, "l": .left, "r": .right][s as? String ?? "u"]! }

    func makeGame() -> Game {
        let g = Game(defaults: nil, sound: GameAudio())
        g.viewport = Viewport(width: number(json, "w") ?? 1280, height: number(json, "h") ?? 800, density: number(json, "dpr") ?? 1)
        let tod = Int(number(json, "tod") ?? 1)
        apply(json["st"] as? [String: Any] ?? [:], to: &g.house)
        g.house.timeOfDay = TimeOfDay(rawValue: tod)!
        g.house.clockStart = Date()
        for (k, v) in json["lit"] as? [String: NSNumber] ?? [:] { g.lights[RoomID(rawValue: k)!] = v.doubleValue }
        g.lightLevel = g.lights
        g.skyWeights = (json["tw"] as? [NSNumber])?.map(\.doubleValue) ?? (0..<3).map { $0 == tod ? 1 : 0 }
        g.skyIndex = tod
        if let me = json["me"] as? [String: Any] {
            (g.me.x, g.me.y, g.me.facing, g.me.step) = (number(me, "x")!, number(me, "y")!, facing(me["d"]), Int(number(me, "f") ?? 0))
        }
        if let p = json["pet"] as? [String: Any] {
            g.pet.following = true
            (g.pet.x, g.pet.y, g.pet.facing) = (number(p, "x")!, number(p, "y")!, facing(p["d"]))
            g.pet.moving = p["mv"] as? Bool ?? false
            g.pet.walked = number(p, "w") ?? 0
            if p["perch"] != nil { g.pet.perch = .of(.sofa) }
        }
        if let s = json["save"] as? [String: Any] {
            g.save.cat = Int(number(s, "cat") ?? 0)
            if let o = s["order"] as? [Int] { g.save.order = o }
        }
        if json["allSeen"] != nil { g.save.seen = Catalog.items.map(\.thing) }
        g.mode = json["mode"] as? String == "title" ? .title : json["mode"] as? String == "exit" ? .exit : .play
        g.time = number(json, "time") ?? 10
        g.exitTime = number(json, "exT") ?? 0
        g.room = House.room(at: g.me.x, g.me.y)
        for p in json["parts"] as? [[String: Any]] ?? [] {
            g.particles.append(Game.Particle(kind: .init(rawValue: p["k"] as! String)!, x: number(p, "x")!, y: number(p, "y")!, vx: 0, vy: 0, life: number(p, "l")!, age: number(p, "t")!))
        }
        if json["near"] != nil { g.target = g.nearestTarget() }
        if let s = json["scope"] as? [NSNumber] { (g.scope.x, g.scope.y) = (s[0].doubleValue, s[1].doubleValue) }
        if let k = json["close"] as? String {
            g.openCloseUp(["desk": .desk, "shelf": .shelf, "piano": .piano, "scope": .scope][k]!)
            if let sel = json["sel"] as? String { g.selection = Thing(rawValue: sel) }
        }
        if let t = number(json, "ending") {
            g.beginEnding()
            for _ in 0..<Int((t / 0.05).rounded()) { g.time += 0.05; g.step(0.05) }
        } else { g.updateExposure(100) }
        return g
    }

    private func apply(_ s: [String: Any], to h: inout HouseState) {
        for (k, any) in s {
            let v = (any as? NSNumber)?.doubleValue ?? 0, on = v != 0
            switch k {
            case "cur": h.curtainStage = Int(v)
            case "curW": h.curtainWidth = Int(v)
            case "desk": h.deskRaised = on
            case "page": h.screenPage = Int(v)
            case "typed": h.typedCount = Int(v)
            case "bar": h.screenBarOn = on
            case "mini": h.deskFanOn = on
            case "fan": h.fanMode = Int(v)
            case "fanA": h.fanAngle = v
            case "fanV": h.fanSpeed = v
            case "osc": h.fanSwing = v
            case "up": h.cabinetOpen = on
            case "lo": h.drawersOpen = on
            case "dry": h.dryBoxOpen = on
            case "mat": h.matUnrolled = on
            case "lamp": h.bedLampOn = on
            case "robe": h.wardrobeOpen = on
            case "tv": h.tvChannel = Int(v)
            case "ac": h.acOn = on
            case "vinyl": h.vinylPlaying = on
            case "flamp": h.floorLampOn = on
            case "wash": h.washer = [.closed, .open, .running][Int(v)]
            case "tub": h.tubFilled = on
            case "show": h.showerCurtainOpen = on
            case "fr": h.fridgeOpen = on
            case "fire": h.stoveOn = on
            case "mw": h.microwaveUntil = v
            case "shoe": h.shoeCabinetOpen = on
            case "brk": h.breakerOpen = on
            case "bot": h.robotOut = on
            case "cook": h.stewReadyAt = v
            case "sink": h.sinkUntil = v
            case "hat": h.hatOn = on
            case "out": h.outfit = Int(v)
            case "sit": h.seat = ["sofa": .sofa, "tub": .tub, "bed": .bed, "bean": .bean, "desk": .desk][any as! String]!
            case "lift":
                let l = any as! [String: Any]
                h.lift = .init(icon: l["k"] as! String, start: (l["s"] as! NSNumber).doubleValue, end: (l["e"] as! NSNumber).doubleValue)
            default: fatalError("場景設定裡有不認得的狀態 \(k)")
            }
        }
    }
}
