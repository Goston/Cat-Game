import Foundation

/// 找齊以後跟著玩家走的小紫。
struct Pet {
    struct Jump { let fromX, fromY, toX, toY: Double; var t = 0.0 }
    /// 玩家坐下時，小紫待的位置
    struct Perch: Equatable {
        enum Pose { case front, back, asleep }
        let x, y, z: Double
        var pose = Pose.front

        static func of(_ seat: Seat) -> Perch {
            switch seat {
            case .sofa: Perch(x: 642, y: 257, z: 275, pose: .back)
            case .bean: Perch(x: 388, y: 170, z: 170)
            case .bed: Perch(x: 500, y: 118, z: 131.5, pose: .asleep)
            case .tub: Perch(x: 98, y: 302, z: 302)
            case .desk: Perch(x: 130, y: 120, z: 120)
            }
        }
    }

    var following = false
    var x = 0.0, y = 0.0
    var facing = Facing.right
    var walked = 0.0, idle = 0.0
    var moving = false, hurrying = false
    var jump: Jump?
    var perch: Perch?
    /// 玩家走過、小紫還沒走到的路
    var trail: [Point] = []
    var exposure = [0.0, 0.0, 0.0]

    var z: Double { perch?.z ?? y }
    /// 跳躍時離地的高度
    var lift: Double { jump.map { jsRound(sin(min(1, $0.t) * .pi) * 16) } ?? 0 }
}

extension Game {
    /// 小紫和玩家保持的距離
    private static let gap = 22.0

    /// 玩家身邊站得下的位置
    private func spotNearMe() -> Point {
        for r in [16.0, 22, 28] {
            for (a, b) in [(-1, 0.1), (1, 0.1), (0, 1), (0, -0.8), (-0.8, 0.7), (0.8, 0.7), (-0.8, -0.6), (0.8, -0.6)] {
                let x = me.x + a * r, y = me.y + b * r
                if isFree(x, y), isFree((x + me.x) / 2, (y + me.y) / 2) { return Point(x, y) }
            }
        }
        return Point(me.x, me.y)
    }

    private func petJump(to x: Double, _ y: Double, perch: Pet.Perch? = nil) {
        pet.jump = Pet.Jump(fromX: pet.x, fromY: pet.y, toX: x, toY: y)
        pet.facing = x >= pet.x ? .right : .left
        pet.perch = perch
        pet.idle = 0
        pet.trail.removeAll()
    }
    func petJumpNearMe() { let p = spotNearMe(); petJump(to: p.x, p.y) }

    func petJoin() {
        pet.following = true
        pet.perch = nil
        let p = spotNearMe()
        (pet.x, pet.y) = (p.x, p.y)
        petJump(to: p.x, p.y)
    }
    func petLeave() { pet.following = false; pet.jump = nil; pet.perch = nil; pet.trail.removeAll() }

    /// 小紫沿著玩家實際走過的路前進，所以不會穿牆或穿過家具。
    func stepPet(_ dt: Double) {
        guard pet.following, mode == .play else { return }
        pet.moving = false
        let perch = house.seat.map(Pet.Perch.of)
        if let perch, pet.perch != perch { petJump(to: perch.x, perch.y, perch: perch) } else if perch == nil, pet.perch != nil { petJumpNearMe() }
        if var j = pet.jump {
            j.t += dt * 2.3
            let u = min(1, j.t)
            pet.x = lerp(j.fromX, j.toX, u); pet.y = lerp(j.fromY, j.toY, u)
            pet.jump = u >= 1 ? nil : j
            return
        }
        pet.idle += dt
        if pet.perch != nil { return }

        let last = pet.trail.last ?? Point(pet.x, pet.y), lag = hypot(me.x - last.x, me.y - last.y)
        if lag > 40 { petJoin(); return }
        if lag > 4 { pet.trail.append(Point(me.x, me.y)) }
        // 玩家繞回來時不必走完整圈
        if let i = pet.trail.indices.dropFirst().last(where: { hypot(pet.trail[$0].x - pet.x, pet.trail[$0].y - pet.y) < 7 }) { pet.trail.removeFirst(i) }

        var left = 0.0, from = Point(pet.x, pet.y)
        for p in pet.trail { left += p.distance(to: from); from = p }
        var speed = clamp((left - Self.gap) * 6, 0, 175) * dt
        if speed < 0.12 || left < Self.gap + 2 && !pet.hurrying { pet.hurrying = false; return }
        pet.hurrying = left > Self.gap + 0.5
        let x0 = pet.x, y0 = pet.y
        while speed > 0, let next = pet.trail.first {
            let d = hypot(next.x - pet.x, next.y - pet.y)
            if d <= speed { (pet.x, pet.y) = (next.x, next.y); speed -= d; pet.trail.removeFirst() }
            else { pet.x += (next.x - pet.x) / d * speed; pet.y += (next.y - pet.y) / d * speed; speed = 0 }
        }
        let dx = pet.x - x0, dy = pet.y - y0, moved = hypot(dx, dy)
        if moved > 0.05 {
            pet.walked += moved
            pet.moving = true
            pet.idle = 0
            pet.facing = abs(dx) > abs(dy) * 0.9 ? (dx > 0 ? .right : .left) : (dy > 0 ? .down : .up)
        }
    }

    func strokePet() {
        let dx = pet.x - me.x, dy = pet.y - me.y
        if house.seat == nil { me.facing = abs(dx) > abs(dy) ? (dx > 0 ? .right : .left) : (dy > 0 ? .down : .up) }
        pet.idle = 0
        sound.meow(0.7)
        sound.tone(52, 50, 0.9, 0.07, .sawtooth)
        burst(3, every: 0.14) { [unowned self] _ in emit(.heart, pet.x + .random(in: -7..<7), pet.y - 22) }
        bubbles.append(Bubble(anchor: .pet, text: ["喵～", "咕嚕咕嚕～", "再摸一下。", "喵嗚。", "（蹭蹭）"].randomElement()!, expires: time + 1.5))
    }
}
