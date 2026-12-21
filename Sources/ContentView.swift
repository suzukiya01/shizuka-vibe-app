import SwiftUI

struct ContentView: View {
    @EnvironmentObject var vibe: VibeEngine
    @State private var seconds = 30
    @State private var interval = 1.0
    @State private var intensity = 1.0
    @State private var count = 0
    @AppStorage("lockSound") private var lockSound = 4095

    private let secOptions = [10, 30, 60, 300, 600]
    private let countOptions = [0, 5, 10, 30]
    private let lockOptions: [(Int, String)] = [(4095, "強（通常の振動）"), (1521, "中（トントントン）"), (1520, "弱（ポン）"), (1519, "最弱（コツ）")]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing: 8) {
                        Text(timeText)
                            .font(.system(size: 64, weight: .medium, design: .rounded))
                            .monospacedDigit()
                        Text(statusText)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    if vibe.phase == .idle {
                        Button {
                            apply()
                            vibe.start(seconds: seconds)
                        } label: {
                            Text("スタート").font(.title3.bold()).frame(maxWidth: .infinity)
                        }
                    } else {
                        Button(role: .destructive) {
                            vibe.stop()
                        } label: {
                            Text("止める").font(.title3.bold()).frame(maxWidth: .infinity)
                        }
                    }
                }
                Section("タイマー") {
                    Picker("待つ時間", selection: $seconds) {
                        ForEach(secOptions, id: \.self) { s in
                            Text(label(s)).tag(s)
                        }
                    }
                }
                Section("振動") {
                    VStack(alignment: .leading) {
                        Text("振動の間隔 \(String(format: "%.1f", interval))秒")
                        Slider(value: $interval, in: 0.5...3.0, step: 0.5)
                    }
                    Picker("回数", selection: $count) {
                        ForEach(countOptions, id: \.self) { c in
                            Text(c == 0 ? "止めるまで" : "\(c)回").tag(c)
                        }
                    }
                    VStack(alignment: .leading) {
                        Text("強さ（画面表示中のみ） \(Int(intensity * 100))%")
                        Slider(value: $intensity, in: 0.1...1.0)
                    }
                    Button("強さを試す") {
                        apply()
                        vibe.playStrength()
                    }
                    Picker("ロック中の強さ", selection: $lockSound) {
                        ForEach(lockOptions, id: \.0) { o in
                            Text(o.1).tag(o.0)
                        }
                    }
                    Button("ロック中と同じ振動を試す（1回）") {
                        apply()
                        vibe.systemPulse()
                    }
                }
                Section("記録") {
                    ForEach(Array(vibe.log.enumerated()), id: \.offset) { item in
                        Text(item.element).font(.footnote.monospaced())
                    }
                }
                Section {
                    Text("試し方：スタートを押したらすぐ画面をロックして、時間になったらポケットの中で震えるか確かめてください。止めるときはロックを解除して「止める」を押します。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("しずか時計 試作")
        }
    }

    private var timeText: String {
        switch vibe.phase {
        case .idle: return mmss(seconds)
        case .waiting: return mmss(vibe.remaining)
        case .firing: return "時間です"
        }
    }

    private var statusText: String {
        switch vibe.phase {
        case .idle: return "待機していません"
        case .waiting: return "待機中（ロックしてOK）"
        case .firing: return "振動中"
        }
    }

    private func apply() {
        vibe.interval = interval
        vibe.intensity = Float(intensity)
        vibe.maxPulses = count
        vibe.lockSound = lockSound
    }

    private func label(_ s: Int) -> String {
        s < 60 ? "\(s)秒" : "\(s / 60)分"
    }

    private func mmss(_ s: Int) -> String {
        String(format: "%02d:%02d", s / 60, s % 60)
    }
}
