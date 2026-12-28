import Foundation

/// 在 CPU 端以固定亂數作畫的小畫筆，用來產生會隨視窗大小改變的背景。
struct Painter {
    private(set) var buffer: PixelBuffer
    var random: SeededRandom

    init(_ w: Int, _ h: Int, seed: Int) { buffer = PixelBuffer(width: w, height: h); random = SeededRandom(seed: seed) }
    init(_ w: Int, _ h: Int, random: SeededRandom) { buffer = PixelBuffer(width: w, height: h); self.random = random }

    /// 填滿方塊；座標不是整數時，邊緣依覆蓋比例混色。
    mutating func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ c: RGB) {
        let x0 = max(0, x), y0 = max(0, y), x1 = min(Double(buffer.width), x + w), y1 = min(Double(buffer.height), y + h)
        guard x1 > x0, y1 > y0 else { return }
        for j in Int(y0)..<Int(y1.rounded(.up)) {
            let cy = min(y1, Double(j) + 1) - max(y0, Double(j))
            for i in Int(x0)..<Int(x1.rounded(.up)) {
                let a = cy * (min(x1, Double(i) + 1) - max(x0, Double(i)))
                if a >= 0.999 { buffer.set(i, j, c) } else { buffer.blend(i, j, c, alpha: a) }
            }
        }
    }
    mutating func dot(_ x: Double, _ y: Double, _ c: RGB) { rect(x, y, 1, 1, c) }

    mutating func ellipse(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, _ c: RGB) {
        for y in stride(from: -ry.rounded(.up), through: ry.rounded(.up), by: 1) {
            let k = 1 - (y / ry) * (y / ry)
            if k <= 0 { continue }
            let q = jsRound(rx * k.squareRoot())
            if q > 0 { rect(jsRound(cx - q), jsRound(cy + y), q * 2, 1, c) }
        }
    }
    mutating func line(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, _ c: RGB) {
        let n = max(abs(x1 - x0), abs(y1 - y0), 1)
        for i in stride(from: 0, through: n, by: 1) { dot(jsRound(lerp(x0, x1, i / n)), jsRound(lerp(y0, y1, i / n)), c) }
    }
    /// 棋盤狀抖動
    mutating func checker(_ y: Double, _ c: RGB, _ offset: Int) { for i in 0..<buffer.width where (i + offset) % 2 == 0 { dot(Double(i), y, c) } }

    mutating func paste(_ p: PixelBuffer, _ x: Int, _ y: Int) { for j in 0..<p.height { buffer.copyRow(from: p, row: j, toX: x, row: y + j) } }
}

/// 天空與城市的配色
struct SkyPalette {
    let gradient, hills, far, near: [RGB]
    let rim: RGB
    /// 遠近兩排大樓亮燈的比例
    let litRatio: [Double]
    let windows: [RGB]
    let tower, towerLight: RGB

    static let all = [
        SkyPalette(gradient: [0x3f8edb, 0x58a2e6, 0x74b5ee, 0x94c8f3, 0xb5dbf6, 0xd3eaf4, 0xf3efd9], hills: [0x8fb3c0, 0x7ba39c], far: [0xa9bfc6, 0xb7c8cb, 0x9fb7c1], near: [0x7f97a4, 0x8ba2ab, 0x748d9b],
                   rim: 0xffffff, litRatio: [0.6, 0.5], windows: [0xe9f4f7, 0xa9c4d0, 0xd5e6ec], tower: 0x8fa9b5, towerLight: 0xdbe9ea),
        SkyPalette(gradient: [0x2f2f73, 0x55408f, 0x8a4f97, 0xc0608a, 0xe77a70, 0xf79f5c, 0xfdca72], hills: [0x7a4a7e, 0x643c70], far: [0x69426f, 0x74496f, 0x5f3a69], near: [0x3d2850, 0x46305a, 0x362347],
                   rim: 0xff9d6b, litRatio: [0.24, 0.2], windows: [0xffd873, 0xffb54d, 0xffe9a8], tower: 0x4a3060, towerLight: 0xffb070),
        SkyPalette(gradient: [0x0b0e2b, 0x121743, 0x1c2259, 0x2b2d71, 0x463b85, 0x6f4a8c, 0xa05f8c], hills: [0x2a2457, 0x221d49], far: [0x231f4f, 0x2a2560, 0x1e1b47], near: [0x15122f, 0x191538, 0x120f29],
                   rim: 0x6a62a8, litRatio: [0.34, 0.24], windows: [0xffd873, 0xffb54d, 0xffe9a8, 0x8fd0ff], tower: 0x1a1740, towerLight: 0x6ee0d0),
    ]

