import Foundation

/// 每一格要推進的事情。
extension Game {
    func step(_ dt: Double) {
        runTweens(dt)
        for i in 0..<3 {
            let goal = i == house.timeOfDay.rawValue ? 1.0 : 0
            skyWeights[i] += (goal - skyWeights[i]) * approach(dt, calm ? 30 : 1.7)
            if abs(goal - skyWeights[i]) < 0.004 { skyWeights[i] = goal }
        }
        if mode == .ending { return stepEnding(dt) }
        // 標題畫面每 8 秒換一個時段
        if mode == .title, !calm, Int(time / 8) != Int((time - dt) / 8) { setTimeOfDay(house.timeOfDay.next) }
        if mode == .play, !save.allCatsFound, !ui.bookOpen { save.t += dt }

        stepPet(dt)
        updateExposure(dt)
        if pet.following {
            if petIsAsleep, !calm, .random(in: 0..<1) < dt * 0.6 { emit(.zz, pet.x - 6, pet.y - 20) }
            if mode == .play, .random(in: 0..<1) < dt / 45 { sound.meow(0.25) }
        }
        if var h = hop {
            h.t += dt
            hop = h
            if h.t > 0.95 {
                for i in 0..<7 { emit(i % 2 == 1 ? .puff : .star, h.x + Double(i - 3) * 4, h.y - 26) }
                hop = nil
            }
        }
        for i in confetti.indices { confetti[i].y += confetti[i].speed * dt; confetti[i].x += sin(time * 3 + confetti[i].phase) * dt * 0.02 }
        confetti.removeAll { $0.y > 1.05 }
        bubbles.removeAll { $0.expires < time }
        footprints.removeAll { $0.expires < time }
        if let l = house.lift, l.end < time { house.lift = nil }
        // 離開以後，衣櫃與冰箱會自己關上
        if house.wardrobeOpen, hypot(me.x - 361, me.y - 89) > 44 { house.wardrobeOpen = false; sound.wood() }
        if house.fridgeOpen, mode == .play, hypot(me.x - 256, me.y - 393) > 52 { house.fridgeOpen = false; sound.noise(300, 0.1, 0.2) }

        if mode == .exit { stepExit(dt) }
        if closeUp == .scope { panScope(dt) }
        for r in RoomID.allCases {
            let goal = lights[r, default: 0], v = lightLevel[r, default: 0]
            lightLevel[r] = abs(goal - v) < 0.004 ? goal : v + (goal - v) * approach(dt, 7)
        }
        stepFan(dt)
        stepScreen(dt)
        if house.washer == .running, time > house.washerDoneAt {
            house.washer = .closed
            sound.bell(1200, 0.05)
            shake(.washer)
            if room == .balc { say("洗好了。襪子還是只剩一隻。") }
        }
        stepFish(dt)
        emitAmbientParticles(dt)
        for i in particles.indices {
            particles[i].age += dt
            particles[i].vy += particles[i].gravity * dt
            particles[i].x += particles[i].vx * dt
            particles[i].y += particles[i].vy * dt
        }
        particles.removeAll { $0.age > $0.life }
        stepRobot(dt)
        // 按住不動超過 0.32 秒也算拖曳
        if var p = pointer, !p.dragging, time - p.time > 0.32 {
            p.dragging = true
            pointer = p
            if house.seat != nil { getUp() }
        }
        if mode == .play, closeUp == nil, !ui.bookOpen { walk(dt) } else if mode != .exit { me.step = 0 }
        updateSound(dt)
    }

    var petIsAsleep: Bool { pet.jump == nil && !pet.moving && pet.perch?.pose != .back && (pet.perch?.pose == .asleep || pet.idle > 14) }

    private func stepFan(_ dt: Double) {
        house.fanSpeed += ((house.fanMode > 0 ? 1 : 0) - house.fanSpeed) * approach(dt, 1.6)
        house.fanAngle += dt * 22 * house.fanSpeed
        if house.fanMode == 2 { house.fanSwing += dt * 1.1 }
    }

    /// 書房螢幕上的數字會不時亂跳
    private func stepScreen(_ dt: Double) {
        guard house.screenPage == 0 else { return }
        screenNumberClock += dt
        if screenNumberClock.truncatingRemainder(dividingBy: 9) < 1.6, !calm {
            if time > screenNumberNext { screenNumberNext = time + 0.06; screenNumber = String(format: "0.%04d", Int.random(in: 0..<9999)) }
        } else { screenNumber = "0.0173" }
    }

