import SwiftUI

/// 遊戲中的按鈕、標籤與對話框。
struct HUDView: View {
    let game: Game
    let size: CGSize
    @State private var messageHeight = 0.0

    var body: some View {
        let ui = game.ui
        ZStack {
            if let bar = ui.closeUp {
                closeUpBar(bar).padding(8).frame(maxHeight: .infinity, alignment: .top)
            } else {
                buttons.padding(8).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                if ui.progress.readyToLeave {
                    Button { game.walkToDoor() } label: { Text(verbatim: "去大門，看結局") }
                        .buttonStyle(.wood(edge: 9, horizontal: 4))
                        .padding(8)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                }
                Text(ui.banner)
                    .pixelFont(5 / 3, leading: 1)
                    .pixelOutline(Palette.title, (Palette.outline, Outline.cross(3)))
                    .opacity(ui.bannerVisible && game.ui.screen == .play ? 1 : 0)
                    .animation(.easeInOut(duration: 0.4), value: ui.bannerVisible)
                    .padding(.top, 64)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .allowsHitTesting(false)
                callButton
                    // 視窗較窄時，讓位給對話框
                    .offset(y: size.width <= 1000 && ui.messageVisible ? -18 - messageHeight : 0)
                    .animation(.easeInOut(duration: 0.2), value: ui.messageVisible)
                    .padding(EdgeInsets(top: 0, leading: 0, bottom: 12, trailing: 10))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                if let tag = ui.tag { TagView(tag: tag, size: size) { if let t = game.target { game.use(t.thing) } } }
            }
            messageBox.padding(.bottom, 12).frame(maxHeight: .infinity, alignment: .bottom).allowsHitTesting(false)
        }
    }

    private var buttons: some View {
        let ui = game.ui, t = ui.timeOfDay
        return HStack(spacing: 4) {
            Button { game.sound.start(); game.setTimeOfDay(t.next) } label: { PixelIcon(name: "u.tod\(t.rawValue)", width: 28, height: 28) }
                .help("\(t.name)（T 切換）")
                .accessibilityLabel("現在是\(t.name)，按一下換成\(t.next.name)")
            Button { game.openBook(true) } label: { PixelIcon(name: "u.book", width: 28, height: 28) }
                .help("圖鑑 \(ui.progress.seen.count)/\(Catalog.items.count)（B）")
                .accessibilityLabel("圖鑑與紀錄")
            Button { game.toggleSound() } label: { PixelIcon(name: ui.soundOn ? "u.snd1" : "u.snd0", width: 28, height: 28) }
                .help(ui.soundOn ? "聲音開" : "聲音關")
                .accessibilityLabel(ui.soundOn ? "聲音開，按一下靜音" : "已靜音，按一下開啟聲音")
        }
        .buttonStyle(.woodIcon(44, edge: 7))
    }

    private var callButton: some View {
        let save = game.ui.progress
        return Button { game.callCat() } label: { PixelIcon(name: "cat", width: 44, height: 42) }
            .buttonStyle(.woodIcon(64, edge: 8))
            .overlay(alignment: .bottomTrailing) {
                if !save.allCatsFound {
                    Text("\(save.cat)/\(SaveData.spotCount)")
                        .pixelFont(leading: 1.1)
                        .fixedSize()
                        .foregroundStyle(Palette.accent)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background { Palette.paper.padding(-2).background(Palette.outline.padding(-2)).padding(2) }
                        .border(Palette.outline, width: 2)
                        .offset(x: 6, y: 9)
                        .allowsHitTesting(false)
                }
            }
            .help("叫小紫（Q）")
            .accessibilityLabel(save.allCatsFound ? "叫小紫過來" : "叫小紫，已找到 \(save.cat) 次，共 \(SaveData.spotCount) 次")
    }

    private func closeUpBar(_ bar: Interface.CloseUpBar) -> some View {
        HStack(spacing: 10) {
            HStack(spacing: 10) {
                Text(bar.title).foregroundStyle(Palette.accent)
                Text(bar.hint).foregroundStyle(Palette.ink)
            }
            .pixelFont(leading: 1.3)
            .lineLimit(1)
            .padding(10)
            .background { PixelFrame(material: .paper, edge: 12) }
            Button(bar.exit) { game.exitCloseUp() }.buttonStyle(.wood)
        }
    }

    /// 逐字出現的對話框；先用完整文字撐出高度，打字時就不會跳動
    private var messageBox: some View {
        let ui = game.ui
        return Text(ui.message)
            .hidden()
            .overlay(alignment: .topLeading) { Text(ui.message.prefix(ui.messageLength)) }
            .pixelFont(leading: 1.4)
            .foregroundStyle(Palette.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(EdgeInsets(top: 2, leading: 6, bottom: 2, trailing: 6))
            .padding(15)
            .background { PixelFrame(material: .paper, edge: 18) }
            .frame(width: min(720, size.width - 20))
            .onGeometryChange(for: Double.self) { $0.size.height } action: { messageHeight = $0 }
            .opacity(ui.messageVisible ? 1 : 0)
            .animation(.easeInOut(duration: 0.25), value: ui.messageVisible)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(ui.message)
            .accessibilityHidden(!ui.messageVisible)
    }
}

/// 浮在物品上方的名稱與動作，會自動留在畫面內。
private struct TagView: View {
    let tag: Interface.Tag
    let size: CGSize
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(tag.name).foregroundStyle(Palette.ink)
                Text(verbatim: "E \(tag.action)").foregroundStyle(Palette.accent)
            }
            .pixelFont(leading: 1.2)
            .fixedSize()
            .padding(EdgeInsets(top: 8, leading: 10, bottom: 8, trailing: 10))
            .background { PixelFrame(material: .paper, edge: 9) }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .visualEffect { [tag, size] content, box in
            content.offset(x: clamp(tag.x - box.size.width / 2, 10, max(10, size.width - box.size.width - 10)).rounded(),
                           y: clamp(tag.y - box.size.height, 64, max(64, size.height - 130)).rounded())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
