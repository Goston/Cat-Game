import Foundation

/// 遊戲本體：持有所有狀態並推進時間。各種行為分散在同資料夾的擴充檔。
final class Game {
    enum Mode { case title, play, sleep, exit, ending, wait }

    struct Player {
        var x = 640.0, y = 458.0
        var facing = Facing.up
        /// 走路動畫：累計距離、目前腳步格、距離上次腳步聲多遠、左右腳
        var walked = 0.0, step = 0, sinceStep = 0.0, side = 1.0
        /// 三個時段的窗光照到身上的程度
        var exposure = [0.0, 0.0, 0.0]
    }
    struct Robot { var x = 504.0, y = 268.0, direction = -1.0 }
    struct Particle {
        let kind: ParticleKind
        var x, y, vx, vy: Double
        var gravity = 0.0, life = 1.2, age = 0.0
    }
    enum ParticleKind: String { case heart, star, note, zz, puff, dust, leaf, drop }
    struct Bubble {
        enum Anchor { case me, pet, world(Double, Double) }
        let anchor: Anchor
        let text: String
        let expires: Double
    }
    struct Confetti { var x, y: Double; let speed, phase: Double; let color: RGB }
    struct Footprint { let x, y: Double; let vertical: Bool; let expires: Double }
    struct Fish { var x, y, v: Double; let colors: (RGB, RGB); let speed: Double }
    /// 抓到小紫時跳起來轉圈的動畫
    struct Hop { let x, y: Double; var t = 0.0; let last: Bool }
    struct Pointer { var x, y: Double; let startX, startY, time: Double; var dragging = false }

    // MARK: 狀態

    let ui = Interface()
    let sound: GameAudio
    private let defaults: UserDefaults?
    let placements = Placement.all()
    let solids: [Rect]

    var mode = Mode.title
    var time = 0.0
    var house = HouseState()
    var save: SaveData
    var me = Player()
    var pet = Pet()
    var robot = Robot()
    var room = RoomID.entry
    /// 系統要求減少動態效果
    var calm = false

    /// 各房間大燈的開關（0 或 1）與漸變後的亮度
    var lights: [RoomID: Double] = Game.initialLights
    var lightLevel: [RoomID: Double] = Game.initialLights
    static let initialLights: [RoomID: Double] = [.study: 1, .hall: 1, .entry: 1, .bed: 0, .living: 0, .bath: 0, .kit: 0, .balc: 0]
    /// 白天、黃昏、夜晚的比重，切換時段時漸變
    var skyWeights = [0.0, 1.0, 0.0]
    /// 疊圖時目前畫的是哪個時段
    var skyIndex = 1

    var particles: [Particle] = [], bubbles: [Bubble] = [], confetti: [Confetti] = [], footprints: [Footprint] = [], food: [Point] = []
    /// 三條橘色、一條藍色
    var fishes: [Fish] = [
        Fish(x: 810, y: 204, v: -1, colors: (0xf07a2a, 0xffc27a), speed: 0.7),
        Fish(x: 818, y: 208, v: 1, colors: (0xf07a2a, 0xffc27a), speed: 0.83),
        Fish(x: 826, y: 212, v: -1, colors: (0xf07a2a, 0xffc27a), speed: 0.96),
        Fish(x: 834, y: 216, v: 1, colors: (0x4f8fe0, 0xa9d0ff), speed: 1.09),
    ]
    var hop: Hop?
    var shakeUntil: [Thing: Double] = [:]

    // 移動與互動
    var held: Set<UInt16> = []
    var target: Target?
    var path: [Point]?
    var arrival: Arrival?
    var goal: Point?
    var pointer: Pointer?
    var nextCallTime = 0.0
    var bannerUntil = 0.0

    // 特寫
    var closeUp: CloseUp?
    var typing = false
    var selection: Thing?
    var piano = Piano()
    var scope = Scope()
    var drag: (x: Double, y: Double, note: Int?)?
    var screenNumber = "0.0173", screenNumberClock = 0.0, screenNumberNext = 0.0

