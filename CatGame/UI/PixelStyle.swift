import SwiftUI

extension Color {
    init(_ c: RGB) { self.init(.sRGB, red: Double(c.r) / 255, green: Double(c.g) / 255, blue: Double(c.b) / 255) }
}

/// 介面用色
enum Palette {
    static let ink = Color(0x4a2417), paper = Color(0xfbe7bd), accent = Color(0xa8431f), light = Color(0xfff1cf), title = Color(0xffe9b0), outline = Color(0x4b2419)
}

extension EnvironmentValues {
    /// 介面基本字級。點陣字以 12 像素為單位，所以依螢幕密度選 18 或 24 點。
    @Entry var pixelFontSize: Double = 18
}

/// 點陣素材轉成 SwiftUI 圖片
enum PixelImage {
    private static var cache: [String: NSImage] = [:]
    /// size 是整張圖片顯示時的大小（點）
    static func image(_ name: String, size: CGSize) -> Image {
        let key = "\(name)|\(size.width)|\(size.height)"
        let image = cache[key] ?? {
            let i = SpriteStore.shared[name].pixels().cgImage().map { NSImage(cgImage: $0, size: size) } ?? NSImage()
            cache[key] = i
            return i
        }()
        return Image(nsImage: image).interpolation(.none)
    }
}

struct PixelIcon: View {
    let name: String
    let width, height: Double
    var body: some View { PixelImage.image(name, size: CGSize(width: width, height: height)) }
}

/// 木框或紙張，九宮格縮放。edge 是邊框寬度。
struct PixelFrame: View {
    enum Material: String { case paper = "u.paper", wood = "u.wood" }
    let material: Material
    let edge: Double
    var body: some View {
        // 原圖 72×72，邊框佔 18 像素
        PixelImage.image(material.rawValue, size: CGSize(width: edge * 4, height: edge * 4))
            .resizable(capInsets: EdgeInsets(top: edge, leading: edge, bottom: edge, trailing: edge), resizingMode: .stretch)
    }
}

/// 套用點陣字型；scale 是相對於基本字級的倍數。
/// 含標點的句子請用 Text(verbatim:)，在地化字串會換成間距較寬的標點字形。
struct PixelFontModifier: ViewModifier {
    @Environment(\.pixelFontSize) private var base
    var scale = 1.0
    var fixed: Double?
    var leading = 1.5
    func body(content: Content) -> some View {
        let size = fixed ?? base * scale, font = PixelFont.font(size)
        content.font(Font(font)).lineSpacing(max(0, size * leading - CTFontGetAscent(font) - CTFontGetDescent(font)))
    }
}
extension View {
    func pixelFont(_ scale: Double = 1, leading: Double = 1.5) -> some View { modifier(PixelFontModifier(scale: scale, leading: leading)) }
    func pixelFont(fixed: Double, leading: Double = 1.1) -> some View { modifier(PixelFontModifier(fixed: fixed, leading: leading)) }

    /// 上色並加上沒有模糊的描邊：在指定的位移各疊一份。layers 由內而外。
    func pixelOutline(_ fill: Color, _ layers: (color: Color, offsets: [(Double, Double)])...) -> some View {
        foregroundStyle(fill).background {
            ZStack {
                ForEach(layers.indices.reversed(), id: \.self) { k in
                    ForEach(layers[k].offsets.indices, id: \.self) { i in
                        self.foregroundStyle(layers[k].color).offset(x: layers[k].offsets[i].0, y: layers[k].offsets[i].1)
                    }
                }
            }
            .accessibilityHidden(true)
        }
    }
}
enum Outline {
    static func cross(_ d: Double) -> [(Double, Double)] { [(d, 0), (-d, 0), (0, d), (0, -d)] }
    static func ring(_ d: Double) -> [(Double, Double)] { cross(d) + [(d - 1, d - 1), (1 - d, 1 - d), (d - 1, 1 - d), (1 - d, d - 1)] }
}

/// 滑鼠是否正停在某個按鈕上；遊戲畫面在按鈕底下，靠它決定要不要改游標。
enum ButtonHover { static var active = false }

/// 木牌按鈕
struct WoodButtonStyle: ButtonStyle {
    var edge = 12.0
    var padding = EdgeInsets(top: 0, leading: 6, bottom: 0, trailing: 6)
    var minHeight = 44.0
    var width: Double?
    var scale = 1.0
    var selected = false

    func makeBody(configuration: Configuration) -> some View { Plank(style: self, configuration: configuration) }

    private struct Plank: View {
        let style: WoodButtonStyle
        let configuration: Configuration
        @State private var hovering = false
        var body: some View {
            configuration.label
                .pixelFont(style.scale, leading: 1.2)
                .foregroundStyle(style.selected ? Palette.accent : Palette.light)
                .padding(style.padding)
                .padding(style.edge)
                .frame(width: style.width.map { CGFloat($0) })
                .frame(minHeight: style.minHeight)
                .background { PixelFrame(material: style.selected ? .paper : .wood, edge: style.edge) }
                .contentShape(.rect)
                .brightness(hovering ? 0.07 : 0)
                .offset(y: configuration.isPressed ? 2 : 0)
                .onHover { inside in
                    hovering = inside
                    ButtonHover.active = inside
                    (inside ? NSCursor.pointingHand : .arrow).set()
                }
                .onDisappear { if hovering { ButtonHover.active = false } }
        }
    }
}
extension ButtonStyle where Self == WoodButtonStyle {
    static var wood: WoodButtonStyle { WoodButtonStyle() }
    static func wood(edge: Double, horizontal: Double, minHeight: Double = 44, selected: Bool = false) -> WoodButtonStyle {
        WoodButtonStyle(edge: edge, padding: EdgeInsets(top: 0, leading: horizontal, bottom: 0, trailing: horizontal), minHeight: minHeight, selected: selected)
    }
    static func woodIcon(_ size: Double, edge: Double) -> WoodButtonStyle { WoodButtonStyle(edge: edge, padding: EdgeInsets(), minHeight: size, width: size) }
}
