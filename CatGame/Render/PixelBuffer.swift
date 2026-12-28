import CoreGraphics
import Foundation
import ImageIO

/// CPU 端的點陣畫布：RGBA、預乘 Alpha、原點在左上角。
nonisolated struct PixelBuffer {
    let width, height: Int
    var data: [UInt8]

    init(width: Int, height: Int) {
        self.width = width
        self.height = height
        data = [UInt8](repeating: 0, count: width * height * 4)
    }

    /// 讀取 PNG。數值直接視為 sRGB，不做色彩轉換。
    init(contentsOf url: URL) throws {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil), let image = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
            throw CocoaError(.fileReadCorruptFile, userInfo: [NSURLErrorKey: url])
        }
        self.init(width: image.width, height: image.height)
        let space = image.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!
        data.withUnsafeMutableBytes { raw in
            let ctx = CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            ctx?.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    func cgImage() -> CGImage? {
        guard let provider = CGDataProvider(data: Data(data) as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                       space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }

    func alpha(_ x: Int, _ y: Int) -> Int {
        x >= 0 && y >= 0 && x < width && y < height ? Int(data[(y * width + x) * 4 + 3]) : 0
    }

    /// 直接寫入一個像素（傳入未預乘的顏色）。
    mutating func set(_ x: Int, _ y: Int, _ c: RGB, alpha a: Double = 1) {
        guard x >= 0, y >= 0, x < width, y < height else { return }
        let i = (y * width + x) * 4, a = clamp(a, 0, 1)
        data[i] = UInt8(jsRound(Double(c.r) * a)); data[i + 1] = UInt8(jsRound(Double(c.g) * a)); data[i + 2] = UInt8(jsRound(Double(c.b) * a))
        data[i + 3] = UInt8(jsRound(255 * a))
    }

    /// 以 source-over 疊上一個像素。
    mutating func blend(_ x: Int, _ y: Int, _ c: RGB, alpha a: Double) {
        guard x >= 0, y >= 0, x < width, y < height, a > 0 else { return }
        let i = (y * width + x) * 4, k = 1 - a
        data[i] = UInt8(clamp(jsRound(Double(c.r) * a + Double(data[i]) * k), 0, 255))
        data[i + 1] = UInt8(clamp(jsRound(Double(c.g) * a + Double(data[i + 1]) * k), 0, 255))
        data[i + 2] = UInt8(clamp(jsRound(Double(c.b) * a + Double(data[i + 2]) * k), 0, 255))
        data[i + 3] = UInt8(clamp(jsRound(255 * a + Double(data[i + 3]) * k), 0, 255))
    }

    /// 複製另一張圖的一列像素（可縮放亮度，用於倒影）。
    mutating func copyRow(from src: PixelBuffer, row sy: Int, toX dx: Int, row dy: Int, alpha a: Double = 1) {
        guard sy >= 0, sy < src.height, dy >= 0, dy < height else { return }
        for x in 0..<src.width where dx + x >= 0 && dx + x < width {
            let s = (sy * src.width + x) * 4, d = (dy * width + dx + x) * 4, k = 1 - Double(src.data[s + 3]) / 255 * a
            for c in 0..<4 { data[d + c] = UInt8(clamp(jsRound(Double(src.data[s + c]) * a + Double(data[d + c]) * k), 0, 255)) }
        }
    }

    func mirrored() -> PixelBuffer {
        var m = PixelBuffer(width: width, height: height)
        for y in 0..<height { for x in 0..<width { for c in 0..<4 { m.data[(y * width + width - 1 - x) * 4 + c] = data[(y * width + x) * 4 + c] } } }
        return m
    }
}
