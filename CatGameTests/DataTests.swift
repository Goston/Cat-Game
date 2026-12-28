import Foundation
import Testing
@testable import CatGame

/// 資料表要和網頁版匯出的 world.json 一致。
struct DataTests {
    let world: [String: Any]
    init() throws { world = try JSONSerialization.jsonObject(with: Data(contentsOf: SceneFixture.resource("world", "json"))) as! [String: Any] }

    private func list(_ key: String) -> [[String: Any]] { world[key] as! [[String: Any]] }
    private func number(_ v: Any?) -> Double? { (v as? NSNumber)?.doubleValue }
    private func rect(_ v: Any?) -> Rect? { (v as? [NSNumber]).map { Rect($0[0].doubleValue, $0[1].doubleValue, $0[2].doubleValue, $0[3].doubleValue) } }
    private func stands(_ v: Any?) -> [String]? {
        (v as? [[Any]])?.map { "\((($0[0]) as! NSNumber).doubleValue),\((($0[1]) as! NSNumber).doubleValue),\($0[2])" }
    }
    private func describe(_ s: [Stand]?) -> [String]? { s?.map { "\($0.x),\($0.y),\($0.facing.rawValue.prefix(1))" } }

    @Test("99 件圖鑑物品的順序、名稱與說明")
    func catalog() {
        let items = list("items")
        #expect(items.count == 99 && Catalog.items.count == 99)
        for (a, b) in zip(Catalog.items, items) {
            #expect(a.thing.rawValue == b["id"] as? String && a.room.rawValue == b["r"] as? String && a.name == b["n"] as? String && a.text == b["t"] as? String)
        }
    }

    @Test("擺設的位置、遮擋、碰撞與站位")
    func placements() {
        let expected = list("obj"), actual = Placement.all()
        #expect(actual.count == expected.count)
        for (a, b) in zip(actual, expected) {
            #expect(a.thing?.rawValue == b["id"] as? String)
            #expect(a.x == number(b["x"]) && a.base == number(b["b"]) && a.z == number(b["z"]) && a.hitZ == number(b["hz"]) ?? a.z, "\(b)")
            #expect(a.solid == rect(b["sol"]) && a.hit == rect(b["hit"]), "\(b)")
            #expect(describe(a.stands) == stands(b["at"]), "\(b)")
            #expect(a.sway == number(b["pl"]) ?? 0 && a.followsSky == (b["sky"] != nil) && a.isRobot == (b["bot"] != nil))
        }
        let game = Game(defaults: nil, sound: GameAudio())
        #expect(game.solids == (world["solid"] as! [Any]).map { rect($0)! })
    }

    @Test("12 個躲藏點")
    func hidingSpots() {
        let expected = list("spots")
        #expect(HidingSpot.all.count == SaveData.spotCount && expected.count == SaveData.spotCount)
        for (a, b) in zip(HidingSpot.all, expected) {
            #expect(a.thing.rawValue == b["k"] as? String && a.clue == b["c"] as? String && a.found == b["f"] as? String)
            #expect(a.name == b["n"] as? String && a.action == b["a"] as? String && a.z == number(b["z"]) && a.visibleHeight == number(b["h"]))
            #expect(describe(a.stands) == stands(b["at"]) && (a.isRevealed != nil) == (b["need"] is String))
            #expect(a.position == (b["p"] as? [NSNumber]).map { Point($0[0].doubleValue, $0[1].doubleValue) })
        }
    }

    @Test("房屋平面每一格")
    func grid() {
        let rows = world["grid"] as! [[String]]
        for (y, row) in rows.enumerated() {
            for (x, c) in row.enumerated() {
                let expected: House.Cell = switch c { case "|": .wall; case "+": .doorway; case "#", " ": .outside; default: .floor(RoomID(rawValue: c)!) }
                #expect(House.grid[y][x] == expected, "(\(x), \(y))")
            }
        }
    }

    @Test("特寫、望遠鏡、琴譜與螢幕上的程式碼")
    func closeUps() {
        let close = world["close"] as! [String: [String: Any]]
        for (k, name) in [(CloseUp.desk, "desk"), (.shelf, "shelf")] {
            #expect(k.items.count == close[name]!.count)
            for i in k.items { #expect(i.rect == rect(close[name]![i.thing.rawValue])) }
        }
        let see = world["see"] as! [[[String: Any]]]
        for (a, b) in zip(Scope.sights.joined(), see.joined()) { #expect(a.x == number(b["x"]) && a.y == number(b["y"]) && a.text == b["t"] as? String) }
        #expect(Piano.song == world["song"] as? [Int])
        #expect(StudyCode.text == world["code"] as? String)
    }

    @Test("每種狀態用到的素材都存在")
    func sprites() {
        let g = Game(defaults: nil, sound: GameAudio())
        func check() { for p in g.placements { if let n = p.spriteName(g) { #expect(SpriteStore.shared.has(n), "\(n)") } } }
        for t in TimeOfDay.allCases {
            g.house.timeOfDay = t
            g.skyIndex = t.rawValue
            for on in [false, true] {
                g.house.deskRaised = on; g.house.screenBarOn = on; g.house.deskFanOn = on; g.house.cabinetOpen = on; g.house.drawersOpen = on; g.house.dryBoxOpen = on; g.house.studyDoorOpen = on
                g.house.breakerOpen = on; g.house.wardrobeOpen = on; g.house.bedLampOn = on; g.house.bedCurtainClosed = on; g.house.livingCurtainClosed = on; g.house.vinylPlaying = on; g.house.acOn = on
                g.house.floorLampOn = on; g.house.hatOn = on; g.house.shoeCabinetOpen = on; g.house.tubFilled = on; g.house.showerCurtainOpen = on; g.house.fridgeOpen = on; g.house.stoveOn = on
                g.house.pendantOn = on; g.house.matUnrolled = on; g.lights[.hall] = on ? 1 : 0; g.house.seat = on ? .bed : nil
                for k in 0..<4 {
                    g.house.tvChannel = k; g.house.screenPage = k % 3; g.house.washer = [.closed, .open, .running][k % 3]; g.house.fanSpeed = on ? 1 : 0
                    g.house.fanAngle = Double(k); g.house.fanSwing = Double(k) * 1.6
                    for i in 0..<8 { g.time = Double(i) * 0.13; check() }
                }
            }
        }
        for w in 8...33 { g.house.curtainWidth = w; check() }
        for outfit in Outfit.names.indices { for hat in [false, true] {
            g.house.outfit = outfit; g.house.hatOn = hat
            for d in [Facing.up, .down, .left, .right] { for step in 0..<3 { for blink in [false, true] { _ = g.person(d, step, blink: blink) } }; _ = g.person(d, 0, sitting: true); _ = g.person(d, 0, sitting: true, blink: true) }
            _ = g.person(.down, 0, armsUp: true)
        } }
    }
}
