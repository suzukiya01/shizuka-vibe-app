import Foundation

// スケジュールモードの1スロット
struct Slot: Codable, Identifiable {
    var id: Int
    var on = false
    var hour = 9
    var minute = 0
    var pulses = 2
    var level = 1519
    var memo = ""
    var lastFired = ""
}

// 5つのスロットを保存し、ONの時刻になったら震えてメモを表示する
final class ScheduleStore: ObservableObject {
    @Published var slots: [Slot] {
        didSet {
            save()
            refresh()
        }
    }

    private weak var engine: VibeEngine?
    private var timer: DispatchSourceTimer?

    init() {
        if let d = UserDefaults.standard.data(forKey: "slots"),
           let s = try? JSONDecoder().decode([Slot].self, from: d),
           s.count == 5 {
            slots = s
        } else {
            slots = (0..<5).map { Slot(id: $0) }
        }
    }

    func attach(_ e: VibeEngine) {
        engine = e
        refresh()
    }

    var nextText: String? {
        let on = slots.filter { $0.on }
        guard !on.isEmpty else { return nil }
        let now = Calendar.current.dateComponents([.hour, .minute], from: Date())
        let nowMin = (now.hour ?? 0) * 60 + (now.minute ?? 0)
        let sorted = on.sorted { a, b in
            let da = (a.hour * 60 + a.minute - nowMin + 1440) % 1440
            let db = (b.hour * 60 + b.minute - nowMin + 1440) % 1440
            return da < db
        }
        guard let n = sorted.first else { return nil }
        let memo = n.memo.isEmpty ? "" : "・\(n.memo)"
        return String(format: "次のスケジュール %02d:%02d", n.hour, n.minute) + memo
    }

    private func save() {
        if let d = try? JSONEncoder().encode(slots) {
            UserDefaults.standard.set(d, forKey: "slots")
        }
    }

    private func refresh() {
        let anyOn = slots.contains { $0.on }
        engine?.hold("schedule", anyOn)
        if anyOn && timer == nil && engine != nil {
            let t = DispatchSource.makeTimerSource(queue: .main)
            t.schedule(deadline: .now(), repeating: 1.0)
            t.setEventHandler { [weak self] in
                self?.check()
            }
            t.resume()
            timer = t
        } else if !anyOn {
            timer?.cancel()
            timer = nil
        }
    }

    private func check() {
        let now = Date()
        let c = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: now)
        let key = String(format: "%04d%02d%02d%02d%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0, c.hour ?? 0, c.minute ?? 0)
        for i in slots.indices {
            let s = slots[i]
            if s.on && s.hour == c.hour && s.minute == c.minute && s.lastFired != key {
                slots[i].lastFired = key
                engine?.buzz(pulses: s.pulses, level: s.level)
                engine?.showAlert(String(format: "%02d:%02d", s.hour, s.minute), s.memo)
                engine?.addLog(String(format: "スケジュール %02d:%02d", s.hour, s.minute))
            }
        }
    }
}
