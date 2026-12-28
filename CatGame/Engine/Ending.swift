import Foundation

/// 結局動畫的進度。畫面內容由 EndingRenderer 依視窗大小產生。
struct Ending {
    /// 開始走路、入夜、出現「完」、結束的時間點（秒）
    static let walkStart = 4.4, nightStart = 27.0, finale = 44.0, end = 52.0
    /// 小紫座的星星位置
    static let constellation: [(x: Double, y: Double)] = [(-17, -18), (-20, -4), (-18, 5), (-9, 12), (9, 12), (18, 5), (20, -4), (17, -18), (7, -9), (-7, -9), (-17, -18)]
    /// 原創的音樂盒旋律：每格 0.42 秒，數字是半音，-1 休止
    static let melody = [7, -1, 4, 7, 12, -1, 11, 7, 9, -1, 5, 9, 12, -1, 9, -1, 4, -1, 0, 4, 9, -1, 7, 4, 5, 7, 9, 11, 12, -1, -1, -1,
                         16, -1, 14, 12, 11, -1, 7, -1, 14, -1, 12, 9, 12, -1, 9, -1, 7, 9, 7, 4, 5, -1, 2, -1, 4, 2, 0, -1, 0, -1, -1, -1]
    static let bass = [0.0, -7, -3, -5, 0, -7, -5, 0]

    /// 出門時是不是白天
    let startedInDaylight: Bool
    var t = 0.0, scroll = 0.0
    var beat = -1
}

extension Game {
    func tellReady() {
        sound.chime()
        banner("可以出門了！")
        refreshProgress()
        say("小紫找齊了，圖鑑也看完了。去玄關打開大門，和小紫一起出門，就能看結局！")
    }

    /// 走到大門前停下來，由玩家自己決定要不要開門。
    func walkToDoor() {
        guard mode == .play else { return }
        if closeUp != nil { exitCloseUp() }
        if house.seat != nil { getUp() }
        let r = route(to: 640, 472)
        guard !r.points.isEmpty else { return }
        // 被書房門擋住時先去開門
        if !r.arrives, !house.studyDoorOpen {
            let door = targets().first { $0.thing == .door && !$0.stands.isEmpty }
            let options = (door?.stands ?? []).map { ($0, route(to: $0.x, $0.y)) }.filter { $0.1.arrives }
            if let (stand, way) = options.min(by: { $0.1.points.count < $1.1.points.count }) {
                goal = nil
                path = way.points.isEmpty ? [Point(stand.x, stand.y)] : way.points
                arrival = Arrival(facing: stand.facing) { [unowned self] in
                    if !house.studyDoorOpen { use(.door) }
                    walkToDoor()
                }
            }
            return
        }
        goal = Point(640, 472)
        path = r.points
        arrival = Arrival(facing: .down) { [unowned self] in say("大門可以打開了。按 E，和小紫一起出門看結局。") }
    }

    func leaveHome() {
        guard mode == .play else { return }
        mode = .exit
        ui.screen = .exit
        exitTime = 0
        path = nil; arrival = nil; pointer = nil
        house.lift = nil; house.seat = nil
        held.removeAll()
        sound.click()
        after(0.18) { [unowned self] in sound.click() }
        after(0.42) { [unowned self] in sound.wood() }
        keep()
    }

    /// 開門、走出去
    func stepExit(_ dt: Double) {
        let before = exitTime
        exitTime += dt
        let crossed = { [exitTime] (v: Double) in before < v && exitTime >= v }
        me.x += (640 - me.x) * approach(dt, 6)
        if exitTime > 1 {
            me.facing = .down
            me.y += dt * 30
            me.walked += dt * 30
            me.step = [1, 0, 2, 0][Int(me.walked / 8) % 4]
        } else { me.step = 0 }
        if pet.following {
            pet.perch = nil; pet.jump = nil; pet.idle = 0
            let dx = me.x - 3 - pet.x, dy = me.y - 20 - pet.y, d = hypot(dx, dy)
            pet.moving = d > 2
            if d > 2 {
                let v = min(d, dt * max(34, d * 3))
                pet.x += dx / d * v; pet.y += dy / d * v; pet.walked += v
                pet.facing = abs(dx) > abs(dy) ? (dx > 0 ? .right : .left) : (dy > 0 ? .down : .up)
            }
        }
        if crossed(1.5) { ui.fadeColor = 0xfff6dc; ui.fadeOpacity = 1 }
        if crossed(2.3) { beginEnding(); ui.fadeOpacity = 0 }
    }

    func beginEnding() {
        ending = Ending(startedInDaylight: house.timeOfDay == .day)
        mode = .ending
        exitTime = 0
        pet.following = false
        setSky(.day, immediately: true)
        sound.fadeOutLoops()
        particles.removeAll(); bubbles.removeAll(); confetti.removeAll()
        ui.messageVisible = false
        ui.caption = ""; ui.captionVisible = false; ui.finaleVisible = false
        ui.screen = .ending
    }
    private func setSky(_ t: TimeOfDay, immediately: Bool = false) {
        house.timeOfDay = t
        if immediately { skyWeights = (0..<3).map { $0 == t.rawValue ? 1 : 0 } }
    }

