import Foundation

/// 每件物品按下去會發生什麼事。
extension Game {
    /// 標籤上顯示的動作
    func actionLabel(_ thing: Thing) -> String {
        let h = house
        return switch thing {
        // 書房
        case .door: h.studyDoorOpen ? "關上" : "推開"
        case .light: isLit(room) ? "關燈" : "開燈"
        case .air: h.airPurifierOn ? "關閉" : "開啟"
        case .fan: ["打開", "開始擺頭", "關掉"][h.fanMode]
        case .cabinet: h.cabinetOpen ? "關上玻璃門" : "打開玻璃門"
        case .drawer: h.drawersOpen ? "關上" : "打開"
        case .wood: "推一下"
        case .curtain: ["拉開", "整片拉上", "拉回一半"][h.curtainStage]
        case .window: "看出去"
        case .chair: "坐下寫程式"
        case .desk: h.deskRaised ? "降下來" : "升起來"
        case .screen: ["切到程式碼", "關掉螢幕", "打開螢幕"][h.screenPage]
        case .bar: h.screenBarOn ? "關掉" : "打開"
        case .keyboard: "敲幾下"
        case .mouse: "點一下"
        case .buds: "開合一下"
        case .minifan: h.deskFanOn ? "關掉" : "打開"
        case .clock, .clockw: "看時間"
        case .cup: "喝一口"
        case .towel: "掀一下"
        case .speaker, .bigbox: "敲敲看"
        case .charge: "放上去"
        case .phones: h.headphonesOn ? "拿下來" : "戴上聽歌"
        case .pc: "摸摸看"
        case .manga: "翻一本"
        case .pom, .duck: "捏一下"
        case .router, .switch: "看燈號"
        case .grass: "撥一撥"
        case .shelfbooks: "抽一本"
        case .gamepad: "按 X"
        case .mat: h.matUnrolled ? "收回來" : "鋪到地上"
        case .dry: h.dryBoxOpen ? "關上" : "打開"
        case .docs, .snack: "翻一翻"
        case .basket, .laptop, .rack, .peg, .cloth, .headstand, .capsule, .wicker, .pics: "看看"
        // 玄關
        case .maindoor: save.readyToLeave ? "開門出去，看結局" : "檢查門鎖"
        case .shoe: h.shoeCabinetOpen ? "關上" : "打開"
        case .fmir: "照一下"
        case .coat: h.hatOn ? "把帽子掛回去" : "戴上紅帽子"
        case .umb: "數一數"
        case .icom, .alarm: "按一下"
        // 客廳
        case .tv: ["打開電視", "換成遊戲", "看氣象", "關掉電視"][h.tvChannel]
        case .sofa: "坐下"
        case .table: "倒杯茶"
        case .monst: "擦擦葉子"
        case .flamp: h.floorLampOn ? "關掉" : "打開"
        case .vinyl: h.vinylPlaying ? "停下來" : "放唱片"
        case .tank: "餵魚"
        case .piano: "坐下來彈"
        case .games: "挑一盒"
        case .ac: h.acOn ? "關掉" : "打開"
        case .lcur: h.livingCurtainClosed ? "拉開" : "拉上"
        // 陽台
        case .view: "靠著欄杆看"
        case .washer: switch h.washer { case .closed: "打開蓋子"; case .open: "關上並啟動"; case .running: "洗到一半" }
        case .laundry: "摸摸乾了沒"
        case .flowers: "澆水"
        case .scope: "看一眼"
        case .chime: "碰一下"
        case .stool: "坐一下"
        // 走廊
        case .console: "拿起話筒"
        case .brk: h.breakerOpen ? "關上，全部關燈" : "打開，全部開燈"
        case .nl: h.nightLightOn ? "關掉" : "打開"
        case .bot: h.robotOut ? "叫它回家" : "叫它出門"
        // 主臥
        case .bed: ["睡個午覺", "早點睡", "躺下來睡覺"][h.timeOfDay.rawValue]
        case .lamp: h.bedLampOn ? "關掉" : "打開"
        case .robe: h.wardrobeOpen ? "換一套衣服" : "打開"
        case .dresser: "照照鏡子"
        case .bean: "躺進去"
        case .bwin: h.bedCurtainClosed ? "拉開窗簾" : "拉上窗簾"
        case .plantb: "轉個方向"
        // 浴室
        case .tub: h.tubFilled ? "泡進去" : "放熱水"
        case .show: h.showerCurtainOpen ? "拉上" : "拉開"
        case .toilet: "沖水"
        case .vanity: "洗洗手"
        case .towelr: "摸摸看"
        case .hamper: "塞一塞"
        // 餐廚
        case .fridge: h.fridgeOpen ? "拿一個布丁" : "打開"
        case .ksink: "開水龍頭"
        case .cooker: "按下開關"
        case .mw: h.microwaveUntil > time ? "等一下" : "熱一熱"
        case .stove: !h.stoveOn ? "開火" : time > h.stewReadyAt ? "關火，盛一碗" : "關火"
        case .coffee: "沖一杯"
        case .dining: "拿顆水果"
        case .pend: h.pendantOn ? "關掉" : "打開"
        case .water: "裝杯水"
        case .trash: "踩一下"
        // 特殊目標
        case .deskview: "看桌面"
        case .shelf: "靠近看"
        case .cat: save.allCatsFound ? "摸摸" : hidingSpot?.action ?? "抓到你了"
        }
    }

