import SwiftUI

struct ContentView: View {
    @EnvironmentObject var vibe: VibeEngine
    @AppStorage("timerH") private var timerH = 0
    @AppStorage("timerM") private var timerM = 5
    @AppStorage("timerS") private var timerS = 0
    @State private var interval = 1.0
    @State private var intensity = 1.0
    @State private var count = 0
    @AppStorage("lockSound") private var lockSound = 9999
    @AppStorage("repeatOn") private var repeatOn = false
    @AppStorage("repeatMin") private var repeatMin = 5
    @AppStorage("repeatSec") private var repeatSec = 0
    @AppStorage("repeatPulses") private var repeatPulses = 2
    @AppStorage("repeatLevel") private var repeatLevel = 9999
    @AppStorage("warn5") private var warn5 = false
    @AppStorage("warn1") private var warn1 = false
    @AppStorage("notifyMode") private var notifyMode = 0
    @AppStorage("lightLevel") private var lightLevel = 0.5
    @AppStorage("lightNightOff") private var lightNightOff = false
    @AppStorage("autoStop") private var autoStop = 0

    private let secOptions = [10, 30, 60, 180, 300, 600, 900, 1800, 3600]
    private let countOptions = [0, 5, 10, 30]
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
                    if vibe.phase == .idle {
                        Button {
                            apply()
                            vibe.start(seconds: repeatOn ? repeatTotal : seconds)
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
                        vibe.test(after: 10)
                    }
                } header: {
                    Text("知らせ方")
                } footer: {
                    Text("光はカメラ横のライトを点滅させます。スケジュールや降りる駅の知らせにも同じ設定が使われます。テストを押したら画面をロックして、ロック中の動きを確かめてください。")
                }
                Section("くり返し") {
                    Toggle("一定間隔でくり返す", isOn: $repeatOn)
                    if repeatOn {
                        HStack(spacing: 0) {
                            Picker("分", selection: $repeatMin) {
                                ForEach(0..<61, id: \.self) { m in
                                    Text("\(m)分").tag(m)
                                }
                            }
                            .pickerStyle(.wheel)
                            .labelsHidden()
                            .frame(maxWidth: .infinity)
                            .clipped()
                            Picker("秒", selection: $repeatSec) {
                                ForEach(0..<60, id: \.self) { s in
                                    Text("\(s)秒").tag(s)
                                }
                            }
                            .pickerStyle(.wheel)
                            .labelsHidden()
                            .frame(maxWidth: .infinity)
                            .clipped()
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
                if !repeatOn {
                    Section("タイマー") {
                        // 1秒単位で合わせられるダイヤル（時・分・秒）
                        HStack(spacing: 0) {
                            Picker("時間", selection: $timerH) {
                                ForEach(0..<13, id: \.self) { h in
                                    Text("\(h)時間").tag(h)
                                }
                            }
                            .pickerStyle(.wheel)
                            .labelsHidden()
                            .frame(maxWidth: .infinity)
                            .clipped()
                            Picker("分", selection: $timerM) {
                                ForEach(0..<60, id: \.self) { m in
                                    Text("\(m)分").tag(m)
                                }
                            }
                            .pickerStyle(.wheel)
                            .labelsHidden()
                            .frame(maxWidth: .infinity)
                            .clipped()
                            Picker("秒", selection: $timerS) {
                                ForEach(0..<60, id: \.self) { s in
                                    Text("\(s)秒").tag(s)
                                }
                            }
                            .pickerStyle(.wheel)
                            .labelsHidden()
                            .frame(maxWidth: .infinity)
                            .clipped()
                        }
                        .frame(height: 150)
                        // よく使う時間はワンタップで
                        HStack(spacing: 8) {
                            ForEach([1, 3, 5, 10, 30], id: \.self) { m in
                                Button("\(m)分") {
                                    timerH = 0
                                    timerM = m
                                    timerS = 0
                                }
                                .buttonStyle(.bordered)
                                .font(.footnote)
                                .frame(maxWidth: .infinity)
                            }
                        }
                        Toggle("残り5分で予告（1回）", isOn: $warn5)
                        Toggle("残り1分で予告（2回）", isOn: $warn1)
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
            .navigationTitle("タイマー")
        }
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
        case .waiting: return mmss(vibe.remaining)
        case .firing: return repeatOn ? "ブル" : "時間です"
        }
    }

    private var statusText: String {
        switch vibe.phase {
        case .idle: return "待機していません"
        case .waiting: return repeatOn ? "くり返し中（ロックしてOK）" : "待機中（ロックしてOK）"
        case .firing: return "振動中"
        }
    }

    private func apply() {
        if repeatOn {
            vibe.interval = 0.7
            vibe.maxPulses = repeatPulses
            vibe.lockSound = repeatLevel
            vibe.intensity = levelIntensity(repeatLevel)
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

    private func levelIntensity(_ level: Int) -> Float {
        switch level {
        case 9999, 4095: return 1.0
        case 1521: return 0.7
        case 1520: return 0.45
        default: return 0.25
        }
    }

    private func label(_ s: Int) -> String {
        s < 60 ? "\(s)秒" : "\(s / 60)分"
    }

    private func mmss(_ s: Int) -> String {
        if s >= 3600 {
            return String(format: "%d:%02d:%02d", s / 3600, s % 3600 / 60, s % 60)
        }
        return String(format: "%02d:%02d", s / 60, s % 60)
    }
}
