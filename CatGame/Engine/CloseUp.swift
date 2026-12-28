import Foundation

/// 靠近看的特寫畫面。
enum CloseUp {
    case desk, shelf, piano, scope

    static let width = 224.0, height = 140.0
    /// 書桌螢幕在特寫裡的範圍
    static let screen = Rect(59, 13, 106, 58)

    var name: String {
        switch self {
        case .desk: "書桌"
        case .shelf: "原木層架"
        case .piano: "電子琴"
        case .scope: "望遠鏡"
        }
    }
    var spriteName: String {
        switch self {
        case .desk: "c.desk"
        case .shelf: "c.shelf"
        case .piano: "c.piano"
        case .scope: "c.mask"
        }
    }
    /// 可以點選的東西與範圍
    var items: [(thing: Thing, rect: Rect)] {
        switch self {
        case .desk: [
            (.bar, Rect(72, 3, 80, 7)), (.screen, Rect(55, 10, 114, 65)), (.desk, Rect(196, 128, 24, 9)), (.speaker, Rect(26, 54, 28, 38)), (.clock, Rect(9, 92, 32, 18)),
            (.charge, Rect(16, 112, 24, 13)), (.keyboard, Rect(63, 97, 80, 28)), (.mouse, Rect(150, 98, 18, 22)), (.buds, Rect(181, 112, 16, 13)), (.cup, Rect(203, 103, 18, 24)),
            (.minifan, Rect(182, 88, 20, 24)), (.laptop, Rect(168, 44, 16, 46)), (.phones, Rect(185, 34, 34, 56)), (.towel, Rect(201, 90, 23, 20)),
        ]
        case .shelf: [
            (.router, Rect(15, 3, 22, 40)), (.grass, Rect(70, 2, 48, 41)), (.cloth, Rect(145, 15, 60, 28)), (.shelfbooks, Rect(13, 52, 43, 39)), (.headstand, Rect(75, 50, 52, 41)),
            (.gamepad, Rect(144, 58, 64, 32)), (.switch, Rect(11, 118, 56, 17)), (.capsule, Rect(77, 103, 18, 32)), (.docs, Rect(107, 97, 30, 38)), (.wicker, Rect(146, 103, 66, 32)),
        ]
        case .piano, .scope: []
        }
    }
    func rect(of thing: Thing) -> Rect? { items.first { $0.thing == thing }?.rect }

    /// 特寫在畫面上的位置與放大倍率（像素）
    static func frame(in v: Viewport) -> (x: Double, y: Double, scale: Double) {
        let (w, h) = (v.pixelWidth, v.pixelHeight)
        let s = max(1, min(w * 0.96 / width, h * (v.height < 520 ? 0.66 : 0.74) / height).rounded(.down))
        return (jsRound((w - width * s) / 2), jsRound(max(h * 0.07, (h * 0.86 - height * s) / 2)), s)
    }
}

/// 電子琴：兩個八度，跟著紅點彈是〈小星星〉（傳統曲調）。
struct Piano {
    struct KeyShape { let semitone: Int; let x, width: Double; let isBlack: Bool }
    static let top = 72.0, whiteHeight = 50.0
    static let whites = [0, 2, 4, 5, 7, 9, 11, 12, 14, 16, 17, 19, 21, 23, 24]
    static let keys: [KeyShape] = whites.enumerated().map { KeyShape(semitone: $1, x: 14 + Double($0) * 13, width: 13, isBlack: false) }
        + zip(whites, whites.dropFirst()).enumerated().compactMap { i, p in p.1 - p.0 == 2 ? KeyShape(semitone: p.0 + 1, x: 14 + Double(i + 1) * 13 - 4, width: 8, isBlack: true) : nil }
    static let song = [0, 0, 7, 7, 9, 9, 7, 5, 5, 4, 4, 2, 2, 0, 7, 7, 5, 5, 4, 4, 2, 7, 7, 5, 5, 4, 4, 2, 0, 0, 7, 7, 9, 9, 7, 5, 5, 4, 4, 2, 2, 0]
    static let names = ["Do", "Do♯", "Re", "Re♯", "Mi", "Fa", "Fa♯", "Sol", "Sol♯", "La", "La♯", "Si"]

