import CoreText
import Foundation

/// 點陣字型（Cubic 11 的子集），缺字時由系統字型補上。
enum PixelFont {
    private static let descriptor: CTFontDescriptor? = {
        guard let url = Bundle.main.url(forResource: "HousePixel", withExtension: "woff2"), let data = try? Data(contentsOf: url) else { return nil }
        return CTFontManagerCreateFontDescriptorFromData(data as CFData)
    }()
    static func font(_ size: Double) -> CTFont {
        let fallback = [CTFontDescriptorCreateWithNameAndSize("PingFangTC-Regular" as CFString, 0)]
        guard let descriptor else { return CTFontCreateWithName("PingFangTC-Regular" as CFString, size, nil) }
        let d = CTFontDescriptorCreateCopyWithAttributes(descriptor, [kCTFontCascadeListAttribute: fallback] as CFDictionary)
        return CTFontCreateWithFontDescriptor(d, size, nil)
    }
}

/// 把文字畫成素材並快取，供場景與特寫使用。
enum TextSprites {
    struct Text { let sprite: Sprite; let advance, inset: Double }
    private struct Key: Hashable { let text: String; let size: Double; let color: RGB }
    private static var cache: [Key: Text] = [:]

    static func sprite(_ text: String, size: Double, color: RGB) -> Text {
        let key = Key(text: text, size: size, color: color)
        if let t = cache[key] { return t }
        if cache.count > 3000 { cache.removeAll() } // 視窗大小改變後，舊尺寸的字不會再用到

        let font = PixelFont.font(size), inset = 2.0
        let ink = CGColor(srgbRed: Double(color.r) / 255, green: Double(color.g) / 255, blue: Double(color.b) / 255, alpha: 1)
        let string = NSAttributedString(string: text, attributes: [kCTFontAttributeName as NSAttributedString.Key: font, kCTForegroundColorAttributeName as NSAttributedString.Key: ink])
        let line = CTLineCreateWithAttributedString(string), advance = CTLineGetTypographicBounds(line, nil, nil, nil)
        // 上下對稱留白，讓素材的正中央就是文字的中線
        let ascent = jsRound(CTFontGetAscent(font)), descent = jsRound(CTFontGetDescent(font))
        var p = PixelBuffer(width: Int(advance.rounded(.up)) + Int(inset) * 2, height: Int(ascent + descent + inset * 2))
        p.data.withUnsafeMutableBytes { raw in
            guard let c = CGContext(data: raw.baseAddress, width: p.width, height: p.height, bitsPerComponent: 8, bytesPerRow: p.width * 4,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            c.setShouldSmoothFonts(false)
            c.textPosition = CGPoint(x: inset, y: descent + inset)
            CTLineDraw(line, c)
        }
        let t = Text(sprite: Sprite(p), advance: advance, inset: inset)
        cache[key] = t
        return t
    }
}
