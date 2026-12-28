import Foundation

/// 找小紫、坐下、睡覺、切換時段，以及按鍵與滑鼠。
extension Game {
    // MARK: 開始

    func start() {
        guard mode == .title, ui.fadeOpacity == 0 else { return }
        sound.start()
        ui.fadeOpacity = 1
        after(calm ? 0.05 : 0.48) { [unowned self] in
            setTimeOfDay(save.tod, immediately: true)
            mode = .play
            ui.screen = .play
            ui.fadeOpacity = 0
            look()
            refreshProgress()
            if save.allCatsFound { petJoin() }
            after(0.5) { [unowned self] in
                say(save.readyToLeave ? "歡迎回來。小紫和圖鑑都找齊了，打開大門，就能一起出門看結局。"
                    : save.allCatsFound ? "歡迎回來。小紫在門口等你，看到你就跟上來了。"
                    : save.cat > 0 ? "歡迎回來。小紫還躲在家裡某個地方。"
                    : "到家了。小紫不在架子上，一定又躲起來了。找不到就按 Q 叫牠一聲。")
            }
        }
    }

    // MARK: 找小紫

    func foundCat() {
        guard let spot = hidingSpot else { return strokePet() }
        sound.meow()
        let p = spot.position ?? Point(478, 92), last = save.cat == SaveData.spotCount - 1
        hop = Hop(x: p.x + 10, y: p.y + 18, last: last)
        save.cat += 1
        if last { save.best = save.best > 0 ? min(save.best, save.t) : save.t }
        keep()
        sound.pop()
        for i in 0..<6 { emit(i % 2 == 1 ? .heart : .star, p.x + 10 + (Double(i) - 2.5) * 5, p.y + 6) }
        refreshProgress()
        say(spot.found + (last ? "全被你找到了！從現在開始，我要跟著你走。" : save.round > 1 ? "" : "換下一個地方！"))
        guard last else { return }
        after(0.9) { [unowned self] in
            sound.chime()
            guard save.allCatsFound else { return }
            banner("全部找到了！")
            petJoin()
            after(5.2) { [unowned self] in
                guard mode == .play, save.allCatsFound else { return }
                save.readyToLeave ? tellReady() : say("\(save.missing())。全部看完，就能打開大門出去，看結局。")
            }
            let colors: [RGB] = [0xe2506a, 0xffd84a, 0x57a94f, 0x6293d2, 0xb99ae0, 0xffffff]
            for _ in 0..<70 { confetti.append(Confetti(x: .random(in: 0..<1), y: .random(in: -0.6..<0), speed: .random(in: 0.16..<0.36), phase: .random(in: 0..<6), color: colors.randomElement()!)) }
        }
    }

    func callCat() {
        guard mode == .play, closeUp == nil, !ui.bookOpen, time >= nextCallTime else { return }
        sound.start()
        nextCallTime = time + 1.8
        save.calls += 1
        bubbles.append(Bubble(anchor: .me, text: "小紫～", expires: time + 0.9))
        sound.tone(500, 640, 0.16, 0.1, .triangle)
        sound.tone(640, 480, 0.22, 0.1, .triangle, delay: 0.16)
        after(0.7) { [unowned self] in
            guard let spot = hidingSpot else {
                if save.readyToLeave { say("小紫看著玄關的大門，好像很想出門。打開大門就能看結局。") }
                if pet.following, pet.jump == nil, pet.perch == nil { petJumpNearMe() }
                sound.meow(0.8)
                bubbles.append(Bubble(anchor: .pet, text: "喵！", expires: time + 1.3))
                emit(.heart, pet.x, pet.y - 22)
                return
            }
            let where_ = catRoom, same = where_ == room, p = spot.position ?? Point(474, 86)
            sound.meow(same ? 1 : 0.3)
            bubbles.append(Bubble(anchor: .world(p.x + 10, p.y - 2), text: same ? "喵！" : "喵…", expires: time + 1.7))
            if same {
                shake(spot.thing)
                if save.round == 1 { say("「\(spot.clue)」") }
            } else { say("遠遠的，\(where_.name)那邊傳來一聲喵。") }
        }
    }