    /// 彈到第幾個音、最後彈的音名、每個鍵亮到什麼時候
    var progress = 0, lastName = ""
    var pressedUntil: [Int: Double] = [:]

    static func hit(_ u: Double, _ v: Double) -> Int? {
        guard v >= top - 2, v <= top + whiteHeight + 4 else { return nil }
        let inside = { (k: KeyShape) in u >= k.x && u < k.x + k.width }
        return (keys.first { $0.isBlack && inside($0) && v < top + 31 } ?? keys.first { !$0.isBlack && inside($0) })?.semitone
    }
}

/// 望遠鏡：每個時段各有三樣東西可以找。
struct Scope {
    struct Sight { let x, y: Double; let text: String }
    static let width = 400.0, height = 210.0
    static let sights: [[Sight]] = [
        [Sight(x: 108, y: 52, text: "有一朵雲長得好像小紫，連尾巴都有。"), Sight(x: 300, y: 62, text: "熱氣球！上面的人也拿著望遠鏡在看這邊。"), Sight(x: 206, y: 122, text: "對面頂樓的水塔，上面站著一隻發呆的鴿子。")],
        [Sight(x: 204, y: 112, text: "太陽正好卡在兩棟大樓中間，慢慢沉下去。"), Sight(x: 98, y: 58, text: "一群鳥排成人字形，要回家了。"), Sight(x: 304, y: 48, text: "飛機拖著長長的雲，被夕陽染成粉紅色。")],
        [Sight(x: 118, y: 62, text: "月亮上的坑好清楚，最大的那個像一個碗。"), Sight(x: 304, y: 50, text: "有一圈光環的那顆，是土星。"), Sight(x: 212, y: 46, text: "這幾顆星連起來像一隻貓，就叫牠小紫座吧。")],
    ]
    var x = 200.0, y = 92.0
    /// 看過的東西（時段 × 3 ＋ 編號）
    var seen: Set<Int> = []
    func count(in t: TimeOfDay) -> Int { (0..<3).count { seen.contains(t.rawValue * 3 + $0) } }
}

extension Game {
    func openCloseUp(_ k: CloseUp, typing: Bool = false) {
        closeUp = k
        self.typing = typing
        selection = typing ? .keyboard : k == .desk ? .screen : k.items.first?.thing
        path = nil
        pointer = nil
        if k == .piano { piano.progress = 0 }
        held.removeAll()
        updateCloseUpBar()
    }

    func exitCloseUp() {
        guard closeUp != nil else { return }
        closeUp = nil
        typing = false
        ui.closeUp = nil
        drag = nil
        held.removeAll()
        if house.seat == .desk { getUp() }
    }

    /// 上方的名稱與提示
    func updateCloseUpBar() {
        guard let closeUp else { return }
        let hint: String
        if let selection, !typing { hint = "\(name(of: selection))　E \(actionLabel(selection))" }
        else if typing { hint = "按任意鍵寫程式" }
        else if closeUp == .piano { hint = "\(piano.lastName.isEmpty ? "跟著紅點彈" : piano.lastName)　\(piano.progress)/\(Piano.song.count)" }
        else { hint = "\(house.timeOfDay.name)　找到 \(scope.count(in: house.timeOfDay))/3" }
        let bar = Interface.CloseUpBar(title: closeUp.name, hint: hint, exit: typing ? "站起來" : "離開")
        if ui.closeUp != bar { ui.closeUp = bar }
    }

    func typeCode() {
        house.screenPage = 1
        house.typedCount = min(StudyCode.length, house.typedCount + .random(in: 2...5))
        sound.key()
    }

    func closeUpKeyDown(_ code: UInt16, isRepeat: Bool, isText: Bool) -> Bool {
        if code == Key.escape { exitCloseUp(); return true }
        if typing {
            if isText || code == Key.enter || code == Key.backspace { typeCode() }
            return true
        }
        switch closeUp {
        case .piano:
            if let n = Key.piano[code], !isRepeat { play(n) }
        case .scope:
            if Key.direction(code) != nil { held.insert(code) }
        case .desk, .shelf:
            if let d = Key.direction(code) { moveSelection(d.x, d.y) } else if Key.confirm.contains(code), !isRepeat, let selection { use(selection) }
        case nil: break
        }
        return true
    }