    private func stepFish(_ dt: Double) {
        for i in food.indices { food[i].y += dt * 3.2 }
        food.removeAll { $0.y > 217 }
        let feeding = house.feedUntil > time
        for i in fishes.indices {
            var f = fishes[i]
            f.x += f.v * dt * (feeding ? 18 : 7) * f.speed
            f.y += sin(time * 2 * f.speed + f.x * 0.1) * dt * 2
            if feeding, let k = food.indices.min(by: { abs(food[$0].x - f.x) < abs(food[$1].x - f.x) }) {
                let p = food[k], d = p.x - f.x
                if abs(d) > 1 { f.v = d > 0 ? 1 : -1 }
                f.y += clamp(p.y - f.y, -1, 1) * dt * 9
                if abs(d) < 3, abs(p.y - f.y) < 3 { food.remove(at: k); sound.tone(1400, 1900, 0.04, 0.04) }
            }
            if f.x > 838 { f.v = -1 }
            if f.x < 807 { f.v = 1 }
            f.y = clamp(f.y, 202, 216)
            if .random(in: 0..<1) < dt * 0.15 { f.v = -f.v }
            fishes[i] = f
        }
    }

    private func emitAmbientParticles(_ dt: Double) {
        func chance(_ rate: Double) -> Bool { .random(in: 0..<1) < dt * rate }
        if house.vinylPlaying, chance(1.2) { emit(.note, 803 + .random(in: -15..<15), 150) }
        if house.headphonesOn, chance(0.9) { emit(.note, me.x, me.y - 34) }
        if house.stoveOn, chance(time > house.stewReadyAt ? 5 : 2) { emit(.puff, 438, 334) }
        if house.sinkUntil > time, chance(20) { emit(.drop, 287 + .random(in: 0..<8), 354) }
        if house.washer == .running { shakeUntil[.washer] = time + 0.2 }
        if house.tubFilled, chance(house.seat == .tub ? 5 : 2.5) { emit(.puff, 30 + .random(in: 0..<44), 236) }
    }

    /// 掃地機器人來回掃走廊，撞到人會轉彎
    private func stepRobot(_ dt: Double) {
        if house.robotOut {
            robot.y += (284 - robot.y) * approach(dt, 2)
            robot.x += robot.direction * dt * 26
            if robot.x < 206 { robot.direction = 1 }
            if robot.x > 536 { robot.direction = -1 }
            if mode == .play, hypot(robot.x - me.x, robot.y - me.y) < 13 { robot.direction = robot.x < me.x ? -1 : 1 }
        } else {
            let dx = 505 - robot.x
            if abs(dx) > 1 { robot.x += (dx > 0 ? 1 : -1) * dt * 40 } else { robot.x = 505; robot.y += (268 - robot.y) * approach(dt, 3) }
        }
    }

    /// 電器聲隨距離變小；戴上耳機時整體變小聲
    private func updateSound(_ dt: Double) {
        func near(_ x: Double, _ y: Double) -> Double { 1 / (1 + ((me.x - x) * (me.x - x) + (me.y - y) * (me.y - y)) / 2500) }
        let m = house.headphonesOn ? 0.35 : 1
        let fan = house.fanSpeed * 0.12 * near(306, 120) + (house.deskFanOn ? 0.03 * near(110, 90) : 0)
            + (house.acOn ? 0.035 * near(824, 180) : 0) + (house.washer == .running ? 0.12 * near(578, 80) : 0)
        let air = (house.airPurifierOn ? 0.02 : 0) * near(308, 166) + (room == .balc ? 0.018 : 0)
        let music = house.headphonesOn ? 0.75 : house.vinylPlaying ? (room == .living ? 0.6 : [.hall, .entry, .balc].contains(room) ? 0.25 : 0.08) : 0
        sound.update(dt, fan: fan * m, air: air * m, music: music, room: room, timeOfDay: house.timeOfDay)
    }

    // MARK: 窗光照在人身上的程度

    func updateExposure(_ dt: Double) {
        func next(_ e: [Double], _ x: Double, _ y: Double, _ on: Bool) -> [Double] {
            (0..<3).map { t in
                let v = !on || skyWeights[t] <= 0.01 ? 0 : House.room(at: x, y) == .balc ? SunBeam.outdoor[t] : sunExposure(x, y - 2, halfWidth: 5, t)
                return e[t] + (v - e[t]) * approach(dt, 11)
            }
        }
        me.exposure = next(me.exposure, me.x, me.y, true)
        pet.exposure = next(pet.exposure, pet.x, pet.y, pet.following)
    }

    /// 站在 (x, y) 時被窗光照到多少
    func sunExposure(_ x: Double, _ y: Double, halfWidth hw: Double, _ t: Int) -> Double {
        let b = SunBeam.all[t]
        var e = 0.0
        for n in SunBeam.windows {
            let x0 = n.left(house), w = n.right - x0, j = y - n.y
            if w < 3 || j < 0 || j > Double(b.length) { continue }
            let u = x - x0 - j * b.slant
            e += clamp((min(u, w - u) + hw) / (hw * 2), 0, 1) * pow(1 - j / Double(b.length), 0.45)
        }
        return min(1, e)
    }
}
