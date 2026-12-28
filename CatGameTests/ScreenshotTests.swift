import AppKit
import SwiftUI
import Testing
@testable import CatGame

/// 產生 README 用的截圖。平常不執行；設定環境變數 SCREENSHOT_OUTPUT 後才會輸出。
/// 用法：TEST_RUNNER_SCREENSHOT_OUTPUT=<資料夾> xcodebuild test -scheme CatGame -only-testing:CatGameTests/ScreenshotTests
@Suite(.enabled(if: ProcessInfo.processInfo.environment["SCREENSHOT_OUTPUT"] != nil), .serialized)
struct ScreenshotTests {
    private static let size = CGSize(width: 1280, height: 800)

    private func newGame(_ t: TimeOfDay, _ x: Double, _ y: Double, _ facing: Facing) -> Game {
        let g = Game(defaults: nil, sound: GameAudio())
        g.viewport = Viewport(width: Self.size.width, height: Self.size.height, density: 2)
        g.mode = .play
        g.ui.screen = .play
        g.time = 10
        g.setTimeOfDay(t, immediately: true)
        g.house.studyDoorOpen = true
        (g.me.x, g.me.y, g.me.facing) = (x, y, facing)
        g.room = House.room(at: x, y)
        for r in RoomID.allCases where r != .balc { g.lights[r] = 1 }
        g.lightLevel = g.lights
        return g
    }

    /// 遊戲畫面在下、真正的 SwiftUI 介面在上，合成一張 2 倍解析度的圖。
    private func capture<V: View>(_ g: Game, _ name: String, @ViewBuilder _ overlay: () -> V) throws {
        g.updateExposure(100)
        _ = try FrameRenderer(game: g).snapshot() // 先更新鏡頭，標籤才會在正確的位置
        g.advance(0.001)
        let scene = try #require(try FrameRenderer(game: g).snapshot()?.cgImage())
        let view = ZStack {
            Image(decorative: scene, scale: 2)
            overlay()
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .environment(\.pixelFontSize, 18)
        let host = NSHostingView(rootView: view)
        host.frame = CGRect(origin: .zero, size: Self.size)
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        let image = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: image)
        let folder = URL(filePath: ProcessInfo.processInfo.environment["SCREENSHOT_OUTPUT"]!)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try #require(image.representation(using: .png, properties: [:])).write(to: folder.appending(path: name + ".png"))
    }
    private func say(_ g: Game, _ text: String) { g.say(text); g.ui.messageLength = text.count }

    @Test func title() throws {
        let g = newGame(.dusk, 640, 458, .up)
        g.mode = .title
        g.time = 4
        try capture(g, "title") { TitleView(game: g, size: Self.size) }
    }

    // 截圖會放在 README，刻意不拍到小紫、特寫、圖鑑與結局，留給玩家自己發現

    @Test func study() throws {
        let g = newGame(.dusk, 150, 130, .up)
        (g.house.curtainStage, g.house.curtainWidth) = (1, 8)
        g.look()
        g.refreshProgress()
        try capture(g, "study") { HUDView(game: g, size: Self.size) }
    }

    @Test func living() throws {
        let g = newGame(.night, 690, 226, .left)
        g.house.floorLampOn = true
        g.lights[.living] = 0
        g.lightLevel = g.lights
        g.look()
        g.refreshProgress()
        say(g, "到家了。小紫不在架子上，一定又躲起來了。找不到就按 Q 叫牠一聲。")
        try capture(g, "living") { HUDView(game: g, size: Self.size) }
    }
}
