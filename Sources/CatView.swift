import SwiftUI
import UIKit

// 看板キャラ：怠惰な猫。セットすると「後で起こしてくれ」、鳴ると悪態をついて渋々起きる
enum CatArt {
    static let image: UIImage? = {
        let s = b64.filter { !$0.isWhitespace }
        guard let d = Data(base64Encoded: s) else { return nil }
        return UIImage(data: d)
    }()

    static let grumbles = [
        "まだ、早いんじゃないか？",
        "……あと5分だけ",
        "起きてる、起きてるって",
        "震わせるなよ…",
        "はいはい、わかったよ",
        "もう時間か。早すぎだろ",
        "夢の途中だったのに"
    ]

    private static let b64 = """
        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
        4gAAAABJRU5ErkJggg==
        """
}

// 吹き出しつきの猫
struct CatView: View {
    var line: String
    var width: CGFloat = 200
    var awake = false
    var onDark = false
    @State private var tilt = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 8) {
            Text(line.isEmpty ? " " : line)
                .font(.subheadline.bold())
                .foregroundStyle(onDark ? Color.black : Color.primary)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(onDark ? Color.white : Color(.secondarySystemBackground))
                )
                .opacity(line.isEmpty ? 0 : 1)
                .offset(y: line.isEmpty ? 4 : 0)
                .animation(.easeOut(duration: 0.3), value: line)
            if let img = CatArt.image {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFit()
                    .frame(width: width)
                    .rotationEffect(.degrees(tilt), anchor: UnitPoint(x: 0.7, y: 0.8))
                    .accessibilityLabel("ねむそうな猫")
            }
        }
        .onAppear {
            guard awake && !reduceMotion else { return }
            wobble(4)
        }
    }

    // 起こされて、もぞもぞ動く
    private func wobble(_ n: Int) {
        guard n > 0 else {
            withAnimation(.easeOut(duration: 0.2)) { tilt = 0 }
            return
        }
        withAnimation(.easeOut(duration: 0.2)) { tilt = -7 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            withAnimation(.easeOut(duration: 0.2)) { tilt = 4 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                wobble(n - 1)
            }
        }
    }
}

// 鳴ったときの画面：猫が悪態をつきながら起きる
struct WakeOverlay: View {
    let title: String
    let memo: String
    let onStop: () -> Void
    @State private var grumble = CatArt.grumbles.randomElement() ?? ""

    var body: some View {
        ZStack {
            Color.black.opacity(0.88).ignoresSafeArea()
            VStack(spacing: 20) {
                Text(title)
                    .font(.system(size: 56, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                if !memo.isEmpty {
                    Text(memo)
                        .font(.title2.bold())
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }
                CatView(line: grumble, width: 220, awake: true, onDark: true)
                Button {
                    onStop()
                } label: {
                    Text("止める")
                        .font(.title3.bold())
                        .foregroundStyle(.black)
                        .frame(width: 220, height: 56)
                        .background(Theme.accent, in: Capsule())
                }
            }
        }
    }
}
