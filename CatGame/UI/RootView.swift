import SwiftUI

/// 遊戲畫面加上各層介面。
struct RootView: View {
    let game: Game
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let ui = game.ui
        GeometryReader { space in
            ZStack {
                GameView(game: game)
                switch ui.screen {
                case .title: TitleView(game: game, size: space.size)
                case .play: HUDView(game: game, size: space.size)
                case .exit: EmptyView()
                case .ending: EndingView(game: game, size: space.size)
                }
                if ui.bookOpen { BookView(game: game) }
                Color(ui.fadeColor)
                    .opacity(ui.fadeOpacity)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.5), value: ui.fadeOpacity)
                    .allowsHitTesting(false)
            }
            .environment(\.pixelFontSize, displayScale < 1.4 && space.size.width >= 900 ? 24 : 18)
        }
        .background(Color(0x120c18))
        .onChange(of: reduceMotion, initial: true) { game.calm = reduceMotion }
        // 讓螢幕報讀器唸出對話
        .onChange(of: ui.message) { AccessibilityNotification.Announcement(ui.message).post() }
    }
}
