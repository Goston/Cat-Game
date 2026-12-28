import SwiftUI

struct TitleView: View {
    let game: Game
    let size: CGSize

    private static let keys = [("W A S D", "走動"), ("Shift", "快跑"), ("E", "互動"), ("Q", "叫小紫"), ("T", "切換時段"), ("B", "圖鑑"), ("滑鼠", "點哪裡走哪裡")]

    var body: some View {
        let save = game.ui.progress
        VStack(spacing: 14) {
            Spacer(minLength: 0)
            Text("小紫躲貓貓")
                .pixelFont(fixed: size.height < 560 ? 60 : min(120, max(60, size.width * 0.12)))
                .pixelOutline(Palette.title, (Color(0xa5622f), [(0, 4)]), (Palette.outline, [(0, 8), (4, 0), (-4, 0), (0, -4)]))
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: "紫色小貓公仔小紫又不見了。牠最會躲，整個家都是牠的地盤。翻翻櫃子、拉開窗簾，找不到就叫牠一聲。")
                .pixelFont()
                .multilineTextAlignment(.center)
                .frame(maxWidth: 560)
            if save.end > 0 {
                HStack(spacing: 10) {
                    PixelIcon(name: "cat", width: 44, height: 42).accessibilityHidden(true)
                    Text(verbatim: "看過結局 \(save.end) 次" + (save.best > 0 ? "，最快 \(clockText(save.best))" : "")).pixelFont()
                }
                .foregroundStyle(Palette.title)
            }
            Button(save.readyToLeave ? "繼續" : save.cat > 0 || !save.seen.isEmpty ? "繼續找" : "開始找") { game.start() }
                .buttonStyle(WoodButtonStyle(padding: EdgeInsets(top: 4, leading: 26, bottom: 4, trailing: 26), minHeight: 64, scale: 4 / 3))
            WrappingRow(spacing: 20, lineSpacing: 8) {
                ForEach(Self.keys, id: \.0) { key, action in
                    HStack(spacing: 8) {
                        Text(key)
                            .foregroundStyle(Palette.ink)
                            .padding(.horizontal, 8)
                            .background(alignment: .top) { Palette.paper.background(alignment: .top) { Color(0xa5622f).offset(y: 3) } }
                        Text(action).foregroundStyle(Color(0xe9d3a4))
                    }
                    .pixelFont()
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .foregroundStyle(Palette.light)
        .padding(EdgeInsets(top: 20, leading: 16, bottom: 24, trailing: 16))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            LinearGradient(stops: [.init(color: Color(0x120c18).opacity(0.95), location: 0), .init(color: Color(0x120c18).opacity(0.78), location: 0.38), .init(color: Color(0x120c18).opacity(0), location: 0.78)],
                           startPoint: .bottom, endPoint: .top)
        }
    }
}

/// 一行放不下就換行、每行置中的排列。
struct WrappingRow: Layout {
    var spacing: Double, lineSpacing: Double
    var alignment = HorizontalAlignment.center

    private func lines(_ width: Double, _ subviews: Subviews) -> [(items: [(Int, CGSize)], width: Double, height: Double)] {
        var result: [(items: [(Int, CGSize)], width: Double, height: Double)] = []
        for i in subviews.indices {
            let s = subviews[i].sizeThatFits(.unspecified)
            if let last = result.last, last.width + spacing + s.width <= width {
                result[result.count - 1] = (last.items + [(i, s)], last.width + spacing + s.width, max(last.height, s.height))
            } else { result.append(([(i, s)], s.width, s.height)) }
        }
        return result
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let l = lines(proposal.width ?? .infinity, subviews)
        return CGSize(width: l.map(\.width).max() ?? 0, height: l.map(\.height).reduce(0, +) + lineSpacing * Double(max(0, l.count - 1)))
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for line in lines(bounds.width, subviews) {
            var x = alignment == .center ? bounds.minX + (bounds.width - line.width) / 2 : bounds.minX
            for (i, s) in line.items {
                subviews[i].place(at: CGPoint(x: x, y: y + (line.height - s.height) / 2), proposal: ProposedViewSize(s))
                x += s.width + spacing
            }
            y += line.height + lineSpacing
        }
    }
}
