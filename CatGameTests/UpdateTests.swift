import Foundation
import Testing
@testable import CatGame

/// 檢查更新的設定。任何一項缺少或寫錯，已經安裝的版本就收不到之後的更新。
struct UpdateTests {
    private func info(_ key: String) -> Any? { Bundle.main.object(forInfoDictionaryKey: key) }

    @Test("更新來源使用 HTTPS，並指向儲存庫裡的更新清單")
    func feed() throws {
        let url = try #require((info("SUFeedURL") as? String).flatMap(URL.init(string:)))
        #expect(url.scheme == "https")
        #expect(url.host() == "raw.githubusercontent.com")
        #expect(url.path() == "/Goston/Cat-Game/main/appcast.xml")
    }

    @Test("內含有效的公鑰，並在解壓縮前先驗證簽章")
    func signature() throws {
        let key = try #require((info("SUPublicEDKey") as? String).flatMap { Data(base64Encoded: $0) })
        #expect(key.count == 32)
        #expect(info("SUVerifyUpdateBeforeExtraction") as? Bool == true)
        #expect(info("SUEnableAutomaticChecks") as? Bool == true)
    }

    @Test("建置號是可以比較大小的整數")
    func buildNumber() throws {
        let build = try #require((info("CFBundleVersion") as? String).flatMap(Int.init))
        #expect(build >= 4)
    }
}
