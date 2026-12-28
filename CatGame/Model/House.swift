import Foundation

nonisolated enum RoomID: String, CaseIterable, Codable {
    case study, bed, balc, living, bath, hall, kit, entry

    var name: String {
        switch self {
        case .study: "書房"
        case .bed: "主臥"
        case .balc: "陽台"
        case .living: "客廳"
        case .bath: "浴室"
        case .hall: "走廊"
        case .kit: "餐廚"
        case .entry: "玄關"
        }
    }
}

/// 房屋平面。單位是格，每格 16 個點陣像素。
nonisolated enum House {
    static let tile = 16.0
    static let columns = 54, rows = 32
    static let width = Double(columns) * tile, height = Double(rows) * tile

    struct Area { let x, y, w, h: Int }
    static let rooms: [RoomID: Area] = [
        .study: Area(x: 1, y: 4, w: 19, h: 8), .bed: Area(x: 21, y: 4, w: 13, h: 8), .balc: Area(x: 35, y: 4, w: 18, h: 3), .living: Area(x: 35, y: 11, w: 18, h: 10),
        .bath: Area(x: 1, y: 16, w: 10, h: 7), .hall: Area(x: 12, y: 16, w: 22, h: 3), .kit: Area(x: 15, y: 23, w: 19, h: 7), .entry: Area(x: 35, y: 25, w: 10, h: 5),
    ]
    /// 南北向門洞：寬兩格，base 是下方房間的牆腳。
    struct Door { let x, base: Int; let up, down: RoomID }
    static let doors = [
        Door(x: 16, base: 16, up: .study, down: .hall), Door(x: 24, base: 16, up: .bed, down: .hall), Door(x: 44, base: 11, up: .balc, down: .living),
        Door(x: 22, base: 23, up: .hall, down: .kit), Door(x: 39, base: 25, up: .living, down: .entry),
    ]
    /// 東西向開口
    struct Gap { let x, y, h: Int; let room, left, right: RoomID }
    static let gaps = [
        Gap(x: 34, y: 16, h: 3, room: .hall, left: .hall, right: .living), Gap(x: 11, y: 17, h: 2, room: .hall, left: .bath, right: .hall),
        Gap(x: 34, y: 26, h: 2, room: .kit, left: .kit, right: .entry),
    ]

    static func area(_ r: RoomID) -> Rect {
        let a = rooms[r]!
        return Rect(Double(a.x) * tile, Double(a.y) * tile, Double(a.w) * tile, Double(a.h) * tile)
    }

    /// 每一格屬於哪裡
    enum Cell: Equatable { case outside, floor(RoomID), doorway, wall }
    static let grid: [[Cell]] = {
        var g = [[Cell]](repeating: [Cell](repeating: .outside, count: columns), count: rows)
        for r in RoomID.allCases { let a = rooms[r]!; for y in a.y..<a.y + a.h { for x in a.x..<a.x + a.w { g[y][x] = .floor(r) } } }
        for p in gaps { for i in 0..<p.h { g[p.y + i][p.x] = .floor(p.room) } }
        // 地板上方三格是牆面
        let floors = g
        for y in 0..<rows { for x in 0..<columns where floors[y][x] == .outside {
            for k in 1..<4 where y + k < rows { if case .floor = floors[y + k][x] { g[y][x] = .wall; break } }
        } }
        for d in doors { for i in 0..<4 { for a in 0..<2 { g[d.base - 1 - i][d.x + a] = .doorway } } }
        return g
    }()

    static func cell(_ x: Double, _ y: Double) -> Cell {
        let c = Int((x / tile).rounded(.down)), r = Int((y / tile).rounded(.down))
        return r >= 0 && r < rows && c >= 0 && c < columns ? grid[r][c] : .outside
    }
    /// 所在房間；門洞算走廊。
    static func room(at x: Double, _ y: Double) -> RoomID {
        if case .floor(let r) = cell(x, y) { r } else { .hall }
    }

    /// 所有鋪了地板的範圍，影子與倒影只會落在這裡。
    static let floorRects: [Rect] = RoomID.allCases.map(area)
        + gaps.map { Rect(Double($0.x) * tile, Double($0.y) * tile, tile, Double($0.h) * tile) }
        + doors.map { Rect(Double($0.x) * tile, Double($0.base) * tile - 64, 32, 16) }

    /// 門框兩側與落地窗下的牆，不能走。
    static let frameSolids: [Rect] = doors.flatMap { d in
        let x = Double(d.x) * tile, b = Double(d.base) * tile
        return [Rect(x, b - 50, 5, 50), Rect(x + 27, b - 50, 5, 50)]
    } + [Rect(670, 170, 34, 10), Rect(736, 170, 34, 10)]
    /// 書房門關著時擋住的範圍
    static let studyDoorSolid = Rect(256, 238, 32, 18)
}
