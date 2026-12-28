/// 實體鍵位。用鍵位而不是字元判斷，開著注音輸入法也能操作。
nonisolated enum Key {
    static let a: UInt16 = 0, s: UInt16 = 1, d: UInt16 = 2, w: UInt16 = 13, e: UInt16 = 14, q: UInt16 = 12, t: UInt16 = 17, b: UInt16 = 11
    static let left: UInt16 = 123, right: UInt16 = 124, down: UInt16 = 125, up: UInt16 = 126
    static let enter: UInt16 = 36, space: UInt16 = 49, escape: UInt16 = 53, backspace: UInt16 = 51
    static let leftShift: UInt16 = 56, rightShift: UInt16 = 60
    static let confirm: Set<UInt16> = [e, enter, space]

    /// 電子琴：白鍵 A–'，黑鍵 W E T Y U O P，數字是距離 Do 的半音數
    static let piano: [UInt16: Int] = [0: 0, 1: 2, 2: 4, 3: 5, 5: 7, 4: 9, 38: 11, 40: 12, 37: 14, 41: 16, 39: 17, 13: 1, 14: 3, 17: 6, 16: 8, 32: 10, 31: 13, 35: 15]

    static func direction(_ code: UInt16) -> (x: Double, y: Double)? {
        switch code {
        case left, a: (-1, 0)
        case right, d: (1, 0)
        case up, w: (0, -1)
        case down, s: (0, 1)
        default: nil
        }
    }
}
