import Foundation

/// 小紫的躲藏點。
struct HidingSpot {
    /// 躲在哪件東西旁邊
    let thing: Thing
    /// 畫出小紫的左上角；nil 表示看不到本體（躲在棉被裡）
    let position: Point?
    let z: Double
    let stands: [Stand]
    /// 只露出上半部時的高度
    var visibleHeight: Double?
    var name: String?, action: String?
    let clue, found: String
    /// 要先打開或移開什麼才看得到；nil 表示一直看得到
    var isRevealed: ((HouseState) -> Bool)?

    static let all: [HidingSpot] = [
        HidingSpot(thing: .shoe, position: Point(683, 391), z: 415, stands: [Stand(700, 422, .up)], visibleHeight: 12,
                   clue: "我在家裡聽過最多腳步聲的櫃子裡，就在玄關。", found: "喵，裡面味道有點複雜。") { $0.shoeCabinetOpen },
        HidingSpot(thing: .monst, position: Point(584, 302), z: 321, stands: [Stand(606, 322, .left)],
                   clue: "客廳角落，躲在葉子比臉還大的那一盆後面。", found: "喵，你撥葉子的聲音好大。"),
        HidingSpot(thing: .air, position: Point(284, 154), z: 160, stands: [Stand(284, 184, .up), Stand(276, 170, .right)],
                   clue: "書房一進門的右手邊，白白胖胖、會吹風的東西旁邊。", found: "喵，風口很舒服，差點睡著。"),
        HidingSpot(thing: .curtain, position: Point(181, 29), z: 63, stands: [Stand(192, 72, .up)],
                   clue: "書房裡想看夜景，得先把窗簾拉開。", found: "喵，我只是在看風景，不算躲。") { $0.curtainStage == 1 },
        HidingSpot(thing: .fridge, position: Point(247, 358), z: 385, stands: [Stand(256, 393, .up)],
                   clue: "整個家最冷的那扇門後面。半夜開它，不要說是為了我。", found: "喵，我只是進來吹冷氣，順便看看布丁。") { $0.fridgeOpen },
        HidingSpot(thing: .drawer, position: Point(240, 53), z: 76, stands: [Stand(251, 84, .up)], visibleHeight: 16,
                   clue: "書房裡聞得到木頭味，裡面黑黑的，要打開下櫃才找得到。", found: "喵，被你開了三扇門才找到吧？") { $0.drawersOpen },
        HidingSpot(thing: .show, position: Point(36, 239), z: 286.5, stands: [Stand(54, 295, .up)], visibleHeight: 13,
                   clue: "浴簾後面。放心，我沒有放水。", found: "喵，不要說你剛剛被嚇到了。") { $0.showerCurtainOpen },
        HidingSpot(thing: .deskview, position: Point(139, 64), z: 86, stands: [Stand(148, 93, .up)],
                   clue: "書桌底下的主機旁邊。要先把桌子升高。", found: "喵，主機旁邊最暖了。") { $0.deskRaised },
        HidingSpot(thing: .bed, position: nil, z: 0, stands: [Stand(446, 112, .right)], name: "鼓鼓的棉被", action: "掀開看看",
                   clue: "主臥的床上，有一團棉被鼓得不太自然。", found: "喵！說好只睡五分鐘的。"),
        HidingSpot(thing: .washer, position: Point(570, 66), z: 86.5, stands: [Stand(578, 92, .up)], visibleHeight: 13,
                   clue: "陽台上會轉圈圈的圓窗裡。先打開蓋子，千萬不要按啟動。", found: "喵，還好你有打開來看。") { $0.washer == .open },
        HidingSpot(thing: .cabinet, position: Point(240, -3), z: 76, stands: [Stand(251, 84, .up)],
                   clue: "我在書房最高的地方，抬頭看。", found: "喵，從上面看你好小一隻。"),
        HidingSpot(thing: .dry, position: Point(19, 109), z: 141, stands: [Stand(34, 149, .up)],
                   clue: "書房裡濕度剛剛好的黑箱子，毛最蓬。記得幫我開門。", found: "喵，這裡濕度剛剛好，你也太會找了。") { $0.dryBoxOpen },
    ]
}
