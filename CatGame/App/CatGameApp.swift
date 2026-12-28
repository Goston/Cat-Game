import SwiftUI

@main
struct CatGameApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        Window("小紫躲貓貓", id: "game") {
            RootView(game: delegate.game)
                .frame(minWidth: 720, minHeight: 520)
        }
        .defaultSize(width: 1280, height: 800)
        .windowResizability(.contentMinSize)
        .commands { CommandGroup(replacing: .help) {} }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    let game = Game(defaults: .standard, sound: GameAudio())

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationWillTerminate(_ notification: Notification) { if game.mode != .title { game.keep() } }
}