    /// 用方向鍵選到那個方向上最近的東西
    private func moveSelection(_ dx: Double, _ dy: Double) {
        guard let closeUp, let selection, let from = closeUp.rect(of: selection) else { return }
        var best: Thing?, score = 1e9
        for (thing, r) in closeUp.items where thing != selection {
            let x = r.x + r.w / 2 - from.x - from.w / 2, y = r.y + r.h / 2 - from.y - from.h / 2
            let along = x * dx + y * dy, off = abs(x * dy) + abs(y * dx)
            if along >= 3, along + off * 2.2 < score { score = along + off * 2.2; best = thing }
        }
        if let best { self.selection = best }
    }

    private func closeUpPoint(_ x: Double, _ y: Double) -> Point {
        let f = CloseUp.frame(in: viewport)
        return Point((x * viewport.density - f.x) / f.scale, (y * viewport.density - f.y) / f.scale)
    }
    /// 滑鼠底下最小的那件東西
    func closeUpItem(at x: Double, _ y: Double) -> Thing? {
        let p = closeUpPoint(x, y)
        return closeUp?.items.filter { $0.rect.contains(p.x, p.y, margin: 2) }.min { $0.rect.w * $0.rect.h < $1.rect.w * $1.rect.h }?.thing
    }

    func closeUpPointerDown(_ x: Double, _ y: Double) {
        switch closeUp {
        case .piano:
            let p = closeUpPoint(x, y), n = Piano.hit(p.x, p.y)
            if let n { play(n) }
            drag = (x, y, n)
        case .scope: drag = (x, y, nil)
        case .desk, .shelf:
            guard let thing = closeUpItem(at: x, y) else { return }
            if typing { if thing == .keyboard || thing == .screen { typeCode() } } else { selection = thing; use(thing) }
        case nil: break
        }
    }
    func closeUpPointerMoved(_ x: Double, _ y: Double) {
        guard let d = drag else {
            if !typing, let thing = closeUpItem(at: x, y) { selection = thing }
            return
        }
        if closeUp == .scope {
            let k = viewport.density / CloseUp.frame(in: viewport).scale
            scope.x -= (x - d.x) * k
            scope.y -= (y - d.y) * k
            drag = (x, y, nil)
        } else if closeUp == .piano {
            let p = closeUpPoint(x, y)
            if let n = Piano.hit(p.x, p.y), n != d.note { drag = (x, y, n); play(n) }
        }
    }

    func play(_ semitone: Int) {
        let f = 261.63 * pow(2, Double(semitone) / 12)
        sound.start()
        sound.tone(f, f * 0.999, 1.2, 0.22, .triangle)
        sound.tone(f * 2, f * 2, 0.6, 0.05)
        sound.tone(f / 2, f / 2, 0.5, 0.05)
        piano.pressedUntil[semitone] = time + 0.2
        piano.lastName = Piano.names[semitone % 12]
        if semitone == Piano.song[piano.progress] {
            piano.progress += 1
            if piano.progress == Piano.song.count {
                piano.progress = 0
                after(0.7) { [unowned self] in sound.chime(); say("整首〈小星星〉彈完了，樓下的小朋友在拍手。") }
            }
        } else if semitone == Piano.song[0] { piano.progress = 1 }
    }

    func panScope(_ dt: Double) {
        let d = heldDirection
        scope.x += d.x * dt * 70
        scope.y += d.y * dt * 55
        scope.x = clamp(scope.x, 72, 328)
        scope.y = clamp(scope.y, 40, 150)
        for (i, s) in Scope.sights[house.timeOfDay.rawValue].enumerated() {
            let k = house.timeOfDay.rawValue * 3 + i
            guard !scope.seen.contains(k), hypot(s.x - scope.x, s.y - scope.y) < 20 else { continue }
            scope.seen.insert(k)
            sound.bell(1320, 0.05)
            say(s.text)
            if scope.seen.count == 9 { after(4.5) { [unowned self] in sound.chime(); say("天空的九樣東西全部找齊了。眼力真好。") } }
        }
    }
}