    // 結局
    var exitTime = 0.0
    var ending: Ending?

    /// 畫面大小與鏡頭
    var viewport = Viewport()

    private var timers: [(at: Double, action: () -> Void)] = []
    private var clock = 0.0
    private var tweens: [String: Tween] = [:]
    private struct Tween { let from, to, duration: Double; let apply: (Double) -> Void; var t = 0.0 }

    init(defaults: UserDefaults?, sound: GameAudio) {
        self.defaults = defaults
        self.sound = sound
        solids = placements.compactMap(\.solid) + House.frameSolids
        save = defaults.map(SaveData.load(from:)) ?? SaveData()
        house.outfit = save.out
        house.hatOn = save.hat
        refreshProgress()
    }

    // MARK: 時間

    /// 推進一格；elapsed 是距離上一格的實際秒數。
    func advance(_ elapsed: Double) {
        let dt = min(0.05, max(0, elapsed)), before = time
        time += dt
        clock += min(1, max(0, elapsed))
        runTimers()
        step(dt)
        updateMessage()
        moveCamera() // 先移動鏡頭，標籤才會和這一格的畫面對齊
        updateTag()
        updateCloseUpBar()
        if ui.bannerVisible, time > bannerUntil { ui.bannerVisible = false }
        if Int(time) != Int(before), mode == .play {
            refreshProgress()
            if Int(time) % 10 == 0 { keep() }
        }
    }

    /// 過一段時間後執行，取代網頁版的 setTimeout。
    func after(_ seconds: Double, _ action: @escaping () -> Void) { timers.append((clock + seconds, action)) }
    /// 每隔一段時間執行一次，共 n 次。
    func burst(_ n: Int, every seconds: Double, _ action: @escaping (Int) -> Void) { for i in 0..<n { after(Double(i) * seconds) { action(i) } } }

    private func runTimers() {
        let due = timers.enumerated().filter { $0.element.at <= clock }.sorted { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }
        guard !due.isEmpty else { return }
        timers.removeAll { $0.at <= clock }
        for t in due { t.element.action() }
    }

    /// 平滑改變一個數值；同名的動畫會被取代。
    func tween(_ key: String, _ from: Double, _ to: Double, _ duration: Double, _ apply: @escaping (Double) -> Void) {
        tweens[key] = Tween(from: from, to: to, duration: calm ? 0.01 : duration, apply: apply)
    }
    func runTweens(_ dt: Double) {
        for (k, var a) in tweens {
            a.t += dt
            let u = min(1, a.t / a.duration)
            a.apply(lerp(a.from, a.to, u * u * (3 - 2 * u)))
            tweens[k] = u >= 1 ? nil : a
        }
    }

    /// 以固定速度循環的動畫格
    func frame(_ rate: Double, _ count: Int) -> Int { Int((time * rate).rounded(.down)) % count }

    // MARK: 存檔與介面同步

    func keep() { if let defaults { save.store(in: defaults) } }
    func refreshProgress() { if ui.progress != save { ui.progress = save } }
    func isLit(_ r: RoomID) -> Bool { lights[r, default: 0] > 0 }

    /// 對話框：逐字出現，過一會自動收起。
    func say(_ text: String) {
        ui.message = text
        ui.messageVisible = true
        ui.messageLength = calm ? text.count : 0
        messageStart = clock
    }
    private var messageStart = 0.0
    private func updateMessage() {
        guard ui.messageVisible else { return }
        let total = ui.message.count, shown = min(total, Int((clock - messageStart) / 0.028))
        if shown > ui.messageLength {
            for i in ui.messageLength + 1...shown where i % 3 == 1 && total < 90 { sound.tone(520 + .random(in: 0..<60), 500, 0.025, 0.018, .square) }
            ui.messageLength = shown
        }
        if clock - messageStart > 2.8 + Double(total) * 0.15 { ui.messageVisible = false }
    }

    /// 畫面上方短暫出現的大字
    func banner(_ text: String) {
        ui.banner = text
        ui.bannerVisible = true
        bannerUntil = time + 1.7
    }
}