    /// 使用眼前的東西；第一次使用會收進圖鑑。
    func use(_ thing: Thing) {
        sound.start()
        switch thing {
        case .cat: return foundCat()
        case .deskview: return openCloseUp(.desk)
        case .shelf: return openCloseUp(.shelf)
        default: break
        }
        guard let item = Catalog.byThing[thing] else { return }
        let hasOwnMessage = perform(thing), first = !save.seen.contains(thing)
        if first { discover(thing); if !hasOwnMessage { sparkle() } }
        if !hasOwnMessage { say(item.text) }
        if first, save.catalogComplete {
            after(4.2) { [unowned self] in
                // 這段時間裡可能已經出門或重新開始
                guard mode == .play, save.catalogComplete else { return }
                if save.readyToLeave { return tellReady() }
                sound.chime()
                say("\(Catalog.items.count) 件東西全部看過了。再把小紫找齊，就能打開大門出去，看結局。")
            }
        }
    }

    func discover(_ thing: Thing) { save.seen.append(thing); keep(); refreshProgress() }

    /// 執行動作。回傳 true 表示已經自己說過話，不用再顯示圖鑑說明。
    private func perform(_ thing: Thing) -> Bool {
        switch thing {
        // MARK: 書房
        case .door: house.studyDoorOpen.toggle(); sound.wood()
        case .light: lights[room] = isLit(room) ? 0 : 1; sound.click()
        case .air: house.airPurifierOn.toggle(); sound.click()
        case .fan: house.fanMode = (house.fanMode + 1) % 3; sound.click()
        case .cabinet: house.cabinetOpen.toggle(); sound.wood()
        case .drawer: house.drawersOpen.toggle(); sound.slide()
        case .wood: sound.wood(); shake(.wood)
        case .basket: sound.noise(900, 0.12, 0.2); shake(.basket)
        case .curtain:
            house.curtainStage = (house.curtainStage + 1) % 3
            sound.slide()
            tween("curtain", Double(house.curtainWidth), [18, 8, 33][house.curtainStage], 0.9) { [unowned self] in house.curtainWidth = Int(jsRound($0)) }
        case .window:
            sound.tone(300, 280, 0.3, 0.03)
            say(house.curtainStage == 2 ? "窗簾拉上了，什麼都看不到。"
                : ["天氣很好，陽光一格一格落在磁磚上。", "夕陽斜斜地照進來，連灰塵都是金色的。", "遠處有幾點橘色和紅色的燈，玻璃上淡淡映著你。"][house.timeOfDay.rawValue])
            return true
        case .chair: sitAtDesk(); return true
        case .desk: house.deskRaised.toggle(); sound.motor()
        case .screen:
            sound.click()
            if house.screenPage == 0, house.typedCount < 60 { house.typedCount = 330 }
            house.screenPage = (house.screenPage + 1) % 3
        case .bar: house.screenBarOn.toggle(); sound.click()
        case .keyboard: burst(7, every: 0.085) { [unowned self] _ in typeCode() }
        case .mouse: burst(2, every: 0.13) { [unowned self] _ in sound.click() }
        case .buds: sound.noise(3000, 0.03, 0.5); after(0.22) { [unowned self] in sound.noise(2200, 0.04, 0.6) }
        case .minifan: house.deskFanOn.toggle(); sound.click()
        case .clock: sound.tone(1400, 1400, 0.05, 0.05); say("現在是 \(clockNow)。"); return true
        case .cup:
            tween("cup", 0, 1, 1.3) { [unowned self] in house.cupLift = sin($0 * .pi) * 14 }
            after(0.5) { [unowned self] in sound.noise(700, 0.35, 0.15, .bandpass, q: 3) }
        case .towel: sound.slide()
        case .speaker: burst(2, every: 0.26) { [unowned self] _ in sound.tone(110, 70, 0.3, 0.4) }
        case .charge: sound.tone(880, 880, 0.12, 0.12); after(0.11) { [unowned self] in sound.tone(1320, 1320, 0.22, 0.12) }
        case .laptop: sound.noise(1800, 0.05, 0.2)
        case .phones:
            house.headphonesOn.toggle()
            sound.click()
            if house.headphonesOn { say("戴上耳機，外面的聲音變小了。音樂是即時合成的，不會重複。"); return true }
        case .pc: sound.tone(70, 68, 0.8, 0.12, .sawtooth)
        case .manga: burst(4, every: 0.11) { [unowned self] _ in sound.noise(2400, 0.09, 0.18) }; lift("manga")
        case .rack: sound.wood()
        case .peg: sound.noise(1500, 0.05, 0.3)
        case .pom: sound.tone(700, 1200, 0.1, 0.12); sound.tone(1200, 700, 0.12, 0.1, delay: 0.12); shake(.pom)
        case .router: sound.tone(1000, 1000, 0.06, 0.08)
        case .grass: sound.noise(3200, 0.3, 0.1, .highpass)
        case .cloth: sound.noise(600, 0.2, 0.1)
        case .shelfbooks: sound.noise(1400, 0.16, 0.2)
        case .headstand: sound.tone(1500, 1450, 0.5, 0.06)
        case .gamepad: sound.tone(520, 520, 0.08, 0.15, .square); sound.tone(780, 780, 0.12, 0.12, .square, delay: 0.08)
        case .switch: for i in 0..<5 { sound.tone(1800, 1800, 0.02, 0.05, .square, delay: Double(i) * 0.07) }
        case .capsule: sound.pop()
        case .wicker: sound.noise(500, 0.2, 0.15)
        case .mat: house.matUnrolled.toggle(); sound.slide()
        case .dry: house.dryBoxOpen.toggle(); sound.noise(500, 0.2, 0.3)
        case .docs: burst(3, every: 0.14) { [unowned self] _ in sound.noise(2600, 0.12, 0.15) }
        case .bigbox: sound.tone(140, 90, 0.15, 0.3)

        // MARK: 玄關
        case .maindoor:
            if save.readyToLeave { leaveHome(); return true }
            sound.click()
            after(0.12) { [unowned self] in sound.wood() }
            let isNew = !save.seen.contains(.maindoor), missing = save.missing(seenCount: save.seen.count + isNew.bit)
            if isNew { sparkle() }
            say(missing.isEmpty ? "圖鑑的最後一件，就是這扇大門。" : "兩道鎖都鎖好了。\(missing)。都完成就能開門出去，看結局。")
            return true
        case .shoe: house.shoeCabinetOpen.toggle(); sound.wood()
        case .fmir, .dresser: sound.tone(900, 1100, 0.2, 0.04)
        case .coat:
            house.hatOn.toggle()
            save.hat = house.hatOn
            keep()
            sound.noise(700, 0.18, 0.2)
            shake(.coat)
            sparkle()
        case .umb: sound.noise(1300, 0.1, 0.2)
        case .icom: sound.bell(880); after(0.26) { [unowned self] in sound.bell(660) }

        // MARK: 客廳
        case .tv:
            house.tvChannel = (house.tvChannel + 1) % 4
            sound.click()
            if house.tvChannel == 2 { sound.tone(520, 520, 0.08, 0.1, .square); sound.tone(1040, 1040, 0.16, 0.08, .square, delay: 0.09) }
        case .sofa: sit(.sofa)
        case .table: sound.pour(); puff(610, 226, 5); after(1.1) { [unowned self] in lift("tea") }
        case .monst: sound.noise(3000, 0.25, 0.1, .highpass); shake(.monst)
        case .flamp: house.floorLampOn.toggle(); sound.click()
        case .vinyl:
            house.vinylPlaying.toggle()
            sound.click()
            if house.vinylPlaying { sound.noise(4000, 0.8, 0.05, .highpass); say("唱針落下，音樂從客廳慢慢飄到走廊。"); return true }
        case .tank:
            burst(7, every: 0.13) { [unowned self] _ in
                sound.tone(900 + .random(in: 0..<500), 1500, 0.06, 0.05)
                food.append(Point(812 + .random(in: 0..<24), 200))
            }
            house.feedUntil = time + 9
        case .piano: openCloseUp(.piano); say("用 A S D F G H J K 彈白鍵，跟著紅點彈是〈小星星〉。"); return true
        case .games:
            sound.noise(800, 0.15, 0.2)
            burst(3, every: 0.09) { [unowned self] _ in sound.noise(2600, 0.04, 0.2) }
            lift("game")
        case .ac: house.acOn.toggle(); sound.tone(1200, 1200, 0.08, 0.08); after(0.1) { [unowned self] in sound.tone(1500, 1500, 0.08, 0.08) }
        case .lcur: house.livingCurtainClosed.toggle(); sound.slide()
        case .clockw: burst(3, every: 0.5) { [unowned self] _ in sound.noise(2800, 0.02, 0.25) }; say("滴答、滴答。現在是 \(clockNow)。"); return true

        // MARK: 陽台
        case .view:
            sound.noise(500, 1.2, 0.06, .lowpass)
            say(["遠山看得很清楚，樓下早餐店還在忙。", "整座城市慢慢變成橘色，鳥也要回家了。", "燈一格一格亮著。有人也還沒睡，這樣想就不孤單了。"][house.timeOfDay.rawValue])
            return true
        case .washer:
            switch house.washer {
            case .running: sound.tone(400, 300, 0.1, 0.1); say("還在轉，等它洗完。"); return true
            case .closed: house.washer = .open; sound.noise(500, 0.12, 0.3)
            case .open: house.washer = .running; sound.noise(500, 0.12, 0.3); house.washerDoneAt = time + 9; sound.motor()
            }
        case .laundry: sound.noise(1200, 0.2, 0.12); house.gustUntil = time + 2
        case .flowers: sound.water(0.9, 0.14); drops(792, 40)
        case .scope: sound.tone(1200, 1600, 0.4, 0.04); openCloseUp(.scope); say("用方向鍵或拖曳轉動，三個時段各有三樣東西可以找。"); return true
        case .chime: sound.bell(1568); after(0.16) { [unowned self] in sound.bell(2093, 0.05) }; shake(.chime)
        case .stool: sound.wood(); puff(818, 74, 4)

        // MARK: 走廊
        case .console:
            for i in 0..<2 { sound.tone(425, 425, 0.35, 0.05, delay: Double(i) * 0.6) }
            if save.allCatsFound { return false }
            after(1.3) { [unowned self] in sound.meow(0.6) }
            say("話筒那頭有人小聲說：「喵。」背景聽起來像在\(catRoom.name)。")
            return true
        case .pics: sound.noise(1800, 0.04, 0.15)
        case .brk:
            house.breakerOpen.toggle()
            sound.click()
            for r in RoomID.allCases where r != .balc { lights[r] = Double(house.breakerOpen.bit) }
            burst(5, every: 0.06) { [unowned self] _ in sound.noise(1500, 0.03, 0.3) }
        case .nl: house.nightLightOn.toggle(); sound.click()
        case .bot:
            house.robotOut.toggle()
            let f = house.robotOut ? 990.0 : 440
            sound.tone(660, 660, 0.1, 0.1)
            sound.tone(f, f, 0.18, 0.1, delay: 0.12)

        // MARK: 主臥
        case .bed: sleep(); return true
        case .lamp: house.bedLampOn.toggle(); sound.click()
        case .alarm: burst(4, every: 0.13) { [unowned self] _ in sound.tone(1760, 1760, 0.07, 0.08, .square) }
        case .robe:
            if !house.wardrobeOpen { house.wardrobeOpen = true; sound.wood(); return false }
            house.outfit = (house.outfit + 1) % Outfit.names.count
            save.out = house.outfit
            keep()
            sound.slide()
            for i in 0..<5 { emit(.star, me.x + Double(i - 2) * 6, me.y - 20) }
            say("換上了\(Outfit.names[house.outfit])。")
            return true
        case .bean: sit(.bean)
        case .bwin: house.bedCurtainClosed.toggle(); sound.slide()
        case .plantb: sound.noise(600, 0.2, 0.15); shake(.plantb)

        // MARK: 浴室
        case .tub:
            if !house.tubFilled { house.tubFilled = true; sound.pour(); return false }
            house.showerCurtainOpen = true
            sit(.tub)
            sound.water(0.8, 0.16)
            say("啊——好舒服。想起來的時候，隨便走一步就好。")
            return true
        case .show: house.showerCurtainOpen.toggle(); sound.slide()
        case .toilet: sound.water(1.6, 0.22); sound.tone(180, 70, 1.4, 0.06)
        case .vanity: sound.water(1.1, 0.16); drops(146, 258); house.wetUntil = max(house.wetUntil, time + 2)
        case .towelr: sound.noise(900, 0.15, 0.1)
        case .duck: sound.tone(900, 1500, 0.09, 0.2, .triangle); sound.tone(1400, 800, 0.12, 0.16, .triangle, delay: 0.1); shake(.duck)
        case .hamper: sound.noise(500, 0.2, 0.15); shake(.hamper)

        // MARK: 餐廚
        case .fridge:
            if house.fridgeOpen { lift("pudding"); sound.noise(1800, 0.05, 0.2); return false }
            house.fridgeOpen = true
            sound.noise(300, 0.16, 0.35)
            sound.tone(120, 118, 0.9, 0.05)
        case .ksink: sound.water(1.4, 0.16); house.sinkUntil = time + 1.6
        case .cooker: sound.click(); puff(333, 344, 7); after(0.9) { [unowned self] in sound.bell(1200, 0.05) }
        case .mw:
            if house.microwaveUntil > time { return false }
            house.microwaveUntil = time + 4
            sound.tone(110, 108, 4, 0.06, .sawtooth)
            after(4) { [unowned self] in burst(3, every: 0.26) { [unowned self] _ in sound.tone(1900, 1900, 0.12, 0.12) } }
        case .stove:
            if house.stoveOn, time > house.stewReadyAt { lift("bowl") }
            house.stoveOn.toggle()
            burst(3, every: 0.07) { [unowned self] _ in sound.noise(3500, 0.03, 0.4) }
            if house.stoveOn { house.stewReadyAt = time + 6; after(0.26) { [unowned self] in sound.noise(500, 0.5, 0.2, .lowpass) } }
        case .coffee: sound.pour(); puff(481, 348, 6); after(1.1) { [unowned self] in lift("coffee") }
        case .dining: sound.pop(); lift(["apple", "orange", "guava", "banana"].randomElement()!)
        case .pend: house.pendantOn.toggle(); sound.click()
        case .water: sound.water(1, 0.12); burst(3, every: 0.2) { [unowned self] _ in sound.tone(300, 420, 0.12, 0.05) }; after(0.9) { [unowned self] in lift("water") }
        case .snack: burst(5, every: 0.07) { [unowned self] _ in sound.noise(4200, 0.05, 0.25, .highpass) }; lift("chips")
        case .trash: sound.noise(400, 0.08, 0.3); after(0.3) { [unowned self] in sound.noise(300, 0.08, 0.4) }

        case .deskview, .shelf, .cat: break
        }
        return false
    }

    /// 畫面裡的時鐘
    var clockNow: String {
        let m = house.timeOfDay.clockBase + max(0, Int(Date().timeIntervalSince(house.clockStart) / 60))
        return String(format: "%02d:%02d", m / 60 % 24, m % 60)
    }
}
