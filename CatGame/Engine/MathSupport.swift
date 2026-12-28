import Foundation

/// 與 JavaScript 的 Math.round 相同：.5 一律往正無限大進位。
nonisolated func jsRound(_ v: Double) -> Double { (v + 0.5).rounded(.down) }

nonisolated func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
nonisolated func clamp<T: Comparable>(_ v: T, _ lo: T, _ hi: T) -> T { min(hi, max(lo, v)) }

/// 由座標算出固定的 0..<1 雜湊值，用來決定星星、窗戶等位置。
nonisolated func hash01(_ x: Double, _ y: Double, _ q: Double = 0) -> Double {
    let v = sin(x * 12.9898 + y * 78.233 + q * 37.7) * 43758.5453
    return v - v.rounded(.down)
}

/// 以秒數趨近目標值的係數（與畫面更新率無關）。
nonisolated func approach(_ dt: Double, _ rate: Double) -> Double { 1 - exp(-dt * rate) }

/// Park–Miller 亂數：固定種子就會得到固定的圖樣。
nonisolated struct SeededRandom {
    private var state: Int
    init(seed: Int) { state = seed }

    mutating func unit() -> Double {
        state = (state * 16807) % 2147483647
        return Double(state - 1) / 2147483646
    }
    mutating func int(_ a: Double, _ b: Double) -> Int { Int((a + unit() * (b + 1 - a)).rounded(.down)) }
    mutating func pick<T>(_ list: [T]) -> T { list[Int((unit() * Double(list.count)).rounded(.down))] }
}

nonisolated struct Rect: Equatable {
    var x, y, w, h: Double
    init(_ x: Double, _ y: Double, _ w: Double, _ h: Double) { self.x = x; self.y = y; self.w = w; self.h = h }
    var maxX: Double { x + w }
    var maxY: Double { y + h }
    func intersects(_ o: Rect) -> Bool { o.x < maxX && o.maxX > x && o.y < maxY && o.maxY > y }
    func contains(_ px: Double, _ py: Double, margin m: Double = 0) -> Bool {
        px >= x - m && py >= y - m && px <= maxX + m && py <= maxY + m
    }
}

nonisolated struct Point: Equatable {
    var x, y: Double
    init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    func distance(to o: Point) -> Double { hypot(x - o.x, y - o.y) }
}
