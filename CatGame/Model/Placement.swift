import Foundation

nonisolated enum Facing: String, Codable { case up, down, left, right }

/// 使用物品時的站位與面向。
nonisolated struct Stand {
    let x, y: Double
    let facing: Facing
    init(_ x: Double, _ y: Double, _ facing: Facing) { self.x = x; self.y = y; self.facing = facing }
}

/// 一件擺設。x 是左緣、base 是底邊，z 決定前後遮擋。
final class Placement {
    let thing: Thing?
    let x, base, z, hitZ: Double
    /// 碰撞範圍；nil 表示不擋路
    let solid: Rect?
    /// nil 表示不能互動；空陣列表示可以點，但站位借用同類擺設
    let stands: [Stand]?
    let hit: Rect?
    /// 植物上半部的擺動幅度，0 表示不會動
    let sway: Double
    let followsSky, isRobot: Bool
    /// 站在地上的東西才有影子與倒影
    let grounded: Bool
    let spriteName: (Game) -> String?
    /// 被碰到後擺動到什麼時候
    var swayUntil = 0.0

    init(_ thing: Thing?, _ x: Double, _ base: Double, z: Double? = nil, hitZ: Double? = nil, solid: Rect? = nil, at stands: [Stand]? = nil, hit: Rect? = nil,
         sway: Double = 0, followsSky: Bool = false, castsShadow: Bool = false, isRobot: Bool = false, sprite: @escaping (Game) -> String?) {
        self.thing = thing; self.x = x; self.base = base; self.z = z ?? base; self.hitZ = hitZ ?? z ?? base
        self.solid = solid; self.stands = stands; self.hit = hit; self.sway = sway
        self.followsSky = followsSky; self.isRobot = isRobot; grounded = solid != nil || castsShadow; spriteName = sprite
    }

    func sprite(_ g: Game) -> Sprite? { spriteName(g).map { SpriteStore.shared[$0] } }
}

extension Bool { nonisolated var bit: Int { self ? 1 : 0 } }