    /// 同一本圖鑑，重新躲一輪
    func newRound() {
        save.order.shuffle()
        save.cat = 0; save.t = 0; save.round += 1
        petLeave()
        house.closeHidingPlaces()
        keep()
        refreshProgress()
        banner("第 \(save.round) 局")
        say("小紫一溜煙跑去躲好了，順序也換過了。叫牠一聲，聽聽看在哪裡。")
    }

    /// 全部重新開始（要按兩次）
    func resetAll() {
        guard ui.resetArmed else {
            ui.resetArmed = true
            after(3) { [unowned self] in ui.resetArmed = false }
            return
        }
        ui.resetArmed = false
        let kept = save
        save = SaveData()
        (save.tod, save.out, save.hat, save.end) = (kept.tod, kept.out, kept.hat, kept.end)
        petLeave()
        house.closeHidingPlaces()
        keep()
        refreshProgress()
        openBook(false)
        say("小紫又躲起來了。")
    }

    // MARK: 動作

    /// 把東西舉起來給大家看
    func lift(_ icon: String) {
        house.lift = HouseState.Lift(icon: icon, start: time, end: time + 1.7)
        path = nil
        me.facing = .down
        sound.tone(660, 660, 0.09, 0.14, .triangle)
        sound.tone(990, 990, 0.2, 0.14, .triangle, delay: 0.09)
    }

    func sit(_ seat: Seat) {
        switch seat {
        case .sofa: (me.x, me.y, me.facing) = (607, 264, .up)
        case .tub: (me.x, me.y, me.facing) = (52, 277, .down)
        case .desk: (me.x, me.y, me.facing) = (107, 106, .up)
        case .bean, .bed: (me.x, me.y, me.facing) = (358, 156, .down)
        }
        house.seat = seat
        path = nil
    }

    func getUp() {
        guard let seat = house.seat, seat != .bed else { return }
        house.seat = nil
        switch seat {
        case .sofa: (me.x, me.y) = (623, 254)
        case .tub:
            house.wetUntil = time + 11
            house.tubFilled = false
            sound.water(1.4, 0.12)
            (me.x, me.y) = (66, 295)
        case .bean: (me.x, me.y) = (359, 171)
        case .desk, .bed: (me.x, me.y) = (107, 119)
        }
    }

    func sitAtDesk() {
        sit(.desk)
        house.screenPage = 1
        house.typedCount = max(2, house.typedCount)
        openCloseUp(.desk, typing: true)
        say("按任意字母鍵寫程式，按 Esc 站起來。")
    }

    func sleep() {
        guard mode == .play else { return }
        mode = .sleep
        house.seat = .bed
        path = nil
        burst(3, every: 0.5) { [unowned self] _ in emit(.zz, 486, 70) }
        after(1.3) { [unowned self] in ui.fadeOpacity = 1 }
        after(2.3) { [unowned self] in
            setTimeOfDay(house.timeOfDay.next, immediately: true)
            switch house.timeOfDay {
            case .day:
                for r in RoomID.allCases { lights[r] = 0 }
                house.bedLampOn = false; house.floorLampOn = false; house.pendantOn = false
            case .dusk: break
            case .night:
                lights[.study] = 1; lights[.hall] = 1; lights[.entry] = 1; lights[.bed] = 0
                house.pendantOn = true
            }
            lightLevel = lights
            house.seat = nil
            (me.x, me.y, me.facing) = (446, 112, .left)
            mode = .play
            ui.fadeOpacity = 0
            sound.chime()
            if !save.seen.contains(.bed) { discover(.bed) }
            say(["早安。陽光從窗戶灑進來，睡得好飽。", "睡了一個長長的午覺，天色已經變成橘色了。", "再張開眼睛，天已經黑了。"][house.timeOfDay.rawValue])
        }
    }

    func setTimeOfDay(_ t: TimeOfDay, immediately: Bool = false) {
        guard t != house.timeOfDay || immediately else { return }
        house.timeOfDay = t
        house.clockStart = Date()
        if immediately { skyWeights = (0..<3).map { $0 == t.rawValue ? 1 : 0 } }
        if mode != .title {
            save.tod = t
            keep()
            if !immediately {
                sound.tone([660, 520, 390][t.rawValue], [990, 390, 260][t.rawValue], 0.5, 0.09)
                banner(t.name)
            }
        }
        ui.timeOfDay = t
    }

