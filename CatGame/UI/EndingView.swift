import SwiftUI

/// 結局的字幕與「完」。
struct EndingView: View {
    let game: Game
    let size: CGSize

    var body: some View {
        let ui = game.ui
        ZStack {
            Text(verbatim: ui.caption)
                .pixelFont(4 / 3)
                .multilineTextAlignment(.center)
                .pixelOutline(Palette.light, (Color(0x2a1518), Outline.ring(3)))
                .opacity(ui.captionVisible ? 1 : 0)
                .animation(.easeInOut(duration: 0.5), value: ui.captionVisible)
                .padding(.top, size.height * 0.09)
                .frame(maxHeight: .infinity, alignment: .top)
            if ui.finaleVisible {
                VStack(spacing: 10) {
                    Text("小紫躲貓貓").pixelFont(fixed: min(96, max(48, size.width * 0.1))).pixelOutline(Palette.title, (Color(0x2a1518), Outline.ring(3)))
                    Text(verbatim: "完　謝謝你陪小紫玩。").pixelFont(4 / 3).pixelOutline(Palette.light, (Color(0x2a1518), Outline.ring(3)))
                }
                .padding(.top, size.height * 0.09)
                .frame(maxHeight: .infinity, alignment: .top)
            }
            Button("跳過") { game.backToTitle() }
                .buttonStyle(.wood)
                .padding(12)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        }
        .foregroundStyle(Palette.light)
        .onChange(of: ui.caption) { AccessibilityNotification.Announcement(ui.caption).post() }
    }
}
