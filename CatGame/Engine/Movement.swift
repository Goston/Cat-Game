import Foundation

/// 走到目的地後要做的事
struct Arrival {
    let facing: Facing
    var thing: Thing?
    let action: () -> Void
}

/// 走路、碰撞與尋路。
extension Game {
    private static let node = 8.0
    private static let nodeColumns = Int(House.width / node), nodeRows = Int(House.height / node)

    /// 玩家的腳能不能站在這裡
    func isFree(_ x: Double, _ y: Double) -> Bool {
        let foot = Rect(x - 5, y - 4, 10, 5)
        for (cx, cy) in [(foot.x, foot.y), (foot.maxX - 0.1, foot.y), (foot.x, foot.maxY), (foot.maxX - 0.1, foot.maxY)] {
            switch House.cell(cx, cy) {
            case .floor, .doorway: break
            case .outside, .wall: return false
            }
        }
        if solids.contains(where: { $0.intersects(foot) }) { return false }
        return house.studyDoorOpen || !House.studyDoorSolid.intersects(foot)
    }

    struct Route {
        let points: [Point]
        /// 終點離目標還有多遠；小於 9 視為走得到
        let distance: Double
        var arrives: Bool { distance < 9 }
    }

    /// 廣度優先尋路；走不到時會停在最接近的地方。
    func route(to tx: Double, _ ty: Double) -> Route {
        let cols = Self.nodeColumns, rows = Self.nodeRows, size = Self.node
        func center(_ i: Int) -> Point { Point(Double(i % cols) * size + 4, Double(i / cols) * size + 4) }
        func node(_ x: Double, _ y: Double) -> Int { Int((y / size).rounded(.down)) * cols + Int((x / size).rounded(.down)) }
        func walkable(_ i: Int) -> Bool { let c = center(i); return isFree(c.x, c.y) }

        let start = node(me.x, me.y), end = node(tx, ty), goal = Point(tx, ty)
        var previous = [Int](repeating: -1, count: cols * rows), queue = [start], best = start, bestDistance = 1e9, head = 0
        previous[start] = start
        while head < queue.count {
            let i = queue[head], x = i % cols, y = i / cols, d = center(i).distance(to: goal)
            head += 1
            if d < bestDistance { bestDistance = d; best = i }
            if i == end { break }
            for (a, b) in [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)] {
                let nx = x + a, ny = y + b, j = ny * cols + nx
                guard nx >= 0, ny >= 0, nx < cols, ny < rows, previous[j] < 0, walkable(j) else { continue }
                // 斜走時兩側都要空，才不會切過轉角
                if a != 0, b != 0, !walkable(y * cols + nx) || !walkable(ny * cols + x) { continue }
                previous[j] = i
                queue.append(j)
            }
        }
        var points: [Point] = [], i = best
        while i != start { points.append(center(i)); i = previous[i] }
        points.reverse()
        if isFree(tx, ty), bestDistance < 9 { points.append(goal) }
        return Route(points: points, distance: bestDistance)
    }

    var heldDirection: (x: Double, y: Double) {
        func on(_ a: UInt16, _ b: UInt16) -> Double { held.contains(a) || held.contains(b) ? 1 : 0 }
        return (on(Key.d, Key.right) - on(Key.a, Key.left), on(Key.s, Key.down) - on(Key.w, Key.up))
    }

    func walk(_ dt: Double) {
        var (dx, dy) = heldDirection
        if dx != 0 || dy != 0 {
            path = nil; arrival = nil; house.lift = nil
            if house.seat != nil { getUp() }
        }
        if house.lift != nil || house.seat != nil { me.step = 0; look(); return }

        let running = held.contains(Key.leftShift) || held.contains(Key.rightShift)
        var speed = (running ? 138.0 : 92.0) * dt
        if let p = pointer, p.dragging {
            let w = viewport.world(p.x, p.y)
            (dx, dy) = (w.x - me.x, w.y - (me.y - 8))
            if hypot(dx, dy) < 8 { (dx, dy) = (0, 0) }
            path = nil; arrival = nil
        }

        var moving = false
        let from = Point(me.x, me.y)
        if dx == 0, dy == 0, var route = path {
            speed *= 1.12
            while let next = route.first, speed > 0 {
                let d = hypot(next.x - me.x, next.y - me.y)
                if d <= speed { (me.x, me.y) = (next.x, next.y); speed -= d; route.removeFirst() }
                else { me.x += (next.x - me.x) / d * speed; me.y += (next.y - me.y) / d * speed; speed = 0 }
            }
            moving = true
            face(me.x - from.x, me.y - from.y)
            path = route.isEmpty ? nil : route
            if route.isEmpty {
                goal = nil
                if let a = arrival { arrival = nil; me.facing = a.facing; look(); a.action() }
            }
        } else if dx != 0 || dy != 0 {
            let l = hypot(dx, dy)
            dx = dx / l * speed; dy = dy / l * speed
            if isFree(me.x + dx, me.y) { me.x += dx } else if dx != 0, dy == 0 { slip(alongX: false, speed) }
            if isFree(me.x, me.y + dy) { me.y += dy } else if dy != 0, dx == 0 { slip(alongX: true, speed) }
            moving = true
            face(dx, dy)
        }

        let moved = hypot(me.x - from.x, me.y - from.y)
        if moving, moved > 0.05 {
            me.walked += moved
            me.step = [1, 0, 2, 0][Int(me.walked / 9) % 4]
            me.sinceStep += moved
            if me.sinceStep > 18 { me.sinceStep = 0; footstep(running) }
            brushPlants()
        } else { me.step = 0 }
        look()
    }

    private func footstep(_ running: Bool) {
        me.side = -me.side
        let vertical = me.facing == .up || me.facing == .down
        if house.wetUntil > time {
            footprints.append(Footprint(x: jsRound(me.x + (vertical ? me.side * 3 : 0)), y: jsRound(me.y + (vertical ? 0 : me.side * 2)), vertical: vertical, expires: time + 9))
            sound.drip()
        }
        if running { emit(.dust, me.x - (me.facing == .right ? 6 : me.facing == .left ? -6 : 0), me.y - 5) }
        switch room {
        case .bath, .kit, .study, .entry: sound.noise(620 + .random(in: 0..<120), 0.05, 0.1)
        default: sound.step()
        }
    }

    /// 擦過植物時葉子會晃
    private func brushPlants() {
        for p in placements where p.sway > 0 && p.swayUntil <= time + 0.3 {
            guard let s = p.solid, abs(me.x - s.x - s.w / 2) < s.w / 2 + 9, abs(me.y - s.y - s.h / 2) < s.h / 2 + 9 else { continue }
            p.swayUntil = time + 0.9
            sound.noise(3000, 0.16, 0.05, .highpass)
            emit(.leaf, s.x + s.w / 2 + .random(in: -8..<8), p.base - 30)
        }
    }

    /// 卡到轉角時自動滑開
    private func slip(alongX: Bool, _ speed: Double) {
        let d = heldDirection
        for s in [1.0, -1.0] {
            for k in stride(from: 2.0, to: 9, by: 2) {
                let x = me.x + (alongX ? s * k : 0), y = me.y + (alongX ? 0 : s * k)
                let tx = x + (alongX ? 0 : d.x > 0 ? 2 : -2), ty = y + (alongX ? (d.y > 0 ? 2 : -2) : 0)
                guard isFree(x, y), isFree(tx, ty) else { continue }
                if alongX { me.x += s * speed * 0.7 } else { me.y += s * speed * 0.7 }
                return
            }
        }
    }

    private func face(_ x: Double, _ y: Double) {
        guard abs(x) + abs(y) >= 0.02 else { return }
        me.facing = abs(x) > abs(y) * 1.05 ? (x > 0 ? .right : .left) : (y > 0 ? .down : .up)
    }

    /// 更新所在房間與眼前可以互動的東西
    func look() {
        if case .floor(let r) = House.cell(me.x, me.y), r != room {
            room = r
            if time > bannerUntil { banner(r.name) }
        }
        target = house.seat == nil ? nearestTarget() : nil
    }

    /// 點地板或物品：走過去，到了就使用。
    func tap(_ px: Double, _ py: Double) {
        let p = viewport.world(px, py)
        if house.seat != nil { getUp() }
        let all = targets()
        let hit = all.reduce(nil as Target?) { best, t in t.hit.contains(p.x, p.y, margin: 1) && t.z > best?.z ?? -.infinity ? t : best }
        if let hit {
            if hit.isPet, hypot(pet.x - me.x, pet.y - me.y) < 70 { path = nil; use(.cat); return }
            // 沒有自己的站位就借用附近同類擺設的
            let stands = !hit.stands.isEmpty ? hit.stands
                : all.first { t in t.thing == hit.thing && t.stands.contains { hypot($0.x - hit.hit.x, $0.y - hit.hit.y) < 160 } }?.stands ?? []
            let options = stands.map { ($0, route(to: $0.x, $0.y)) }.filter { $0.1.arrives }
            if let (stand, r) = options.min(by: { $0.1.points.count < $1.1.points.count }) {
                goal = nil
                arrival = Arrival(facing: stand.facing, thing: hit.thing) { [weak self] in self?.use(hit.thing) }
                path = r.points.isEmpty ? [Point(stand.x, stand.y)] : r.points
                return
            }
        }
        let r = route(to: p.x, p.y + 4)
        if let last = r.points.last { path = r.points; arrival = nil; goal = Point(jsRound(last.x), jsRound(last.y)) }
    }
}