    func openBook(_ open: Bool) {
        ui.bookOpen = open
        held.removeAll()
        if open { ui.bookTab = room; refreshProgress() }
    }

    func toggleSound() { sound.start(); sound.toggleMute(); ui.soundOn = sound.isOn }

    // MARK: 粒子

    func emit(_ kind: ParticleKind, _ x: Double, _ y: Double) {
        particles.append(Particle(kind: kind, x: x, y: y, vx: .random(in: -7..<7), vy: kind == .drop ? 10 : -18,
                                  gravity: kind == .drop ? 90 : 0, life: kind == .puff ? 1.6 : kind == .dust ? 0.5 : 1.2))
    }
    func puff(_ x: Double, _ y: Double, _ n: Int) { burst(n, every: 0.22) { [unowned self] _ in emit(.puff, x + .random(in: -2..<2), y) } }
    func drops(_ x: Double, _ y: Double) { burst(12, every: 0.06) { [unowned self] _ in emit(.drop, x + .random(in: -15..<15), y) } }
    func sparkle() { emit(.star, me.x, me.y - 34) }
    func shake(_ thing: Thing) {
        shakeUntil[thing] = time + 0.5
        for p in placements where p.thing == thing && p.sway > 0 { p.swayUntil = time + 0.8 }
    }

    // MARK: 鍵盤

    /// 按下按鍵。回傳 false 表示遊戲沒有用到這個鍵。
    @discardableResult
    func keyDown(_ code: UInt16, isRepeat: Bool, isText: Bool) -> Bool {
        if mode == .ending, code == Key.escape { backToTitle(); return true }
        if mode == .title, Key.confirm.contains(code), !isRepeat { start(); return true }
        guard mode == .play else { return false }
        if ui.bookOpen {
            if code == Key.escape || code == Key.b { openBook(false) }
            return true
        }
        if closeUp != nil { return closeUpKeyDown(code, isRepeat: isRepeat, isText: isText) }
        if !isRepeat {
            switch code {
            case let c where Key.confirm.contains(c):
                if house.seat != nil { getUp() } else if let target {
                    // 正要走去用同一樣東西：現在就用，到了不再用第二次
                    if arrival?.thing == target.thing { path = nil; arrival = nil }
                    use(target.thing)
                }
            case Key.b: openBook(true); return true
            case Key.q: callCat()
            case Key.t: setTimeOfDay(house.timeOfDay.next)
            case Key.escape: if house.seat != nil { getUp() }
            default: break
            }
        }
        // 剛打開特寫時不把按鍵帶進去
        if closeUp == nil { held.insert(code) }
        return true
    }
    func keyUp(_ code: UInt16) { held.remove(code) }

    // MARK: 滑鼠（座標單位是點）

    func pointerDown(_ x: Double, _ y: Double) {
        guard mode == .play, !ui.bookOpen else { return }
        sound.start()
        if closeUp != nil { return closeUpPointerDown(x, y) }
        pointer = Pointer(x: x, y: y, startX: x, startY: y, time: time)
    }
    func pointerMoved(_ x: Double, _ y: Double) {
        if closeUp != nil { return closeUpPointerMoved(x, y) }
        guard var p = pointer else { return }
        (p.x, p.y) = (x, y)
        if hypot(p.x - p.startX, p.y - p.startY) > 14, !p.dragging {
            if house.seat != nil { getUp() }
            p.dragging = true
        }
        pointer = p
    }
    func pointerUp(_ x: Double, _ y: Double) {
        if drag != nil { drag = nil; return }
        guard let p = pointer else { return }
        pointer = nil
        if !p.dragging { tap(x, y) }
    }
    /// 滑鼠底下是不是可以點的東西
    func isClickable(_ x: Double, _ y: Double) -> Bool {
        guard mode == .play, !ui.bookOpen else { return false }
        if let closeUp { return closeUp == .piano || !typing && closeUp != .scope && closeUpItem(at: x, y) != nil }
        let p = viewport.world(x, y)
        return targets().contains { $0.hit.contains(p.x, p.y) }
    }
}
