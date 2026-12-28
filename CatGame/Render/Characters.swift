import Foundation

/// 主角與小紫目前該畫哪一格。
extension Game {
    func sprite(_ name: String) -> Sprite { SpriteStore.shared[name] }

    func person(_ d: Facing, _ step: Int, sitting: Bool = false, blink: Bool = false, armsUp: Bool = false) -> Sprite {
        let code = d == .left || d == .right ? "r" : d == .up ? "u" : "d"
        let s = sprite("me\(code)\(step)\(sitting.bit)\(blink.bit)\(armsUp.bit)\(house.outfit)\(house.hatOn.bit)")
        return d == .left ? s.mirrored : s
    }
    var playerSprite: Sprite {
        if house.lift != nil { return person(.down, 0, armsUp: true) }
        let sitting = house.seat != nil, step = sitting ? 0 : me.step
        return person(me.facing, step, sitting: sitting, blink: me.facing != .up && me.step == 0 && time.truncatingRemainder(dividingBy: 3.7) < 0.14)
    }

    /// 呼吸起伏的節奏
    var catIdle: Sprite { sprite(calm || sin(time * 2.4) > -0.2 ? "cat" : "cat2") }

    var petSprite: Sprite {
        func side(_ f: Int) -> Sprite { let s = sprite("petS\(f)"); return pet.facing == .left ? s.mirrored : s }
        if pet.jump != nil { return side(0) }
        if pet.moving {
            let f = Int(pet.walked / 6)
            return switch pet.facing {
            case .left, .right: side(f % 4)
            case .down: sprite("petF\(f % 2)")
            case .up: sprite("petB\(f % 2)")
            }
        }
        if pet.perch?.pose == .back { return sprite("petB\(calm ? 0 : frame(1.4, 2))") }
        if petIsAsleep { return sprite("catZ") }
        return pet.idle < 0.25 && pet.facing == .up ? sprite("petB0") : catIdle
    }
}
