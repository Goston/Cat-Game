import Observation

/// 遊戲提供給 SwiftUI 介面的狀態。遊戲只在內容改變時更新，避免每一格都重畫介面。
@Observable
final class Interface {
    enum Screen { case title, play, exit, ending }
    struct Tag: Equatable { var name, action: String; var x, y: Double }
    struct CloseUpBar: Equatable { var title, hint, exit: String }

    var screen = Screen.title
    var progress = SaveData()
    var timeOfDay = TimeOfDay.dusk
    var soundOn = true

    var banner = ""
    var bannerVisible = false
    var message = ""
    /// 對話框目前打出幾個字
    var messageLength = 0
    var messageVisible = false
    var tag: Tag?
    var closeUp: CloseUpBar?

    var bookOpen = false
    var bookTab = RoomID.study
    var resetArmed = false

    var fadeColor: RGB = 0x0c0710
    var fadeOpacity = 0.0
    var caption = ""
    var captionVisible = false
    var finaleVisible = false
}
