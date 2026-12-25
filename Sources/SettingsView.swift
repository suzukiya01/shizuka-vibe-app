import SwiftUI

// 設定（タイマー画面と時計画面の歯車から開く）
struct SettingsView: View {
    @EnvironmentObject var vibe: VibeEngine
    @Environment(\.dismiss) private var dismiss
    @AppStorage("notifyMode") private var notifyMode = 0
    @AppStorage("lightLevel") private var lightLevel = 0.5
    @AppStorage("lightNightOff") private var lightNightOff = false
    @AppStorage("autoStop") private var autoStop = 0
    @AppStorage("lockSound") private var lockSound = 9999
    @AppStorage("pulseInterval") private var interval = 1.0
    @AppStorage("pulseCount") private var count = 0
    @AppStorage("hapticIntensity") private var intensity = 1.0
    @AppStorage("useRhythm") private var useRhythm = false
    @State private var taps: [Date] = []
    @State private var savedBeats = (UserDefaults.standard.array(forKey: "rhythm") as? [Double])?.count ?? 0

    private let lockOptions: [(Int, String)] = [(9999, "最強（強を2回つなげる）"), (4095, "強（通常の振動）"), (1521, "中（トントントン）"), (1520, "弱（ポン）"), (1519, "最弱（コツ）")]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("知らせ方", selection: $notifyMode) {
                        Text("振動").tag(0)
                        Text("振動＋光").tag(1)
                        Text("光だけ").tag(2)
                    }
                    .pickerStyle(.segmented)
                    if notifyMode != 0 {
                        VStack(alignment: .leading) {
                            Text("光の明るさ \(Int(lightLevel * 100))%")
                            Slider(value: $lightLevel, in: 0.1...1.0)
                        }
                        Button("光を試す") {
                            vibe.flash(0.6)
                        }
                        Toggle("夜（22時〜7時）は光らせない", isOn: $lightNightOff)
                    }
                    Picker("止め忘れたら自動で止める", selection: $autoStop) {
                        Text("止めない").tag(0)
                        Text("1分後").tag(60)
                        Text("3分後").tag(180)
                        Text("5分後").tag(300)
                    }
                    Button("10秒後に今の設定でテスト") {
                        vibe.lockSound = lockSound
                        vibe.test(after: 10)
                    }
                } header: {
                    Text("知らせ方")
                } footer: {
                    Text("光はカメラ横のライトを点滅させます。テストを押したら画面をロックして、ロック中の動きを確かめてください。")
                }

                Section("振動の強さ") {
                    Picker("ロック中の強さ", selection: $lockSound) {
                        ForEach(lockOptions, id: \.0) { o in
                            Text(o.1).tag(o.0)
                        }
                    }
                    Button("この強さを試す（1回）") {
                        vibe.lockSound = lockSound
                        vibe.systemPulse()
                    }
                    VStack(alignment: .leading) {
                        Text("振動の間隔 \(String(format: "%.1f", interval))秒")
                        Slider(value: $interval, in: 0.5...3.0, step: 0.5)
                    }
                    Picker("回数", selection: $count) {
                        ForEach([0, 5, 10, 30], id: \.self) { c in
                            Text(c == 0 ? "止めるまで" : "\(c)回").tag(c)
                        }
                    }
                    VStack(alignment: .leading) {
                        Text("強さ（画面表示中のみ） \(Int(intensity * 100))%")
                        Slider(value: $intensity, in: 0.1...1.0)
                    }
                }

                Section {
                    // リズムを作る：枠をタップした間隔がそのまま振動になる
                    Text(taps.isEmpty ? "ここをリズムよくタップ" : "\(taps.count)打")
                        .font(.title3.bold())
                        .frame(maxWidth: .infinity, minHeight: 120)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(Theme.accent, lineWidth: 2)
                        )
                        .contentShape(Rectangle())
                        .onTapGesture {
                            if taps.count < 10 {
                                taps.append(Date())
                                vibe.pulseLevel(1520)
                            }
                        }
                    HStack {
                        Button("保存") {
                            saveRhythm()
                        }
                        .disabled(taps.count < 2)
                        Spacer()
                        Button("やり直す") {
                            taps = []
                        }
                        Spacer()
                        Button("試す") {
                            vibe.lockSound = lockSound
                            vibe.playRhythm()
                        }
                        .disabled(savedBeats == 0)
                    }
                    .buttonStyle(.borderless)
                    Toggle("鳴る時はこのリズムで震える", isOn: $useRhythm)
                        .disabled(savedBeats == 0)
                } header: {
                    Text("リズムを作る")
                } footer: {
                    Text(savedBeats == 0 ? "2打以上タップして「保存」を押してください（最大10打）。" : "保存済み：\(savedBeats + 1)打のリズム")
                }

                Section("記録") {
                    ForEach(Array(vibe.log.enumerated()), id: \.offset) { item in
                        Text(item.element).font(.footnote.monospaced())
                    }
                }
            }
            .navigationTitle("設定")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("閉じる") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func saveRhythm() {
        var gaps: [Double] = []
        for i in 1..<taps.count {
            let g = taps[i].timeIntervalSince(taps[i - 1])
            gaps.append(min(max(g, 0.15), 2.0))
        }
        UserDefaults.standard.set(gaps, forKey: "rhythm")
        savedBeats = gaps.count
        taps = []
        vibe.addLog("リズムを保存（\(gaps.count + 1)打）")
    }
}
