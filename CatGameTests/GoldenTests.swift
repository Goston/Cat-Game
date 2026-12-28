import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import CatGame

/// 與網頁版的基準圖逐像素比對。
@Suite(.serialized)
struct GoldenTests {
    struct Difference { let within3: Double; let average: Double; let worst: Int }

    static func compare(_ a: PixelBuffer, _ b: PixelBuffer) -> Difference {
        var close = 0, sum = 0, worst = 0
        for i in stride(from: 0, to: a.data.count, by: 4) {
            var m = 0
            for c in 0..<3 { let d = abs(Int(a.data[i + c]) - Int(b.data[i + c])); m = max(m, d); sum += d }
            if m <= 3 { close += 1 }
            worst = max(worst, m)
        }
        let n = a.width * a.height
        return Difference(within3: Double(close) / Double(n), average: Double(sum) / Double(n * 3), worst: worst)
    }

    /// 設定 GOLDEN_OUTPUT 後，會把實際畫面與差異圖存下來供人工檢查。
    static let output = ProcessInfo.processInfo.environment["GOLDEN_OUTPUT"].map { URL(filePath: $0) }

    static func save(_ p: PixelBuffer, _ name: String) {
        guard let output, let image = p.cgImage() else { return }
        try? FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        guard let d = CGImageDestinationCreateWithURL(output.appending(path: name + ".png") as CFURL, UTType.png.identifier as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(d, image, nil)
        CGImageDestinationFinalize(d)
    }

    @Test("畫面與網頁版一致", arguments: SceneFixture.names)
    func matchesWeb(_ name: String) throws {
        let expected = try PixelBuffer(contentsOf: SceneFixture.resource(name, "png"))
        let actual = try #require(try FrameRenderer(game: SceneFixture(name).makeGame()).snapshot())
        try #require(actual.width == expected.width && actual.height == expected.height)
        let d = Self.compare(actual, expected)
        print(String(format: "GOLDEN %@ %.4f %.3f %d", name, d.within3 * 100, d.average, d.worst))
        if Self.output != nil {
            Self.save(actual, name)
            var diff = PixelBuffer(width: actual.width, height: actual.height)
            for i in stride(from: 0, to: diff.data.count, by: 4) {
                for c in 0..<3 { diff.data[i + c] = UInt8(min(255, abs(Int(actual.data[i + c]) - Int(expected.data[i + c])) * 8)) }
                diff.data[i + 3] = 255
            }
            Self.save(diff, name + "-diff")
        }
        // 這一格網頁版的太陽有瀏覽器反鋸齒造成的細條紋，原生版沒有，所以標準略低
        let threshold = name == "ending-15.2" ? 0.99 : 0.995
        #expect(d.within3 >= threshold, "只有 \(d.within3 * 100)% 的像素相符，最大差 \(d.worst)")
    }
}
