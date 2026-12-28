import Foundation

/// 存檔內容。欄位名稱與網頁版相同。
nonisolated struct SaveData: Codable, Equatable {
    /// 找到小紫幾次
    var cat = 0
    /// 看過的物品
    var seen: [Thing] = []
    /// 躲藏順序
    var order = Array(0..<SaveData.spotCount)
    /// 這一局用時、最快紀錄（秒）
    var t = 0.0, best = 0.0
    var round = 1
    var tod = TimeOfDay.dusk
    /// 叫了小紫幾聲、看過幾次結局
    var calls = 0, end = 0
    var out = 0, hat = false

    static let spotCount = 12
    private static let key = "house-walk-1"

    init() {}

    /// 逐欄讀取：缺少或超出範圍的值改用安全的預設值。
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func int(_ k: CodingKeys, _ lo: Int, _ hi: Int = .max, _ fallback: Int = 0) -> Int { clamp((try? c.decode(Int.self, forKey: k)) ?? fallback, lo, hi) }
        func seconds(_ k: CodingKeys) -> Double { max(0, (try? c.decode(Double.self, forKey: k)) ?? 0) }
        cat = int(.cat, 0, Self.spotCount)
        var known = Set<Thing>()
        seen = ((try? c.decode([String].self, forKey: .seen)) ?? []).compactMap(Thing.init(rawValue:)).filter { Catalog.byThing[$0] != nil && known.insert($0).inserted }
        let saved = (try? c.decode([Int].self, forKey: .order)) ?? []
        if saved.sorted() == order { order = saved }
        t = seconds(.t); best = seconds(.best)
        round = int(.round, 1)
        tod = TimeOfDay(rawValue: int(.tod, 0, 2, 1)) ?? .dusk
        calls = int(.calls, 0); end = int(.end, 0)
        out = int(.out, 0, Outfit.names.count - 1)
        hat = (try? c.decode(Bool.self, forKey: .hat)) ?? false
    }

    static func load(from defaults: UserDefaults) -> SaveData {
        guard let data = defaults.data(forKey: key) else { return SaveData() }
        return (try? JSONDecoder().decode(SaveData.self, from: data)) ?? SaveData()
    }
    func store(in defaults: UserDefaults) {
        do { defaults.set(try JSONEncoder().encode(self), forKey: Self.key) } catch { NSLog("存檔失敗：%@", String(describing: error)) }
    }

    // MARK: 進度

    var allCatsFound: Bool { cat >= Self.spotCount }
    var catalogComplete: Bool { seen.count == Catalog.items.count }
    /// 可以打開大門看結局
    var readyToLeave: Bool { allCatsFound && catalogComplete }

    /// 還缺什麼，例如「小紫還差 3 次，圖鑑還差 20 件」。
    func missing(seenCount: Int? = nil) -> String {
        let n = seenCount ?? seen.count, total = Catalog.items.count
        return [allCatsFound ? nil : "小紫還差 \(Self.spotCount - cat) 次", n < total ? "圖鑑還差 \(total - n) 件" : nil].compactMap { $0 }.joined(separator: "，")
    }
}

nonisolated func clockText(_ t: Double) -> String { String(format: "%02d:%02d", Int(t / 60), Int(t) % 60) }
