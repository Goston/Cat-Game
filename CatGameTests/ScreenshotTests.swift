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

    @Test func study() throws {
        let g = newGame(.dusk, 192, 80, .up)
        g.save.order = [3, 0, 1, 2, 4, 5, 6, 7, 8, 9, 10, 11]
        (g.house.curtainStage, g.house.curtainWidth) = (1, 8)
        g.look()
        g.refreshProgress()
        say(g, "「書房裡想看夜景，得先把窗簾拉開。」")
        try capture(g, "study") { HUDView(game: g, size: Self.size) }
    }

    @Test func living() throws {
        let g = newGame(.night, 690, 226, .left)
        g.save.cat = 12
        g.save.seen = Array(Catalog.items.map(\.thing).prefix(61))
        g.house.tvChannel = 1; g.house.floorLampOn = true; g.house.vinylPlaying = true; g.house.outfit = 3; g.house.hatOn = true
        g.lights[.living] = 0
        g.lightLevel = g.lights
        g.pet.following = true
        (g.pet.x, g.pet.y, g.pet.facing) = (714, 230, .left)
        g.look()
        g.refreshProgress()
        say(g, "唱針落下，音樂從客廳慢慢飄到走廊。")
        try capture(g, "living") { HUDView(game: g, size: Self.size) }
    }

    @Test func desk() throws {
        let g = newGame(.night, 107, 106, .up)
        g.sitAtDesk()
        g.house.typedCount = 640
        g.time = 12
        g.updateCloseUpBar()
        g.ui.messageVisible = false
        try capture(g, "desk") { HUDView(game: g, size: Self.size) }
    }

    @Test func book() throws {
        let g = newGame(.day, 340, 408, .up)
        g.save.cat = 7
        g.save.t = 512
        g.save.seen = Catalog.items.map(\.thing).filter { ![.cooker, .snack, .trash, .tank, .robe].contains($0) }
        g.openBook(true)
        try capture(g, "book") { HUDView(game: g, size: Self.size); BookView(game: g) }
    }

    @Test func ending() throws {
        for (name, t) in [("ending-walk", 16.4), ("ending-stars", 35.4)] {
            let g = newGame(.dusk, 640, 458, .down)
            g.save.calls = 23
            g.beginEnding()
            for _ in 0..<Int(t / 0.05) { g.time += 0.05; g.step(0.05) }
            g.ui.fadeOpacity = 0
            try capture(g, name) { EndingView(game: g, size: Self.size) }
        }
    }
}
