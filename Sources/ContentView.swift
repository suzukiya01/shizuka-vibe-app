import SwiftUI

// タイマーで保存しておく時間（名前つき）
struct MyTimer: Codable, Hashable {
    var n: String
    var s: Int
}

struct ContentView: View {
    @EnvironmentObject var vibe: VibeEngine
    @AppStorage("timerH") private var timerH = 0
    @AppStorage("timerM") private var timerM = 5
    @AppStorage("timerS") private var timerS = 0
    @AppStorage("pulseInterval") private var interval = 1.0
    @AppStorage("pulseCount") private var count = 0
    @AppStorage("hapticIntensity") private var intensity = 1.0
    @AppStorage("lockSound") private var lockSound = 9999
    @AppStorage("repeatOn") private var repeatOn = false
    @AppStorage("repeatMin") private var repeatMin = 5
    @AppStorage("repeatSec") private var repeatSec = 0
    @AppStorage("repeatPulses") private var repeatPulses = 2
    @AppStorage("repeatLevel") private var repeatLevel = 9999
    @AppStorage("warn5") private var warn5 = false
    @AppStorage("warn1") private var warn1 = false
    @AppStorage("myTimers") private var myTimersData = "[]"
    @State private var showSettings = false
    @State private var showSave = false
    @State private var newName = ""

