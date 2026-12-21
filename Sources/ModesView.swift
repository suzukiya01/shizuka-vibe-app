import SwiftUI

// モード：振動で時刻・呼吸ガイド・ポモドーロ
struct ModesView: View {
    @EnvironmentObject var vibe: VibeEngine
    @StateObject private var pomo = Pomodoro()
    @StateObject private var breath = Breath()
    @AppStorage("pomoWork") private var work = 25
    @AppStorage("pomoRest") private var rest = 5
    @AppStorage("breathPattern") private var pattern = 0

    private let patterns: [(String, Int, Int, Int)] = [
        ("4-4-4（整える）", 4, 4, 4),
        ("4-7-8（落ち着く）", 4, 7, 8),
        ("5-0-5（ゆっくり）", 5, 0, 5)
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section("振動で時刻を伝える") {
                    Text("長い振動＝時（12時間）、短い振動＝15分単位。画面を見ずに今の時刻がわかります。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button("いまの時刻を振動で") {
                        vibe.tellTime()
                    }
                }
                Section("呼吸ガイド") {
                    Picker("リズム", selection: $pattern) {
                        ForEach(0..<patterns.count, id: \.self) { i in
                            Text(patterns[i].0).tag(i)
                        }
                    }
                    if breath.running {
                        BreathCircle(progress: breath.progress, label: breath.phaseName)
                            .frame(height: 200)
                        Button("止める", role: .destructive) {
                            breath.stop()
                        }
                    } else {
                        Button("始める") {
                            let p = patterns[pattern]
                            breath.start(engine: vibe, inhale: p.1, hold: p.2, exhale: p.3)
                        }
                    }
                }
                Section("ポモドーロ") {
                    Stepper("集中 \(work)分", value: $work, in: 5...60, step: 5)
                    Stepper("休憩 \(rest)分", value: $rest, in: 1...30)
                    if pomo.running {
                        HStack {
                            Text(pomo.isWork ? "集中" : "休憩")
                                .bold()
                                .foregroundStyle(pomo.isWork ? Theme.accent : Color.secondary)
                            Spacer()
                            Text(Theme.mmss(pomo.remaining))
                                .font(.title2.monospacedDigit())
                        }
                        Text("\(pomo.round)回目　集中の終わりは3回、休憩の終わりは2回震えます")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Button("止める", role: .destructive) {
                            pomo.stop()
                        }
                    } else {
                        Button("始める") {
                            pomo.start(engine: vibe, work: work, rest: rest)
                        }
                    }
                }
            }
            .navigationTitle("モード")
        }
    }
}

struct BreathCircle: View {
    let progress: Double
    let label: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.accent.opacity(0.15))
                .overlay(Circle().stroke(Theme.accent, lineWidth: 3))
                .scaleEffect(reduceMotion ? 1.0 : 0.45 + 0.55 * progress)
            Text(label)
                .font(.title2.bold())
        }
        .frame(maxWidth: .infinity)
    }
}
