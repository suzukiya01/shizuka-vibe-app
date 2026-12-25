import ActivityKit
import AppIntents
import Foundation

// ロック画面・ダイナミックアイランドに出す残り時間の情報（アプリと部品で共有）
struct TimerAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var endDate: Date
        var paused: Bool
        var remaining: Int
        var firing: Bool
    }

    var title: String
}

// ロック画面の「止める」ボタン（アプリ側で受け取って止める）
struct StopTimerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "止める"

    func perform() async throws -> some IntentResult {
        await MainActor.run {
            NotificationCenter.default.post(name: Notification.Name("shizukaStop"), object: nil)
        }
        return .result()
    }
}