    private func caption(at t: Double, _ e: Ending) -> String {
        let lines: [(from: Double, to: Double, text: String)] = [
            (0.9, 4.2, e.startedInDaylight ? "今天天氣很好，你們一起出門了。" : "隔天早上，你們一起出門了。"),
            (5.6, 9, "\(SaveData.spotCount) 個躲藏點，全部找到了。"),
            (9.8, 13.2, "家裡的 \(Catalog.items.count) 件東西，每一件都看過了。"),
            (14, 17.4, save.calls > 1 ? "你一共叫了牠 \(save.calls) 聲。" : "牠一直都在你身邊。"),
            (18.2, 21.6, "找齊牠，花了 \(clockText(save.t))。"),
            (22.4, 26, "走累了，就找個地方坐下來。"),
            (28.5, 32.6, "天上有幾顆星，連起來好像一隻貓。"),
            (33.6, 37.4, "「就叫小紫座吧。」"),
            (38.4, 42.6, "「喵。下次換你躲，我來找。」"),
        ]
        return lines.first { t >= $0.from && t < $0.to }?.text ?? ""
    }

    func stepEnding(_ dt: Double) {
        guard var e = ending else { return }
        let before = e.t
        e.t += dt
        let t = e.t, crossed = { (v: Double) in before < v && t >= v }
        if crossed(0.7) || crossed(3.3) { sound.wood() }
        if crossed(2.3) || crossed(15.5) { sound.meow(0.5) }
        if crossed(8.6) || crossed(9.3) { sound.tone(400, 760, 0.14, 0.05) }
        if crossed(15) { sound.tone(420, 820, 0.18, 0.08) }
        if crossed(36) { sound.meow(0.35) }
        if crossed(Ending.finale - 0.4) { sound.chime() }
        if crossed(12) { setSky(.dusk) }
        if crossed(20) { setSky(.night) }
        if crossed(Ending.nightStart) { setSky(.night, immediately: true) }
        e.scroll += dt * (calm ? 18 : 44) * clamp((t - Ending.walkStart) / 1.2, 0, 1) * (1 - clamp((t - Ending.nightStart + 1.2) / 0.8, 0, 1))

        let b = Int(((t - 1) / 0.42).rounded(.down))
        if b >= 0, b != e.beat, t < Ending.end - 2 {
            e.beat = b
            let m = Ending.melody[b % Ending.melody.count]
            if m >= 0 {
                let f = 523.25 * pow(2, Double(m) / 12)
                sound.tone(f, f * 0.999, 1.5, 0.075)
                sound.tone(f * 2, f * 2, 0.5, 0.018)
            }
            if b % 4 == 0 {
                let g = 261.63 * pow(2, Ending.bass[b / 8 % 8] / 12) / (b % 8 != 0 ? 1 : 2)
                sound.tone(g, g * 0.999, 1.6, 0.07, .triangle)
            }
        }
        ending = e

        let line = caption(at: t, e)
        if line.isEmpty { if ui.captionVisible { ui.captionVisible = false } } else if !ui.captionVisible || ui.caption != line { ui.caption = line; ui.captionVisible = true }
        if ui.finaleVisible != (t >= Ending.finale) { ui.finaleVisible = t >= Ending.finale }
        if t > 2 {
            if ui.fadeColor != 0x0c0710 { ui.fadeColor = 0x0c0710 }
            let dark = t > Ending.nightStart - 0.7 && t < Ending.nightStart + 0.35 || t > Ending.end - 1 ? 1.0 : 0
            if ui.fadeOpacity != dark { ui.fadeOpacity = dark }
        }
        if t >= Ending.end { backToTitle() }
    }

    /// 回到標題，準備重玩：圖鑑與小紫歸零，保留最快紀錄、結局次數、衣服與帽子。
    func backToTitle() {
        guard mode == .ending else { return }
        mode = .wait
        ui.fadeColor = 0x0c0710
        ui.fadeOpacity = 1
        after(0.62) { [unowned self] in
            let kept = save
            save = SaveData()
            (save.best, save.tod, save.out, save.hat) = (kept.best, kept.tod, kept.out, kept.hat)
            save.end = kept.end + 1
            save.order.shuffle()
            petLeave()
            house.resetForReplay()
            lights = Self.initialLights
            lightLevel = Self.initialLights
            footprints.removeAll()
            scope.seen.removeAll()
            ending = nil
            exitTime = 0
            me = Player()
            room = .entry
            mode = .title
            setTimeOfDay(.dusk, immediately: true)
            keep()
            refreshProgress()
            ui.screen = .title
            ui.fadeOpacity = 0
        }
    }
}
