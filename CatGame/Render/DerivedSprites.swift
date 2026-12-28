import Foundation

/// 有序抖動用的 4×4 門檻
let ditherMatrix = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5].map { Double($0) / 16 }
private func dither(_ x: Int, _ y: Int) -> Double { ditherMatrix[(y & 3) * 4 + (x & 3)] }

/// 影子：高度壓縮、傾斜、透明度與顏色隨時段改變。
struct ShadowStyle {
    let squash, slant, alpha: Double
    let color: RGB
    static let all = [
        ShadowStyle(squash: 0.2, slant: 0.13, alpha: 0.20, color: 0x2a1030),
        ShadowStyle(squash: 0.42, slant: 0.46, alpha: 0.30, color: 0x3d1030),
        ShadowStyle(squash: 0.12, slant: 0.05, alpha: 0.30, color: 0x160824),
    ]
}

/// 由素材剪影即時算出的圖片，每種只算一次。
extension Sprite {
    /// 倒影：上下顛倒，越遠越淡
    var reflection: Sprite {
        derive("reflection") { src in
            let h = min(18, src.height - 2)
            var out = PixelBuffer(width: src.width, height: h)
            for j in 0..<h { out.copyRow(from: src, row: src.height - 2 - j, toX: 0, row: j, alpha: pow(1 - Double(j) / Double(h), 1.3)) }
            return out
        }
    }

    func shadow(_ t: Int) -> Sprite {
        derive("shadow\(t)") { src in
            let s = ShadowStyle.all[t], h = src.height - 2, rows = max(3, Int(jsRound(Double(h) * s.squash)))
            var out = PixelBuffer(width: src.width + Int((Double(h) * s.slant).rounded(.up)) + 1, height: rows)
            for j in 0..<rows {
                let q = Double(j) / s.squash, shift = Int(jsRound(q * s.slant)), row = max(0, h - Int(q)), fade = Double(j) / Double(rows)
                for x in 0..<src.width {
                    let a = src.alpha(x, row), X = shift + x
                    // 遠端用抖動淡出
                    if a > 0, X < out.width, fade <= 0.45 || dither(X, j) >= (fade - 0.45) * 1.5 { out.set(X, j, s.color, alpha: Double(a) / 255) }
                }
            }
            return out
        }
    }

    /// 黃昏、夜晚的整體色調（0 白天、1 黃昏、2 夜晚、3 夜晚的主角）
    func tinted(_ t: Int) -> Sprite {
        guard t > 0 else { return self }
        return derive("tint\(t)") { src in
            let c: RGB = [0xffffff, 0xefa88e, 0x555ca8, 0x969be2][t]
            var out = src
            for i in stride(from: 0, to: out.data.count, by: 4) where out.data[i + 3] > 0 {
                out.data[i] = UInt8(jsRound(Double(out.data[i]) * Double(c.r) / 255))
                out.data[i + 1] = UInt8(jsRound(Double(out.data[i + 1]) * Double(c.g) / 255))
                out.data[i + 2] = UInt8(jsRound(Double(out.data[i + 2]) * Double(c.b) / 255))
            }
            return out
        }
    }

    /// 選取時的黃色外框，四周各多一個像素
    var halo: Sprite {
        derive("halo") { src in
            var out = PixelBuffer(width: src.width + 2, height: src.height + 2)
            for y in 0..<out.height {
                for x in 0..<out.width where src.alpha(x - 1, y - 1) <= 60 {
                    if [(1, 0), (-1, 0), (0, 1), (0, -1)].contains(where: { src.alpha(x - 1 + $0.0, y - 1 + $0.1) > 200 }) { out.set(x, y, 0xffec96) }
                }
            }
            return out
        }
    }