    private let lockOptions: [(Int, String)] = [(9999, "最強（強を2回つなげる）"), (4095, "強（通常の振動）"), (1521, "中（トントントン）"), (1520, "弱（ポン）"), (1519, "最弱（コツ）")]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing: 8) {
                        CatView(line: vibe.catLine, width: 150)
                        Text(timeText)
                            .font(.system(size: 64, weight: .medium, design: .rounded))
                            .monospacedDigit()
                        Text(statusText)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    controls
                }

                if !repeatOn {
                    Section("時間") {
                        // 1秒単位で合わせられるダイヤル（時・分・秒）
                        HStack(spacing: 0) {
                            wheel("時間", $timerH, 13, "時間")
                            wheel("分", $timerM, 60, "分")
                            wheel("秒", $timerS, 60, "秒")
                        }
                        .frame(height: 150)
                        // よく使う時間はワンタップで
                        HStack(spacing: 8) {
                            ForEach([1, 3, 5, 10, 30], id: \.self) { m in
                                Button("\(m)分") {
                                    setTime(m * 60)
                                }
                                .buttonStyle(.bordered)
                                .font(.footnote)
                                .frame(maxWidth: .infinity)
                            }
                        }
                        Toggle("残り5分で予告（1回）", isOn: $warn5)
                        Toggle("残り1分で予告（2回）", isOn: $warn1)
                    }

                    Section {
                        ForEach(myTimers, id: \.self) { t in
                            Button {
                                setTime(t.s)
                            } label: {
                                HStack {
                                    Text(t.n)
                                    Spacer()
                                    Text(mmss(t.s))
                                        .monospacedDigit()
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .foregroundStyle(.primary)
                        }
                        .onDelete { idx in
                            var list = myTimers
                            list.remove(atOffsets: idx)
                            saveTimers(list)
                        }
                        Button("今の時間を名前をつけて保存") {
                            newName = ""
                            showSave = true
                        }
                    } header: {
                        Text("マイタイマー")
                    } footer: {
                        Text("タップでその時間をセット。左にスワイプで削除できます。")
                    }
                }

                Section("くり返し") {
                    Toggle("一定間隔でくり返す", isOn: $repeatOn)
                    if repeatOn {
                        HStack(spacing: 0) {
                            wheel("分", $repeatMin, 61, "分")
                            wheel("秒", $repeatSec, 60, "秒")
                        }
                        .frame(height: 150)
                        Text("\(repeatText)ごとに震えます")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Picker("1回に震える回数", selection: $repeatPulses) {
                            ForEach([1, 2, 3], id: \.self) { n in
                                Text("\(n)回").tag(n)
                            }
                        }
                        Picker("強さ", selection: $repeatLevel) {
                            ForEach(lockOptions, id: \.0) { o in
                                Text(o.1).tag(o.0)
                            }
                        }
                        Button("この強さを試す") {
                            vibe.lockSound = repeatLevel
                            vibe.systemPulse()
                        }
                    }
                }
            }
            .navigationTitle("タイマー")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("設定")
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
                    .environmentObject(vibe)
            }
            .alert("名前をつけて保存", isPresented: $showSave) {
                TextField("例：歯みがき", text: $newName)
                Button("保存") {
                    let name = newName.trimmingCharacters(in: .whitespaces)
                    saveTimers(myTimers + [MyTimer(n: name.isEmpty ? mmss(seconds) : name, s: seconds)])
                }
                Button("やめる", role: .cancel) {}
            } message: {
                Text("\(mmss(seconds)) を保存します")
            }
        }
    }

    // 状態に合わせた操作ボタン
    @ViewBuilder
    private var controls: some View {
        switch vibe.phase {
        case .idle:
            Button {
                apply()
                vibe.start(seconds: repeatOn ? repeatTotal : seconds)
            } label: {
                Text("スタート").font(.title3.bold()).frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(.borderedProminent)
        case .waiting, .paused:
            HStack(spacing: 10) {
                if !repeatOn {
                    Button {
                        if vibe.phase == .paused {
                            vibe.resume()
                        } else {
                            vibe.pause()
                        }
                    } label: {
                        Text(vibe.phase == .paused ? "再開" : "一時停止").frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                    Button {
                        vibe.extend(60)
                    } label: {
                        Text("+1分").frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                }
                Button(role: .destructive) {
                    vibe.stop()
                } label: {
                    Text("止める").frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
            }
        case .firing:
            HStack(spacing: 10) {
                if !repeatOn {
                    Button {
                        vibe.extend(60)
                    } label: {
                        Text("あと1分").frame(maxWidth: .infinity, minHeight: 50)
                    }
                    .buttonStyle(.bordered)
                }
                Button(role: .destructive) {
                    vibe.stop()
                } label: {
                    Text("止める").font(.title3.bold()).frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }

    private func wheel(_ title: String, _ value: Binding<Int>, _ count: Int, _ unit: String) -> some View {
        Picker(title, selection: value) {
            ForEach(0..<count, id: \.self) { v in
                Text("\(v)\(unit)").tag(v)
            }
        }
        .pickerStyle(.wheel)
        .labelsHidden()
        .frame(maxWidth: .infinity)
        .clipped()
    }

    private var myTimers: [MyTimer] {
        (try? JSONDecoder().decode([MyTimer].self, from: Data(myTimersData.utf8))) ?? []
    }

    private func saveTimers(_ list: [MyTimer]) {
        if let d = try? JSONEncoder().encode(list), let s = String(data: d, encoding: .utf8) {
            myTimersData = s
        }
    }

    private func setTime(_ s: Int) {
        timerH = min(12, s / 3600)
        timerM = s % 3600 / 60
        timerS = s % 60
    }

    private var seconds: Int {
        max(1, timerH * 3600 + timerM * 60 + timerS)
    }

    private var repeatTotal: Int {
        max(1, repeatMin * 60 + repeatSec)
    }

    private var repeatText: String {
        let t = repeatTotal
        if t < 60 { return "\(t)秒" }
        if t % 60 == 0 { return "\(t / 60)分" }
        return "\(t / 60)分\(t % 60)秒"
    }

    private var timeText: String {
        switch vibe.phase {
        case .idle: return mmss(repeatOn ? repeatTotal : seconds)
        case .waiting, .paused: return mmss(vibe.remaining)
        case .firing: return repeatOn ? "ブル" : "時間です"
        }
    }

    private var statusText: String {
        switch vibe.phase {
        case .idle: return "待機していません"
        case .waiting: return repeatOn ? "くり返し中（ロックしてOK）" : "待機中（ロックしてOK）"
        case .paused: return "一時停止中"
        case .firing: return "振動中"
        }
    }

    private func apply() {
        if repeatOn {
            vibe.interval = 0.7
            vibe.maxPulses = repeatPulses
            vibe.lockSound = repeatLevel
            vibe.intensity = Theme.intensity(repeatLevel)
            vibe.repeatEvery = repeatTotal
            vibe.warnAt = []
        } else {
            vibe.interval = interval
            vibe.intensity = Float(intensity)
            vibe.maxPulses = count
            vibe.lockSound = lockSound
            vibe.repeatEvery = 0
            vibe.warnAt = (warn5 ? [300] : []) + (warn1 ? [60] : [])
        }
    }

    private func mmss(_ s: Int) -> String {
        if s >= 3600 {
            return String(format: "%d:%02d:%02d", s / 3600, s % 3600 / 60, s % 60)
        }
        return String(format: "%02d:%02d", s / 60, s % 60)
    }
}
