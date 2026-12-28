/// 不含透明度的顏色，可直接用 0xRRGGBB 表示。
nonisolated struct RGB: Hashable, ExpressibleByIntegerLiteral {
    var r, g, b: Int
    init(_ r: Int, _ g: Int, _ b: Int) { self.r = r; self.g = g; self.b = b }
    init(integerLiteral v: Int) { self.init(v >> 16 & 255, v >> 8 & 255, v & 255) }

    static func mix(_ a: RGB, _ b: RGB, _ t: Double) -> RGB {
        func ch(_ p: Int, _ q: Int) -> Int { Int(jsRound(lerp(Double(p), Double(q), t))) }
        return RGB(ch(a.r, b.r), ch(a.g, b.g), ch(a.b, b.b))
    }
}

/// 繪圖時使用的色階：由暗到亮六階。
nonisolated enum Ramp {
    static let honey: [RGB] = [0x3f1f17, 0x6d3519, 0x96551f, 0xbf7c30, 0xdda14c, 0xf5cc7e]
    static let walnut: [RGB] = [0x2c1514, 0x4b2419, 0x6e3b20, 0x8f5529, 0xb27538, 0xd39a58]
    static let iron: [RGB] = [0x14121b, 0x22202c, 0x353341, 0x514f5f, 0x787787, 0xa4a4b2]
    static let white: [RGB] = [0x77809c, 0xa5aec2, 0xcdd4de, 0xe8ecf0, 0xf8fafb, 0xffffff]
    static let cream: [RGB] = [0x94744f, 0xc3a57a, 0xe2cc9f, 0xf3e4c0, 0xfdf5dc, 0xfffbee]
    static let green: [RGB] = [0x173726, 0x23583a, 0x358049, 0x57a94f, 0x8bcf5f, 0xc6ec8a]
    static let red: [RGB] = [0x4b1525, 0x7c2030, 0xb03438, 0xd85a48, 0xf08c67, 0xfbc299]
    static let teal: [RGB] = [0x143b46, 0x1f5e68, 0x30888a, 0x54b2a6, 0x8fd6c0, 0xcdf2dd]
    static let plum: [RGB] = [0x32204e, 0x4f3478, 0x7150a3, 0x9372c6, 0xb99ae0, 0xdcc8f4]
}