extension Placement {
    /// 全部擺設；順序會影響同一深度時的前後關係。
    static func all() -> [Placement] { [
        // 地毯與踏墊（貼地）
        Placement(nil, 432, 150, z: -3) { _ in "rugB" },
        Placement(nil, 562, 280, z: -3) { _ in "rugL" },
        Placement(nil, 238, 297, z: -3) { _ in "runner" },
        Placement(nil, 33, 308, z: -3) { _ in "bmat" },
        Placement(nil, 621, 479, z: -3) { _ in "doormat" },
        Placement(.mat, 112, 158, z: -2, at: [Stand(104, 150, .right)]) { $0.house.matUnrolled ? "mat" : nil },
        // 書房
        Placement(.rack, 17, 75, solid: Rect(18, 64, 36, 11), at: [Stand(26, 84, .up)], hit: Rect(18, 52, 36, 23)) { _ in "rack" },
        Placement(.manga, 17, 75, at: [Stand(42, 84, .up)], hit: Rect(18, 14, 36, 38)) { _ in nil },
        Placement(.peg, 56, 44, z: 60, hitZ: 86, at: [Stand(62, 93, .up)]) { _ in "peg" },
        Placement(.deskview, 56, 85, solid: Rect(57, 64, 104, 20), at: [Stand(84, 93, .up)], hit: Rect(57, 20, 104, 40)) { "desk\($0.house.deskRaised.bit)\($0.house.screenPage)\($0.house.screenBarOn.bit)\($0.house.deskFanOn ? 1 + $0.frame(12, 2) : 0)" },
        Placement(.desk, 56, 85, at: [Stand(156, 93, .up)], hit: Rect(57, 60, 60, 24)) { _ in nil },
        Placement(.pc, 56, 85, at: [Stand(134, 93, .up)], hit: Rect(122, 62, 20, 22)) { _ in nil },
        Placement(.chair, 93, 112, solid: Rect(97, 101, 20, 9), at: [Stand(107, 119, .up)]) { _ in "chair" },
        Placement(.window, 163, 60, z: 61, at: [Stand(196, 72, .up)], hit: Rect(180, 14, 22, 44), followsSky: true) { "win\($0.skyIndex)" },
        Placement(.curtain, 167, 57, z: 64, at: [Stand(176, 72, .up)]) { "cur\($0.house.curtainWidth)0" },
        Placement(.curtain, 200, 57, z: 64, at: []) { _ in "cur91" },
        Placement(nil, 162, 15, z: 65) { _ in "rod" },
        Placement(.pom, 210, 36, z: 66, at: [Stand(214, 74, .up)]) { _ in "pom" },
        Placement(.cabinet, 219, 75, solid: Rect(220, 64, 62, 11), at: [Stand(234, 84, .up), Stand(268, 84, .up)], hit: Rect(219, 14, 64, 34)) { "case\($0.house.cabinetOpen.bit)\($0.house.drawersOpen.bit)" },
        Placement(.drawer, 219, 75, at: [Stand(251, 84, .up)], hit: Rect(219, 48, 64, 28)) { _ in nil },
        Placement(.shelf, 282, 75, solid: Rect(283, 64, 36, 11), at: [Stand(298, 84, .up)]) { _ in "shelf" },
        Placement(.fan, 293, 130, solid: Rect(298, 121, 17, 8), at: [Stand(287, 128, .right), Stand(306, 137, .up)]) { "fan\($0.house.fanSpeed > 0.6 ? 3 : Int($0.house.fanAngle) % 3)\(Int(jsRound(sin($0.house.fanSwing) * 2)))" },
        Placement(.air, 299, 176, solid: Rect(300, 164, 18, 11), at: [Stand(308, 184, .up), Stand(292, 172, .right)]) { _ in "air" },
        Placement(.dry, 17, 140, solid: Rect(18, 127, 24, 13), at: [Stand(36, 149, .up)], hit: Rect(18, 101, 30, 40)) { "dry\($0.house.dryBoxOpen.bit)" },
        Placement(.bigbox, 17, 140, at: [Stand(22, 149, .up)], hit: Rect(18, 82, 26, 19)) { _ in nil },
        Placement(.mat, 46, 140, solid: Rect(47, 130, 24, 9), at: [Stand(60, 149, .up)]) { _ in "mats" },
        Placement(.wood, 18, 188, solid: Rect(19, 175, 20, 12), at: [Stand(46, 170, .left)]) { _ in "wood" },
        Placement(.basket, 46, 190, solid: Rect(47, 180, 22, 9), at: [Stand(76, 184, .left)]) { _ in "basket" },
        // 走廊
        Placement(.door, 259, 257, z: 256.5, at: [Stand(272, 264, .up), Stand(272, 202, .down)], hit: Rect(260, 220, 24, 36)) { $0.house.studyDoorOpen ? nil : "doorL" },
        Placement(.door, 254, 257, z: 256.6, at: [Stand(262, 264, .up)], hit: Rect(254, 220, 8, 36)) { $0.house.studyDoorOpen ? "doorO" : nil },
        Placement(.console, 300, 269, solid: Rect(301, 256, 38, 12), at: [Stand(320, 277, .up)]) { _ in "console" },
        Placement(.pics, 306, 230, at: []) { _ in "pic1" },
        Placement(.pics, 344, 238, at: [Stand(358, 264, .up)]) { _ in "pic2" },
        Placement(.pics, 363, 235, at: []) { _ in "pic3" },
        Placement(.brk, 432, 238, at: [Stand(440, 264, .up)]) { "brk\($0.house.breakerOpen.bit)" },
        Placement(.nl, 456, 251, at: [Stand(461, 264, .up)]) { _ in "nl" },
        Placement(nil, 494, 264, solid: Rect(496, 256, 18, 6)) { _ in "dock" },
        Placement(.pics, 486, 232, at: []) { _ in "pic1" },
        Placement(nil, 517, 246, sway: 0.5) { _ in "hang" },
        Placement(nil, 288, 238) { "scon\($0.isLit(.hall).bit)" },
        Placement(nil, 417, 238) { "scon\($0.isLit(.hall).bit)" },
        Placement(.bot, 0, 0, at: [], isRobot: true) { _ in "bot" },
        // 主臥
        Placement(.robe, 337, 80, solid: Rect(338, 64, 46, 15), at: [Stand(361, 89, .up)]) { "robe\($0.house.wardrobeOpen.bit)" },
        Placement(.dresser, 387, 76, solid: Rect(388, 64, 34, 11), at: [Stand(404, 85, .up)]) { _ in "dresser" },
        Placement(.lamp, 432, 80, solid: Rect(433, 64, 18, 15), at: [Stand(441, 89, .up)]) { "lamp\($0.house.bedLampOn.bit)" },
        Placement(.bwin, 456, 50, at: [Stand(507, 137, .up)], followsSky: true) { "bwin\($0.skyIndex)\($0.house.bedCurtainClosed.bit)" },
        Placement(.bed, 453, 131, solid: Rect(454, 64, 60, 66), at: [Stand(446, 112, .right), Stand(522, 112, .left), Stand(484, 139, .up)]) { "bedS\($0.catIsHiding(at: .bed).bit)\(($0.house.seat == .bed).bit)" },
        Placement(.alarm, 516, 80, solid: Rect(517, 64, 18, 15), at: [Stand(526, 89, .up)]) { _ in "alarm" },
        Placement(.plantb, 511, 188, solid: Rect(519, 178, 16, 9), at: [Stand(506, 184, .right)], sway: 1) { _ in "plantB" },
        Placement(.bean, 342, 164, solid: Rect(345, 150, 28, 12), at: [Stand(359, 171, .up)]) { _ in "bean" },
        Placement(nil, 559, 68, z: 65) { _ in "rail" },
        // 陽台
        Placement(.washer, 564, 86, solid: Rect(565, 68, 26, 17), at: [Stand(578, 94, .up)]) { "wash\($0.house.washer == .open ? 9 : $0.house.washer == .running ? 1 + $0.frame(8, 5) : 0)" },
        Placement(.laundry, 597, 88, solid: Rect(599, 79, 74, 7), at: [Stand(636, 96, .up)]) { "line\($0.calm ? 0 : $0.frame($0.house.gustUntil > $0.time ? 7 : 1.6, 4))" },
        Placement(.scope, 680, 90, solid: Rect(684, 82, 18, 7), at: [Stand(693, 98, .up)]) { _ in "scope" },
        Placement(.view, 559, 64, z: 1, at: [Stand(720, 74, .up)], hit: Rect(560, 16, 288, 48)) { _ in nil },
        Placement(.chime, 744, 44, z: 66, at: [Stand(750, 76, .up)]) { _ in "chime" },
        Placement(.flowers, 766, 86, solid: Rect(768, 74, 50, 11), at: [Stand(792, 95, .up)], sway: 0.4) { _ in "flowers" },
        Placement(.stool, 815, 108, solid: Rect(820, 97, 28, 9), at: [Stand(812, 104, .right)]) { _ in "stool" },
        // 客廳
        Placement(.tv, 571, 192, solid: Rect(572, 176, 84, 15), at: [Stand(614, 201, .up)]) { "tvS\($0.house.tvChannel)\($0.calm ? 0 : $0.frame(4, 4))\($0.house.tvChannel == 3 ? $0.house.timeOfDay.rawValue : 0)" },
        Placement(.lcur, 668, 179, at: [Stand(688, 187, .up)]) { "lcur\($0.house.livingCurtainClosed.bit)0" },
        Placement(.lcur, 733, 179, at: [Stand(754, 187, .up)]) { "lcur\($0.house.livingCurtainClosed.bit)1" },
        Placement(nil, 666, 137, z: 179.1) { _ in "lrod" },
        Placement(.clockw, 773, 152, at: [Stand(781, 185, .up)]) { _ in "clockW" },
        Placement(.vinyl, 786, 190, solid: Rect(788, 176, 32, 12), at: [Stand(803, 197, .up)]) { "vin\($0.house.vinylPlaying ? $0.frame(6, 4) : 0)\($0.house.vinylPlaying.bit)" },
        Placement(.ac, 805, 149, z: 150, at: [Stand(833, 186, .up)]) { "ac\($0.house.acOn.bit)" },
        Placement(.table, 598, 240, solid: Rect(599, 222, 48, 17), at: [Stand(591, 234, .right), Stand(655, 234, .left)]) { _ in "table" },
        Placement(.sofa, 586, 286, solid: Rect(587, 263, 72, 21), at: [Stand(623, 254, .up), Stand(623, 294, .up)]) { _ in "sofa" },
        Placement(.flamp, 664, 286, solid: Rect(669, 278, 12, 6), at: [Stand(675, 294, .up)]) { "flamp\($0.house.floorLampOn.bit)" },
        Placement(.tank, 798, 240, solid: Rect(799, 224, 46, 15), at: [Stand(822, 249, .up)]) { _ in "tank" },
        Placement(.piano, 781, 302, solid: Rect(782, 278, 62, 20), at: [Stand(812, 310, .up)]) { _ in "piano" },
        Placement(.games, 700, 333, solid: Rect(701, 320, 48, 12), at: [Stand(692, 328, .right), Stand(757, 328, .left)]) { _ in "games" },
        Placement(.monst, 560, 334, solid: Rect(574, 322, 16, 10), at: [Stand(600, 330, .left)], sway: 1) { _ in "monst" },
        // 玄關
        Placement(.coat, 566, 414, solid: Rect(573, 404, 15, 9), at: [Stand(580, 423, .up)]) { $0.house.hatOn ? "coat0" : "coat" },
        Placement(.fmir, 597, 410, solid: Rect(598, 400, 20, 9), at: [Stand(608, 419, .up)]) { _ in "fmir" },
        Placement(.icom, 680, 372, at: [Stand(684, 423, .up)]) { _ in "icom" },
        Placement(.shoe, 674, 414, solid: Rect(675, 400, 44, 13), at: [Stand(701, 423, .up)]) { "shoe\($0.house.shoeCabinetOpen.bit)" },
        Placement(.umb, 702, 448, solid: Rect(704, 438, 13, 9), at: [Stand(696, 445, .right)]) { _ in "umb" },
        Placement(.maindoor, 624, 496, z: 1, at: [Stand(640, 473, .down)], hit: Rect(624, 466, 32, 30)) { _ in nil },
        // 浴室
        Placement(.tub, 17, 287, solid: Rect(19, 258, 68, 27), at: [Stand(66, 295, .up)]) { "tub\($0.house.tubFilled.bit)" },
        Placement(.show, 15, 277, z: 288, at: [Stand(30, 295, .up)], hit: Rect(15, 222, 76, 50)) { "show\($0.house.showerCurtainOpen.bit)" },
        Placement(nil, 36, 236, followsSky: true) { "bathW\($0.skyIndex)" },
        Placement(.toilet, 94, 284, solid: Rect(97, 258, 16, 24), at: [Stand(106, 292, .up)]) { _ in "toilet" },
        Placement(.towelr, 92, 240, at: [Stand(92, 294, .up)]) { _ in "towel" },
        Placement(.vanity, 126, 275, solid: Rect(127, 256, 38, 18), at: [Stand(146, 283, .up)]) { _ in "vanity" },
        Placement(.vanity, 130, 240, at: []) { _ in "bmir" },
        Placement(.hamper, 18, 364, solid: Rect(20, 352, 19, 11), at: [Stand(48, 360, .left)]) { _ in "hamper" },
        Placement(.duck, 100, 344, at: [Stand(96, 342, .right), Stand(116, 342, .left)], castsShadow: true) { _ in "duck" },
        Placement(.plantb, 146, 366, solid: Rect(154, 356, 16, 9), at: [Stand(142, 360, .right)], sway: 1) { _ in "plantB" },
        // 餐廚
        Placement(.fridge, 242, 384, solid: Rect(243, 368, 28, 15), at: [Stand(256, 393, .up)]) { "fr\($0.house.fridgeOpen.bit)" },
        Placement(nil, 270, 345) { _ in "upL" },
        Placement(nil, 392, 351) { _ in "upR" },
        Placement(.ksink, 270, 387, solid: Rect(271, 368, 80, 18), at: [Stand(290, 395, .up)], hit: Rect(271, 340, 48, 46)) { _ in "cL" },
        Placement(.cooker, 270, 387, at: [Stand(334, 395, .up)], hit: Rect(320, 340, 32, 46)) { _ in nil },
        Placement(.mw, 392, 387, solid: Rect(393, 368, 106, 18), at: [Stand(412, 395, .up)], hit: Rect(393, 336, 34, 50)) { "cR\($0.house.stoveOn.bit)\(($0.house.microwaveUntil > $0.time).bit)" },
        Placement(.stove, 392, 387, at: [Stand(446, 395, .up)], hit: Rect(428, 336, 36, 50)) { _ in nil },
        Placement(.coffee, 392, 387, at: [Stand(482, 395, .up)], hit: Rect(466, 336, 34, 50)) { _ in nil },
        Placement(.snack, 503, 382, solid: Rect(504, 368, 38, 13), at: [Stand(523, 391, .up)]) { _ in "snack" },
        Placement(nil, 314, 424, solid: Rect(316, 413, 16, 8)) { _ in "chD" },
        Placement(nil, 350, 424, solid: Rect(352, 413, 16, 8)) { _ in "chD" },
        Placement(.dining, 300, 456, solid: Rect(301, 421, 82, 34), at: [Stand(292, 440, .right), Stand(392, 440, .left)]) { _ in "dtable" },
        Placement(nil, 314, 478, solid: Rect(316, 466, 16, 9)) { _ in "chU" },
        Placement(nil, 350, 478, solid: Rect(352, 466, 16, 9)) { _ in "chU" },
        Placement(.pend, 324, 402, z: 900, at: [Stand(342, 404, .down)]) { "pend\($0.house.pendantOn.bit)" },
        Placement(.trash, 242, 476, solid: Rect(243, 466, 15, 9), at: [Stand(266, 473, .left)]) { _ in "trash" },
        Placement(.water, 474, 478, solid: Rect(476, 466, 20, 11), at: [Stand(468, 472, .right), Stand(502, 474, .left)]) { _ in "water" },
        Placement(.plantb, 510, 478, solid: Rect(518, 468, 16, 9), at: [], sway: 1) { _ in "plantB" },
        // 電燈開關
        Placement(.light, 315, 152, at: [Stand(310, 150, .right)]) { _ in "swS" },
        Placement(.light, 242, 240, at: [Stand(247, 264, .up)]) { _ in "sw" },
        Placement(.light, 423, 50, at: [Stand(427, 91, .up)]) { _ in "sw" },
        Placement(.light, 659, 166, at: [Stand(664, 185, .up)]) { _ in "sw" },
        Placement(.light, 660, 386, at: [Stand(665, 410, .up)]) { _ in "sw" },
        Placement(.light, 116, 244, at: [Stand(121, 287, .up)]) { _ in "sw" },
        Placement(.light, 383, 358, at: [Stand(388, 376, .up)]) { _ in "sw" },
    ] }
}