    /// 天空：漸層與夜晚的星星。
    static func sky(_ w: Int, _ h: Int, _ t: Int, seed: Int) -> PixelBuffer {
        var p = Painter(w, h, seed: seed)
        let g = all[t].gradient, W = Double(w), H = Double(h), band = H * 0.84 / Double(g.count)
        for i in g.indices {
            let y = jsRound(Double(i) * band)
            p.rect(0, y, W, band.rounded(.up) + 1 + (i == g.count - 1 ? H : 0), g[i])
            if i > 0 { p.checker(y, g[i - 1], i); p.checker(y - 1, RGB.mix(g[i - 1], g[i], 0.5), i) }
        }
        if t == 2 {
            for _ in 0..<Int((W * H / 80).rounded(.up)) {
                let y = Double(p.random.int(0, H * 0.55)), x = Double(p.random.int(0, W - 1))
                p.dot(x, y, p.random.pick([0xffffff, 0xfdf3c4, 0xaab8ff, 0xc7b6ff, 0x7f86cf]))
                if p.random.unit() < 0.1 { for (a, b) in [(1.0, 0.0), (-1, 0), (0, 1), (0, -1)] { p.dot(x + a, y + b, 0x8d97dd) } }
            }
        }
        if t == 1 {
            for _ in 0..<Int((W / 14).rounded(.up)) { let x = p.random.int(0, W - 1), y = p.random.int(0, H * 0.22); p.dot(Double(x), Double(y), 0xd9c6ff) }
        }
        return p.buffer
    }

    /// 遠山與兩排大樓。
    static func city(_ w: Int, _ h: Int, _ t: Int, seed: Int) -> PixelBuffer {
        var p = Painter(w, h, seed: seed + 5)
        let k = all[t], W = Double(w), H = Double(h)
        for (q, a, b, e) in [(0, 0.6, 3.0, 0.05), (1, 0.68, 2.5, 0.08)] {
            for i in 0..<w { let x = Double(i); p.rect(x, jsRound(H * a + sin(x * e + Double(q) * 3) * b + sin(x * 0.021 + 2) * 3), 1, H, k.hills[q]) }
        }
        func row(_ q: Int, _ colors: [RGB], _ width: (Double, Double), _ low: Double, _ high: Double) {
            var x = -Double(p.random.int(0, 8))
            while x < W {
                let bw = Double(p.random.int(width.0, width.1)), bh = Double(p.random.int(low, high)), y = H - bh, c = p.random.pick(colors), edge = RGB.mix(c, k.rim, t == 1 ? 0.45 : 0.32)
                p.rect(x, y, bw, bh, c); p.rect(x, y, 1, bh, edge); p.rect(x, y, bw, 1, edge)
                p.rect(x + bw - 2, y + 1, 2, bh, RGB.mix(c, 0x1a1030, 0.18))
                if p.random.unit() < 0.35 { p.rect(x + Double(Int(bw) >> 1), y - 4, 1, 4, c) }
                if p.random.unit() < 0.3 { p.rect(x + 2, y - 2, 4, 2, c); p.rect(x + 2, y - 2, 4, 1, edge) }
                for j in stride(from: y + 3, to: H - 1, by: 3) {
                    for i in stride(from: x + 2, to: x + bw - 2, by: 3) where hash01(i, j, Double(q)) < k.litRatio[q] {
                        p.rect(i, j, 2, 1, k.windows[Int(hash01(j, i, 3) * Double(k.windows.count))])
                    }
                }
                x += bw + Double(p.random.int(-1, 2))
            }
        }
        row(0, k.far, (9, 16), H * 0.3, H * 0.52)
        if w > 120 {
            let x = jsRound(W * 0.4)
            for i in 0..<6 {
                let n = Double(i)
                p.rect(x - 6 + n * 0.6, H * 0.42 - n * 4, 12 - n * 1.2, 5, k.tower)
                p.rect(x - 7 + n * 0.6, H * 0.42 - n * 4, 14 - n * 1.2, 1, k.towerLight)
            }
            p.rect(x - 7, H * 0.42 + 4, 14, H, k.tower)
            p.rect(x, H * 0.42 - 28, 1, 8, k.tower)
            if t > 0 { p.dot(x, H * 0.42 - 29, 0xff6b5e) }
        }
        row(1, k.near, (12, 24), H * 0.14, H * 0.34)
        return p.buffer
    }
}