    /// 被窗光照亮的樣子：靠窗那側有一道亮邊。tint 為真時是染色用，否則是提亮用。
    func lit(_ t: Int, tint: Bool) -> Sprite {
        derive("lit\(t)\(tint)") { src in
            let k = SunBeam.dodgeTone[t], c = SunBeam.tone(t, tint: tint)
            let color = tint ? c : RGB(Int(jsRound(lerp(Double(c.r), 255 * k, 0.4))), Int(jsRound(lerp(Double(c.g), 255 * k, 0.4))), Int(jsRound(lerp(Double(c.b), 255 * k, 0.4))))
            let dx = SunBeam.all[t].slant > 0 ? -1 : 1, w = src.width
            func solid(_ x: Int, _ y: Int) -> Bool { src.alpha(x, y) > 120 }
            var out = PixelBuffer(width: w, height: src.height)
            for y in 0..<src.height {
                for x in 0..<w where solid(x, y) {
                    let edge = !solid(x + dx, y) || !solid(x, y - 1)
                    let rim = !edge && (!solid(x + dx * 2, y) || !solid(x, y - 2) || !solid(x + dx, y - 1))
                    let side = dx < 0 ? 1 - Double(x) / Double(w) : Double(x) / Double(w)
                    let a = tint ? (edge ? 24 : rim ? 235 : jsRound(10 + 34 * side)) : (edge ? 60 : rim ? 255 : jsRound(105 + 110 * side))
                    out.set(x, y, color, alpha: a / 255)
                }
            }
            return out
        }
    }
}

extension SunBeam {
    /// 提亮的強度
    static let dodgeTone = [0.30, 0.42, 0.42]
    static func tone(_ t: Int, tint: Bool) -> RGB {
        let c = all[t].color, k = dodgeTone[t]
        return tint ? c : RGB(Int(jsRound(Double(c.r) * k)), Int(jsRound(Double(c.g) * k)), Int(jsRound(Double(c.b) * k)))
    }

    private static var beams: [String: Sprite] = [:]
    /// 落在地板上的光柱
    static func sprite(width w: Int, _ t: Int, framed: Bool, tint: Bool) -> Sprite {
        let key = "\(w)|\(t)|\(framed)|\(tint)"
        if let s = beams[key] { return s }
        let b = all[t], color = tone(t, tint: tint), l = Double(b.length)
        var p = PixelBuffer(width: Int((Double(w) + abs(b.slant) * l).rounded(.up)), height: b.length)
        for j in 0..<b.length {
            let y = Double(j)
            if framed, y >= l * 0.44, y < l * 0.44 + 3 { continue }
            let o = Int(jsRound(b.slant > 0 ? y * b.slant : (l - y) * -b.slant)), a = pow(1 - y / l, 0.8)
            for i in 0..<w where !(framed && (i == w >> 1 || i == (w >> 1) - 1)) {
                let v = (a * (i < 1 || i > w - 2 ? 0.55 : 1) * 8 + dither(i + o, j) * 0.9).rounded(.down) / 8
                if v > 0 { p.set(o + i, j, color, alpha: min(1, v)) }
            }
        }
        let s = Sprite(p)
        beams[key] = s
        return s
    }
}

/// 圓形光暈，邊緣以抖動淡出。
enum Glow {
    private static var cache: [RGB: Sprite] = [:]
    static func sprite(_ c: RGB) -> Sprite {
        if let s = cache[c] { return s }
        let bayer = [[0.0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
        var p = PixelBuffer(width: 96, height: 96)
        for y in 0..<96 {
            for x in 0..<96 {
                let d = hypot(Double(x) - 47.5, Double(y) - 47.5) / 48
                if d >= 1 { continue }
                let v = (pow(1 - d, 1.5) * 14 + bayer[y % 4][x % 4] / 16 * 0.9).rounded(.down) / 14
                if v > 0 { p.set(x, y, c, alpha: min(1, v)) }
            }
        }
        let s = Sprite(p)
        cache[c] = s
        return s
    }

    /// 畫面四周的暗角
    static let vignette: Sprite = {
        var p = PixelBuffer(width: 96, height: 96)
        for y in 0..<96 { for x in 0..<96 {
            let k = clamp((hypot(Double(x) - 47.5, Double(y) - 47.5) - 30) / 38, 0, 1)
            p.set(x, y, 0x0e061a, alpha: 0.62 * k)
        } }
        return Sprite(p)
    }()
}
