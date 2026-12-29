import AppKit
import Foundation
import Testing
@testable import CatGame

struct GameTests {
    private func newGame() -> Game {
        let g = Game(defaults: nil, sound: GameAudio())
        g.mode = .play
        g.setTimeOfDay(.dusk, immediately: true)
        g.look()
        return g
    }
    private func run(_ g: Game, _ seconds: Double) { for _ in 0..<Int((seconds * 30).rounded()) { g.advance(1.0 / 30) } }

    /// 走到東西旁邊並使用它，就像玩家用滑鼠點它一樣。
    private func walk(_ g: Game, to thing: Thing, sourceLocation: SourceLocation = #_sourceLocation) {
        if g.house.seat != nil { g.getUp() }
        run(g, g.house.lift == nil ? 0 : 2)
        let options = g.targets().filter { $0.thing == thing }.flatMap(\.stands).map { ($0, g.route(to: $0.x, $0.y)) }.filter { $0.1.arrives }
        guard let (stand, route) = options.min(by: { $0.1.points.count < $1.1.points.count }) else { Issue.record("走不到 \(thing)", sourceLocation: sourceLocation); return }
        var arrived = false
        g.arrival = Arrival(facing: stand.facing) { arrived = true; g.use(thing) }
        g.path = route.points.isEmpty ? [Point(stand.x, stand.y)] : route.points
        for _ in 0..<3000 where !arrived { g.advance(1.0 / 30) }
        #expect(arrived, "\(thing) 走了太久", sourceLocation: sourceLocation)
    }

    // MARK: 走路

