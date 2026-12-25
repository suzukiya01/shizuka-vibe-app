import SwiftUI

// デザインとUIまとめ（2026-12-18）に沿った共通の色・強さの定義
// 色は3色まで：ベース（システムの白/黒）・メイン（文字色）・アクセント（オレンジ）
enum Theme {
    static let accent = Color(red: 1.0, green: 0.435, blue: 0.31)
    static let track = Color.primary.opacity(0.1)

    // 振動の強さ（ロック中はiOSのシステム振動、画面表示中は強さを数値で再現）
    // 9999＝最強：iOSの「強」を間を空けず2回つなげて、長く大きく震わせる
    static let levels: [(Int, String)] = [(9999, "最強"), (4095, "強"), (1521, "中"), (1520, "弱"), (1519, "最弱")]

    static func intensity(_ level: Int) -> Float {
        switch level {
        case 9999, 4095: return 1.0
        case 1521: return 0.7
        case 1520: return 0.45
        default: return 0.25
        }
    }

    static func mmss(_ s: Int) -> String {
        String(format: "%02d:%02d", max(0, s) / 60, max(0, s) % 60)
    }
}
