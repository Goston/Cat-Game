import SwiftUI

/// 居家圖鑑：依房間列出看過的東西。
struct BookView: View {
    let game: Game

    var body: some View {
        let ui = game.ui, save = ui.progress, total = Catalog.items.count
        ZStack {
            Color(0x100916).opacity(0.72).contentShape(.rect).onTapGesture { game.openBook(false) }
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("居家圖鑑").pixelFont(4 / 3, leading: 1.2).foregroundStyle(Palette.accent).accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button("關閉") { game.openBook(false) }.buttonStyle(.wood)
                }
                Text(verbatim: (save.allCatsFound ? "小紫找齊了" : "小紫 \(save.cat)/\(SaveData.spotCount)") + "　用時 \(clockText(save.t))" + (save.best > 0 ? "　最快 \(clockText(save.best))" : ""))
                    .foregroundStyle(Color(0x7c2f1a))
                WrappingRow(spacing: 4, lineSpacing: 4, alignment: .leading) {
                    ForEach(RoomID.allCases, id: \.self) { room in
                        let items = Catalog.items(in: room), selected = ui.bookTab == room
                        Button("\(room.name) \(items.count { save.seen.contains($0.thing) })/\(items.count)") { ui.bookTab = room }
                            .buttonStyle(.wood(edge: 9, horizontal: 2, selected: selected))
                            .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(Catalog.items(in: ui.bookTab), id: \.thing) { ItemRow(item: $0, seen: save.seen.contains($0.thing)) }
                    }
                    .padding(.trailing, 8)
                }
                .id(ui.bookTab)
                HStack(alignment: .center, spacing: 10) {
                    Text(verbatim: save.readyToLeave ? "都完成了。打開玄關的大門，就能看結局"
                        : !save.catalogComplete ? "還有 \(total - save.seen.count) 件沒看過。看完再找齊小紫，就能打開大門看結局"
                        : "圖鑑看完了。\(save.missing())，就能打開大門看結局")
                    Spacer()
                    if save.allCatsFound { Button("再玩一局") { game.openBook(false); game.newRound() }.buttonStyle(.wood) }
                    Button(ui.resetArmed ? "再按一次確定重來" : "重新開始") { game.resetAll() }.buttonStyle(.wood)
                }
            }
            .pixelFont()
            .foregroundStyle(Palette.ink)
            .padding(15)
            .background { PixelFrame(material: .paper, edge: 18) }
            .frame(maxWidth: 820, maxHeight: 720)
            .padding(10)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("居家圖鑑")
        }
    }
}

private struct ItemRow: View {
    let item: Item
    let seen: Bool
    @Environment(\.pixelFontSize) private var fontSize

    var body: some View {
        VStack(spacing: 8) {
            Line().stroke(Color(0xd9b57d), style: StrokeStyle(lineWidth: 3, lineCap: .butt, dash: [3, 3])).frame(height: 3)
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(item.name).foregroundStyle(Color(seen ? 0x7c2f1a : 0x8a6a45)).frame(width: fontSize * 7, alignment: .leading)
                Text(verbatim: seen ? item.text : "還沒看過").foregroundStyle(seen ? Palette.ink : Color(0x8a6a45)).frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.bottom, 8)
        }
        .accessibilityElement(children: .combine)
    }
    private nonisolated struct Line: Shape {
        func path(in r: CGRect) -> Path { Path { $0.move(to: CGPoint(x: 0, y: r.midY)); $0.addLine(to: CGPoint(x: r.maxX, y: r.midY)) } }
    }
}
