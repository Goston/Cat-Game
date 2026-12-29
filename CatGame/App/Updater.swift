import Combine
import Sparkle

/// 檢查更新：每天自動檢查一次，也可以從選單手動檢查。發現新版會先通知，由玩家決定要不要更新。
final class Updater: ObservableObject {
    @Published private(set) var canCheck = false
    private let controller: SPUStandardUpdaterController

    init() {
        // 跑測試時 App 只是宿主，不連線檢查
        let isTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        controller = SPUStandardUpdaterController(startingUpdater: !isTesting, updaterDelegate: nil, userDriverDelegate: nil)
        controller.updater.publisher(for: \.canCheckForUpdates).assign(to: &$canCheck)
    }

    func check() { controller.updater.checkForUpdates() }
}
