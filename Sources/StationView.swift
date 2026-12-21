import SwiftUI
import PhotosUI

struct StationView: View {
    @EnvironmentObject var vibe: VibeEngine
    @StateObject private var watcher = StationWatcher()
    @AppStorage("lockSound") private var lockSound = 4095
    @State private var pick: PhotosPickerItem?
    @State private var reading = false
    @State private var station = ""
    @State private var arrival = Date()
    @State private var depText = ""
    @State private var minutesBefore = 3
    @State private var useLocation = true
    @State private var radius = 1000.0
    @State private var message = ""
    @State private var rawRows: [String] = []
    @State private var showRaw = false
    @State private var fireAt: Date?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    PhotosPicker(selection: $pick, matching: .screenshots) {
                        Label("乗換案内のスクショを選ぶ", systemImage: "photo.on.rectangle")
                    }
                    if reading {
                        ProgressView("読み取り中…")
                    }
                    if !message.isEmpty {
                        Text(message).font(.footnote).foregroundStyle(.secondary)
                    }
                } footer: {
                    Text("Yahoo!乗換案内などの経路画面のスクショから、降りる駅と到着時刻を読み取ります。")
                }
                Section("降りる駅") {
                    TextField("駅名", text: $station)
                    DatePicker("到着時刻", selection: $arrival, displayedComponents: .hourAndMinute)
                    if !depText.isEmpty {
                        Text(depText).font(.footnote).foregroundStyle(.secondary)
                    }
                }
                Section("知らせ方") {
                    Picker("到着の何分前", selection: $minutesBefore) {
                        ForEach([1, 2, 3, 5, 10], id: \.self) { m in
                            Text("\(m)分前").tag(m)
                        }
                    }
                    Toggle("駅に近づいたら震える（位置情報）", isOn: $useLocation)
                    if useLocation {
                        Picker("近づく距離", selection: $radius) {
                            Text("500m").tag(500.0)
                            Text("1km").tag(1000.0)
                            Text("2km").tag(2000.0)
                        }
                    }
                }
                Section {
                    if vibe.phase == .idle {
                        Button {
                            startAlarm()
                        } label: {
                            Text("降りる駅アラーム開始").font(.title3.bold()).frame(maxWidth: .infinity)
                        }
                        .disabled(station.isEmpty)
                    } else {
                        VStack(spacing: 4) {
                            Text(statusLine)
                            if watcher.watching {
                                Text(watcher.distanceText).foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        Button(role: .destructive) {
                            watcher.stop()
                            vibe.stop()
                        } label: {
                            Text("止める").font(.title3.bold()).frame(maxWidth: .infinity)
                        }
                    }
                }
                if !rawRows.isEmpty {
                    Section("読み取った文字") {
                        DisclosureGroup("表示する", isExpanded: $showRaw) {
                            ForEach(Array(rawRows.enumerated()), id: \.offset) { item in
                                Text(item.element).font(.footnote)
                            }
                        }
                    }
                }
            }
            .navigationTitle("降りる駅アラーム")
            .onChange(of: pick) { _, item in
                load(item)
            }
            .onChange(of: vibe.phase) { _, p in
                if p == .idle {
                    watcher.stop()
                }
            }
        }
    }

    private var statusLine: String {
        if vibe.phase == .firing {
            return "\(station) に着きます"
        }
        guard let f = fireAt else { return "待機中" }
        return "\(hm(f)) に震えます（到着\(minutesBefore)分前）"
    }

    private func load(_ item: PhotosPickerItem?) {
        guard let item = item else { return }
        reading = true
        message = ""
        Task {
            let data = try? await item.loadTransferable(type: Data.self)
            await MainActor.run {
                guard let data = data, let img = UIImage(data: data) else {
                    reading = false
                    message = "画像を読み込めませんでした"
                    return
                }
                RouteReader.read(img) { info, rows in
                    reading = false
                    rawRows = rows
                    if !info.arrStation.isEmpty {
                        station = info.arrStation
                    }
                    if let d = timeToday(info.arrTime) {
                        arrival = d
                    }
                    depText = info.depStation.isEmpty ? "" : "\(info.depTime) \(info.depStation) 発"
                    if info.arrStation.isEmpty {
                        message = "降りる駅を見つけられませんでした。手で入力してください。"
                    } else {
                        message = "読み取りました。駅名と到着時刻を確認してください。"
                    }
                }
            }
        }
    }

    private func startAlarm() {
        let arrive = nextOccurrence(arrival)
        let target = arrive.addingTimeInterval(Double(-minutesBefore * 60))
        fireAt = target
        vibe.lockSound = lockSound
        vibe.interval = 1.0
        vibe.maxPulses = 0
        vibe.repeatEvery = 0
        // 二段構え：本番の2分前に弱く予告（時刻）
        vibe.warnAt = [120]
        vibe.start(seconds: max(1, Int(target.timeIntervalSinceNow)))
        if useLocation {
            watcher.radius = radius
            let engine = vibe
            watcher.onArrive = {
                engine.fireNow(reason: "駅に近づきました")
            }
            // 二段構え：本番の距離の3倍で弱く1回予告（位置）
            watcher.onNear = {
                engine.buzz(pulses: 1, level: 1520)
                engine.addLog("もうすぐ降りる駅です（予告）")
            }
            watcher.search(station) { ok in
                if ok {
                    watcher.start()
                    message = "\(watcher.targetName) の場所を見張っています"
                } else {
                    message = "駅の場所が見つかりませんでした。時刻だけで知らせます。"
                }
            }
        }
    }

    private func timeToday(_ s: String) -> Date? {
        let parts = s.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2 else { return nil }
        return Calendar.current.date(bySettingHour: parts[0], minute: parts[1], second: 0, of: Date())
    }

    private func nextOccurrence(_ d: Date) -> Date {
        let cal = Calendar.current
        let c = cal.dateComponents([.hour, .minute], from: d)
        guard let today = cal.date(bySettingHour: c.hour ?? 0, minute: c.minute ?? 0, second: 0, of: Date()) else {
            return d
        }
        if today < Date().addingTimeInterval(-120) {
            return today.addingTimeInterval(86400)
        }
        return today
    }

    private func hm(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f.string(from: d)
    }
}