    @Test("每件物品與躲藏點都走得到")
    func everythingIsReachable() {
        let g = newGame()
        g.house.studyDoorOpen = true
        for p in g.placements { for s in p.stands ?? [] {
            #expect(g.isFree(s.x, s.y), "\(p.thing!) 的站位 (\(s.x), \(s.y)) 站不進去")
            #expect(g.route(to: s.x, s.y).arrives, "走不到 \(p.thing!)")
        } }
        for spot in HidingSpot.all { #expect(spot.stands.contains { g.isFree($0.x, $0.y) && g.route(to: $0.x, $0.y).arrives }, "走不到躲藏點 \(spot.thing)") }
        let closeUpItems = Set(CloseUp.desk.items.map(\.thing) + CloseUp.shelf.items.map(\.thing)), placed = Set(g.placements.compactMap(\.thing))
        for i in Catalog.items { #expect(placed.contains(i.thing) || closeUpItems.contains(i.thing), "\(i.name) 沒有放在任何地方") }
    }

    @Test("書房門關著就進不去，打開才行")
    func studyDoorBlocks() {
        let g = newGame()
        #expect(!g.route(to: 200, 120).arrives)
        walk(g, to: .door)
        #expect(g.house.studyDoorOpen && g.route(to: 200, 120).arrives)
    }

    @Test("按鍵走路不會穿牆或穿過家具")
    func keyboardWalkingStaysInside() {
        let g = newGame()
        g.house.studyDoorOpen = true
        var random = SeededRandom(seed: 7)
        for _ in 0..<400 {
            g.held = [random.pick([Key.w, Key.a, Key.s, Key.d]), random.pick([Key.up, Key.left, Key.leftShift, Key.right])]
            run(g, 0.4)
            #expect(g.isFree(g.me.x, g.me.y))
        }
        #expect(g.me.walked > 500)
    }

    // MARK: 存檔

    @Test("存檔寫入後能原樣讀回")
    func saveRoundTrip() throws {
        let name = "CatGameTests-\(UUID())", defaults = try #require(UserDefaults(suiteName: name))
        defer {
            defaults.removePersistentDomain(forName: name)
            try? FileManager.default.removeItem(at: URL.libraryDirectory.appending(path: "Preferences/\(name).plist"))
        }
        #expect(SaveData.load(from: defaults) == SaveData())
        var s = SaveData()
        s.cat = 5; s.seen = [.door, .tv, .switch]; s.order.reverse(); s.t = 123.5; s.best = 99; s.round = 3; s.tod = .night; s.calls = 8; s.end = 2; s.out = 4; s.hat = true
        s.store(in: defaults)
        #expect(SaveData.load(from: defaults) == s)
        defaults.set(Data("壞掉的存檔".utf8), forKey: "house-walk-1")
        #expect(SaveData.load(from: defaults) == SaveData())
    }

    @Test("超出範圍的存檔會修正成安全的值")
    func saveIsSanitized() throws {
        let json = #"{"cat":99,"seen":["tv","tv","cat","不存在",5],"order":[0,0,1],"t":-3,"best":"x","round":0,"tod":9,"calls":-1,"out":77}"#
        let s = try JSONDecoder().decode(SaveData.self, from: Data(json.utf8))
        #expect(s.cat == 12 && s.order == Array(0..<12) && s.t == 0 && s.best == 0 && s.round == 1 && s.tod == .night && s.calls == 0 && s.out == 4 && !s.hat)
        #expect(s.seen.allSatisfy { Catalog.byThing[$0] != nil } && Set(s.seen).count == s.seen.count)
    }

    // MARK: 流程

    @Test("從找小紫、看完圖鑑、開大門、結局到重玩")
    func fullPlaythrough() {
        let g = newGame()
        g.save.order.shuffle()
        walk(g, to: .door)
        for n in 0..<SaveData.spotCount {
            let spot = g.hidingSpot!
            // 先讓小紫露出來
            for _ in 0..<3 where !g.catIsVisible { walk(g, to: spot.thing == .deskview ? .desk : spot.thing) }
            #expect(g.catIsVisible, "\(spot.thing) 沒有露出小紫")
            walk(g, to: .cat)
            #expect(g.save.cat == n + 1)
        }
        run(g, 7)
        #expect(g.pet.following && g.save.best > 0 && !g.save.readyToLeave)

        // 大門要等圖鑑看完才會開
        walk(g, to: .maindoor)
        #expect(g.mode == .play)
        for i in Catalog.items where !g.save.seen.contains(i.thing) {
            if CloseUp.desk.rect(of: i.thing) != nil || CloseUp.shelf.rect(of: i.thing) != nil {
                g.openCloseUp(CloseUp.desk.rect(of: i.thing) != nil ? .desk : .shelf)
                g.use(i.thing)
            } else { walk(g, to: i.thing) }
            // 睡覺要等天亮；倒茶、沖咖啡、裝水約一秒後會停下來舉起杯子
            run(g, i.thing == .bed ? 3 : [.table, .coffee, .water].contains(i.thing) ? 1.3 : 0.2)
            g.exitCloseUp()
            #expect(g.save.seen.contains(i.thing), "\(i.name) 沒有收進圖鑑")
        }
        #expect(g.save.readyToLeave)
        #expect(hypot(g.pet.x - g.me.x, g.pet.y - g.me.y) < 80, "小紫應該跟在身邊")

        g.walkToDoor()
        for _ in 0..<3000 where g.path != nil { g.advance(1.0 / 30) }
        #expect(g.target?.thing == .maindoor)
        g.keyDown(Key.e, isRepeat: false, isText: true)
        #expect(g.mode == .exit)
        run(g, 3)
        #expect(g.mode == .ending)
        run(g, 54)
        #expect(g.mode == .title && g.save.end == 1 && g.save.cat == 0 && g.save.seen.isEmpty && g.save.best > 0)
        #expect(!g.pet.following && g.save.order.sorted() == Array(0..<SaveData.spotCount))
        g.start()
        run(g, 1)
        #expect(g.mode == .play)
    }

    @Test("特寫、打字、彈琴與圖鑑的按鍵")
    func keyboard() {
        let g = newGame()
        g.sitAtDesk()
        #expect(g.closeUp == .desk && g.typing)
        let typed = g.house.typedCount
        g.keyDown(5, isRepeat: false, isText: true)
        #expect(g.house.typedCount > typed)
        g.keyDown(Key.escape, isRepeat: false, isText: false)
        #expect(g.closeUp == nil && g.house.seat == nil)

        g.openCloseUp(.piano)
        for n in Piano.song { g.keyDown(Key.piano.first { $0.value == n }!.key, isRepeat: false, isText: true) }
        run(g, 1)
        #expect(g.ui.message.contains("小星星"))
        g.exitCloseUp()

        g.openCloseUp(.desk)
        g.keyDown(Key.down, isRepeat: false, isText: false)
        #expect(g.selection != .screen)
        g.exitCloseUp()

        g.keyDown(Key.b, isRepeat: false, isText: true)
        #expect(g.ui.bookOpen)
        g.keyDown(Key.escape, isRepeat: false, isText: false)
        #expect(!g.ui.bookOpen)
        g.keyDown(Key.q, isRepeat: false, isText: true)
        #expect(g.save.calls == 1)
        g.keyDown(Key.t, isRepeat: false, isText: true)
        #expect(g.house.timeOfDay == .night)
    }

    @Test("望遠鏡能找到九樣東西")
    func scope() {
        let g = newGame()
        g.openCloseUp(.scope)
        for t in TimeOfDay.allCases {
            g.setTimeOfDay(t, immediately: true)
            for s in Scope.sights[t.rawValue] { (g.scope.x, g.scope.y) = (s.x, s.y); run(g, 0.1) }
        }
        #expect(g.scope.seen.count == 9)
    }

    @Test("滑鼠點地板會走過去，點物品會使用")
    func mouse() {
        let g = newGame()
        func click(_ x: Double, _ y: Double) { let p = g.viewport.screen(x, y); g.pointerDown(p.x, p.y); g.pointerUp(p.x, p.y) }
        SceneRenderer(game: g).record() // 更新鏡頭位置
        click(600, 440)
        for _ in 0..<600 where g.path != nil { g.advance(1.0 / 30) }
        #expect(hypot(g.me.x - 600, g.me.y - 444) < 12)
        SceneRenderer(game: g).record()
        click(696, 395)
        for _ in 0..<600 where g.path != nil { g.advance(1.0 / 30) }
        #expect(g.house.shoeCabinetOpen && g.save.seen.contains(.shoe))
    }

    @Test("每個躲藏點打開後都看得到小紫", arguments: 0..<12)
    func catIsVisibleInEverySpot(_ index: Int) throws {
        let g = newGame(), spot = HidingSpot.all[index], p = spot.position ?? Point(478, 92)
        g.viewport = Viewport(width: 640, height: 480, density: 1)
        g.house.shoeCabinetOpen = true; g.house.fridgeOpen = true; g.house.drawersOpen = true; g.house.showerCurtainOpen = true
        g.house.deskRaised = true; g.house.dryBoxOpen = true; g.house.washer = .open
        (g.house.curtainStage, g.house.curtainWidth) = (1, 8)
        // 站遠一點，不要擋到小紫
        (g.me.x, g.me.y) = (p.x + 60, p.y + 60)
        g.target = nil
        let renderer = try FrameRenderer(game: g)
        g.save.order = [index] + (0..<HidingSpot.all.count).filter { $0 != index }
        let with = try #require(renderer.snapshot())
        g.save.cat = SaveData.spotCount
        let without = try #require(renderer.snapshot())
        let changed = stride(from: 0, to: with.data.count, by: 4).filter { with.data[$0..<$0 + 3] != without.data[$0..<$0 + 3] }.count
        #expect(Double(changed) / pow(g.viewport.zoom, 2) > 40, "\(spot.thing) 只看得到 \(changed) 個像素")
    }

    @Test("走向小紫途中按 E，只算找到一次")
    func foundOnce() {
        let g = newGame()
        // 固定躲在書房窗簾後面，並先拉開窗簾
        g.save.order = [3, 0, 1, 2, 4, 5, 6, 7, 8, 9, 10, 11]
        (g.house.curtainStage, g.house.curtainWidth) = (1, 8)
        g.path = [Point(g.me.x, g.me.y + 1)]
        g.arrival = Arrival(facing: .up, thing: .cat) { g.use(.cat) }
        g.target = g.targets().first { $0.thing == .cat }
        #expect(g.target != nil)
        g.keyDown(Key.e, isRepeat: false, isText: true)
        run(g, 1)
        #expect(g.save.cat == 1 && g.arrival == nil)
    }

    @Test("看完最後一件就出門，結局中不會再冒出提示")
    func leaveRightAway() {
        let g = newGame()
        g.save.cat = 12
        g.save.seen = Catalog.items.map(\.thing).filter { $0 != .maindoor }
        g.use(.maindoor)
        g.beginEnding()
        g.ui.messageVisible = false
        run(g, 6)
        #expect(!g.ui.messageVisible)
    }

    @Test("放開 Command 或兩個 Shift 後，按鍵不會卡住")
    func modifierKeys() throws {
        let g = newGame(), view = GameNSView(game: g)
        func flags(_ code: UInt16, _ f: NSEvent.ModifierFlags) throws {
            view.flagsChanged(with: try #require(NSEvent.keyEvent(with: .flagsChanged, location: .zero, modifierFlags: f, timestamp: 0, windowNumber: 0, context: nil, characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: code)))
        }
        try flags(Key.leftShift, .shift)
        #expect(g.held == [Key.leftShift])
        try flags(Key.rightShift, .shift)
        try flags(Key.leftShift, .shift)
        try flags(Key.rightShift, [])
        #expect(g.held.isEmpty)
        g.keyDown(Key.d, isRepeat: false, isText: true)
        #expect(g.held == [Key.d])
        try flags(55, .command)
        #expect(g.held.isEmpty)
    }

    @Test("再玩一局與全部重來")
    func restart() {
        let g = newGame()
        g.save.cat = 12; g.save.seen = [.tv]; g.save.end = 3; g.petJoin()
        g.newRound()
        #expect(g.save.cat == 0 && g.save.round == 2 && g.save.seen == [.tv] && !g.pet.following)
        g.resetAll()
        #expect(g.ui.resetArmed && g.save.seen == [.tv])
        g.resetAll()
        #expect(g.save.seen.isEmpty && g.save.round == 1 && g.save.end == 3)
    }
}
