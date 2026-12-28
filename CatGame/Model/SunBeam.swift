/// 窗光：角度、長度與顏色隨時段改變。
struct SunBeam {
    let slant: Double
    let length: Int
    let color: RGB
    /// 染色與提亮的強度
    let tint, dodge: Double

    static let all = [
        SunBeam(slant: 0.34, length: 64, color: 0xffe9ae, tint: 0.42, dodge: 0.4),
        SunBeam(slant: 1.12, length: 112, color: 0xff9a52, tint: 0.58, dodge: 0.72),
        SunBeam(slant: -0.42, length: 58, color: 0x8da2ff, tint: 0.16, dodge: 0.62),
    ]
    /// 站在陽台時固定照到的程度
    static let outdoor = [0.12, 0.34, 0.18]

    struct Window {
        let room: RoomID
        /// 透光範圍的左緣會隨窗簾移動
        let left: (HouseState) -> Double
        let right, y: Double
        /// 中間有窗框
        var framed = false
    }
    static let windows = [
        Window(room: .study, left: { max(172, 168 + Double($0.curtainWidth)) }, right: 201, y: 66, framed: true),
        Window(room: .bed, left: { $0.bedCurtainClosed ? 501 : 467 }, right: 501, y: 58, framed: true),
        Window(room: .living, left: { $0.livingCurtainClosed ? 701 : 674 }, right: 701, y: 178),
        Window(room: .living, left: { _ in 708 }, right: 732, y: 178),
        Window(room: .living, left: { $0.livingCurtainClosed ? 766 : 739 }, right: 766, y: 178),
        Window(room: .bath, left: { _ in 39 }, right: 67, y: 250, framed: true),
    ]
}
