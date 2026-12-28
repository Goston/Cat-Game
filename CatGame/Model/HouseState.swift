import Foundation

nonisolated enum TimeOfDay: Int, CaseIterable, Codable {
    case day, dusk, night
    var name: String { ["白天", "黃昏", "夜晚"][rawValue] }
    var next: TimeOfDay { TimeOfDay(rawValue: (rawValue + 1) % 3)! }
    /// 時鐘在這個時段開始的分鐘數
    var clockBase: Int { [10 * 60 + 30, 17 * 60 + 40, 23 * 60 + 10][rawValue] }
}

nonisolated enum Seat { case desk, sofa, bean, tub, bed }

/// 家裡所有會變動的狀態。時間欄位都是遊戲時間（秒）。
nonisolated struct HouseState {
    enum Washer { case closed, open, running }
    struct Lift { let icon: String; let start, end: Double }

    // 書房
    var studyDoorOpen = false
    /// 0 半開、1 拉開、2 全拉上；curtainWidth 是目前遮住的寬度
    var curtainStage = 0, curtainWidth = 18
    var deskRaised = false
    /// 0 桌布、1 程式碼、2 關閉
    var screenPage = 0, typedCount = 0
    var screenBarOn = true, deskFanOn = false
    /// 0 關、1 開、2 擺頭
    var fanMode = 0
    var fanAngle = 0.0, fanSwing = 0.0, fanSpeed = 0.0
    var airPurifierOn = true, cabinetOpen = false, drawersOpen = false, dryBoxOpen = false, matUnrolled = false, headphonesOn = false
    var cupLift = 0.0
    // 主臥
    var bedLampOn = false, wardrobeOpen = false, bedCurtainClosed = false
    // 客廳
    var tvChannel = 0
    var acOn = false, vinylPlaying = false, floorLampOn = false, livingCurtainClosed = false
    var feedUntil = 0.0
    // 陽台
    var washer = Washer.closed
    var washerDoneAt = 0.0, gustUntil = 0.0
    // 浴室
    var tubFilled = false, showerCurtainOpen = false
    // 餐廚
    var fridgeOpen = false, stoveOn = false, pendantOn = true
    var microwaveUntil = 0.0, stewReadyAt = 0.0, sinkUntil = 0.0
    // 玄關、走廊
    var shoeCabinetOpen = false, breakerOpen = false, nightLightOn = true, robotOut = false
    // 玩家與時間
    var timeOfDay = TimeOfDay.dusk
    var clockStart = Date()
    var outfit = 0, hatOn = false
    var wetUntil = 0.0
    var lift: Lift?
    var seat: Seat?

    /// 把可能藏著小紫的地方全部關好。
    mutating func closeHidingPlaces() {
        shoeCabinetOpen = false; fridgeOpen = false; drawersOpen = false; cabinetOpen = false; showerCurtainOpen = false
        dryBoxOpen = false; deskRaised = false; tubFilled = false
        curtainStage = 0; curtainWidth = 18; washer = .closed
    }

    /// 看完結局回到標題時的狀態；衣服、帽子與時鐘保留。
    mutating func resetForReplay() {
        let kept = self
        self = HouseState()
        (timeOfDay, clockStart, outfit, hatOn) = (kept.timeOfDay, kept.clockStart, kept.outfit, kept.hatOn)
        (fanAngle, fanSwing, fanSpeed) = (kept.fanAngle, kept.fanSwing, kept.fanSpeed)
    }
}

nonisolated enum Outfit {
    static let names = ["藍色連帽衣", "番茄紅毛衣", "森林綠外套", "鵝黃色雨衣", "薰衣草睡衣"]
}
