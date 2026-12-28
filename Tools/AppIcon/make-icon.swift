// 以遊戲裡的小紫像素圖合成 App 圖示。
// 用法：swift Tools/AppIcon/make-icon.swift <圖集資料夾> <輸出資料夾>
import AppKit

let input = URL(filePath: CommandLine.arguments[1]), output = URL(filePath: CommandLine.arguments[2])
let atlas = NSBitmapImageRep(data: try Data(contentsOf: input.appending(path: "atlas.png")))!
let table = try JSONDecoder().decode([String: [Int]].self, from: Data(contentsOf: input.appending(path: "atlas.json")))
let space = CGColorSpace(name: CGColorSpace.sRGB)!

/// 格子圖：每一格就是一個像素，之後再以最近鄰放大
struct Grid {
    let size: Int
    var cells: [Int]
    init(_ size: Int) { self.size = size; cells = Array(repeating: 0, count: size * size) }
    mutating func rect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: Int) {
        for j in max(0, y)..<min(size, y + h) { for i in max(0, x)..<min(size, x + w) { cells[j * size + i] = c } }
    }
    mutating func disc(_ cx: Double, _ cy: Double, _ r: Double, _ c: Int) {
        for y in 0..<size { for x in 0..<size where hypot(Double(x) + 0.5 - cx, Double(y) + 0.5 - cy) <= r { cells[y * size + x] = c } }
    }
    func image() -> CGImage {
        var bytes: [UInt8] = []
        for c in cells { bytes += [UInt8(c >> 16 & 255), UInt8(c >> 8 & 255), UInt8(c & 255), 255] }
        return CGImage(width: size, height: size, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: size * 4, space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                       provider: CGDataProvider(data: Data(bytes) as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
    }
}

/// 32×32 格：小紫從抽屜後面探出頭，嘴巴以下藏起來。四周約 3 格會被圓角外框裁掉。
func fullArt() -> Grid {
    var g = Grid(32)
    // 黃昏的天空與夕陽
    for (i, c) in [0x2f2f73, 0x55408f, 0x8a4f97, 0xc0608a, 0xe77a70].enumerated() { g.rect(0, i == 0 ? 0 : 3 + i * 3, 32, 32, c) }
    for (x, y) in [(6, 7), (24, 5), (27, 10)] { g.rect(x, y, 1, 1, 0xfdf3c4) }
    g.disc(16, 16, 11, 0xfdca72)
    g.disc(16, 16, 9.8, 0xffe9a0)
    // 小紫的臉直接取自遊戲素材；讀原始位元組，避免色彩轉換讓顏色變淡
    let cat = table["cat"]!, left = 7, top = 6
    for y in 0..<12 { for x in 0..<17 {
        var p = [Int](repeating: 0, count: 4)
        atlas.getPixel(&p, atX: cat[0] + x, y: cat[1] + y)
        if p[3] > 128 { g.rect(left + x, top + y, 1, 1, p[0] << 16 | p[1] << 8 | p[2]) }
    } }
    // 放大後看得出來的細節：鼻子置中、兩眼對稱、內耳拉長
    g.rect(14, 17, 4, 1, 0xf3e9fb); g.rect(15, 16, 2, 1, 0xe07f98)
    g.rect(19, 15, 1, 1, 0x8d6fc0)
    for x in [11, 20] { g.rect(x, 9, 1, 2, 0xe6a5c4) }
    // 抽屜；臉的正下方有一段接觸陰影，前後關係才清楚
    g.rect(0, 18, 32, 1, 0xdda14c)
    g.rect(13, 18, 6, 1, 0x96551f)
    g.rect(0, 19, 32, 1, 0xbf7c30)
    g.rect(0, 20, 32, 1, 0x4b2419)
    g.rect(0, 21, 32, 11, 0x96551f)
    g.rect(7, 23, 18, 5, 0x6d3519)
    g.rect(8, 24, 16, 4, 0xbf7c30)
    g.rect(8, 24, 16, 1, 0xdda14c)
    g.rect(14, 25, 4, 1, 0xfdf3b4); g.rect(14, 26, 4, 1, 0xeab43c); g.rect(14, 27, 4, 1, 0x6d3519)
    // 搭在抽屜邊緣的兩隻手，白手套分出三趾
    for x in [8, 19] {
        g.rect(x, 18, 5, 5, 0x32204e); g.rect(x - 1, 19, 7, 3, 0x32204e)
        g.rect(x, 19, 5, 1, 0x8d6fc0); g.rect(x, 20, 5, 2, 0xf3e9fb)
        for t in [x + 1, x + 3] { g.rect(t, 21, 1, 1, 0x8d6fc0) }
    }
    return g
}

/// 16×16 格：給最小尺寸用，只留下認得出來的重點。
func smallArt() -> Grid {
    var g = Grid(16)
    for (i, c) in [0x8a4f97, 0xc0608a, 0xe77a70].enumerated() { g.rect(0, i * 3, 16, 16, c) }
    g.disc(8, 8, 6, 0xffe9a0)
    let outline = 0x3a214a, body = 0x8d6fc0, white = 0xf3e9fb
    g.rect(3, 4, 10, 6, outline); g.rect(3, 3, 3, 1, outline); g.rect(10, 3, 3, 1, outline); g.rect(4, 2, 1, 1, outline); g.rect(11, 2, 1, 1, outline)
    g.rect(4, 5, 8, 5, body); g.rect(4, 3, 1, 2, body); g.rect(11, 3, 1, 2, body); g.rect(5, 4, 1, 1, body); g.rect(10, 4, 1, 1, body)
    g.rect(5, 6, 2, 1, 0x2b1e10); g.rect(9, 6, 2, 1, 0x2b1e10)
    g.rect(6, 7, 4, 2, white); g.rect(7, 7, 2, 1, 0xe07f98)
    g.rect(0, 9, 16, 1, 0xdda14c); g.rect(0, 10, 16, 1, 0x4b2419); g.rect(0, 11, 16, 5, 0xbf7c30)
    for x in [4, 10] { g.rect(x, 9, 2, 2, white) }
    g.rect(7, 12, 2, 1, 0xfdf3b4)
    return g
}

/// 套上 macOS 圖示外框：1024 畫布中 824 的圓角方形與柔和陰影
func render(_ art: Grid, _ n: Int) -> CGImage {
    let c = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let k = Double(n) / 1024
    // 最小尺寸改用對齊像素的外框，邊緣才不會發虛
    let body = n == 16 ? CGRect(x: 1, y: 1, width: 14, height: 14) : CGRect(x: 100 * k, y: 100 * k, width: 824 * k, height: 824 * k), radius = n == 16 ? 3 : 185 * k
    let shape = CGPath(roundedRect: body, cornerWidth: radius, cornerHeight: radius, transform: nil)
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -10 * k), blur: 24 * k, color: CGColor(gray: 0, alpha: 0.35))
    c.addPath(shape); c.setFillColor(CGColor(srgbRed: 0.33, green: 0.25, blue: 0.56, alpha: 1)); c.fillPath()
    c.restoreGState()
    c.addPath(shape); c.clip()
    c.interpolationQuality = .none
    c.draw(art.image(), in: CGRect(x: 0, y: 0, width: n, height: n))
    return c.makeImage()!
}

let full = fullArt(), small = smallArt()
var entries: [String] = []
for points in [16, 32, 128, 256, 512] { for scale in [1, 2] {
    let n = points * scale, name = "icon-\(points)@\(scale)x.png", image = render(n == 16 ? small : full, n)
    try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!.write(to: output.appending(path: name))
    entries.append(#"    { "filename" : "\#(name)", "idiom" : "mac", "scale" : "\#(scale)x", "size" : "\#(points)x\#(points)" }"#)
} }
let json = "{\n  \"images\" : [\n" + entries.joined(separator: ",\n") + "\n  ],\n  \"info\" : { \"author\" : \"xcode\", \"version\" : 1 }\n}\n"
try json.replacingOccurrences(of: "\n", with: "\r\n").write(to: output.appending(path: "Contents.json"), atomically: true, encoding: .utf8)
