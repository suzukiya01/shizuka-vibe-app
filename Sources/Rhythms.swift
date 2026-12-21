import Foundation

// ポモドーロ：集中と休憩を振動だけで自動でくり返す
final class Pomodoro: ObservableObject {
    @Published var running = false
    @Published var isWork = true
    @Published var remaining = 0
    @Published var round = 1

    private var workMin = 25
    private var restMin = 5
    private weak var engine: VibeEngine?
    private var timer: DispatchSourceTimer?
    private var end = Date()

    func start(engine: VibeEngine, work: Int, rest: Int) {
        self.engine = engine
        workMin = work
        restMin = rest
        engine.hold("pomo", true)
        running = true
        isWork = true
        round = 1
        begin(workMin)
        engine.addLog("ポモドーロ開始（集中\(work)分・休憩\(rest)分）")
    }

    private func begin(_ min: Int) {
        end = Date().addingTimeInterval(Double(min * 60))
        remaining = min * 60
        timer?.cancel()
        let t = DispatchSource.makeTimerSource(queue: .main)
        t.schedule(deadline: .now(), repeating: 0.5)
        t.setEventHandler { [weak self] in
            self?.tick()
        }
        t.resume()
        timer = t
    }

    private func tick() {
        let r = Int(ceil(end.timeIntervalSinceNow))
        remaining = max(0, r)
        if r <= 0 {
            if isWork {
                engine?.buzz(pulses: 3, level: 1521)
                isWork = false
                begin(restMin)
            } else {
                engine?.buzz(pulses: 2, level: 1520)
                isWork = true
                round += 1
                begin(workMin)
            }
        }
    }

    func stop() {
        timer?.cancel()
        timer = nil
        running = false
        engine?.hold("pomo", false)
    }
}

// 呼吸ガイド：吸う・止める・吐くを振動で案内する
final class Breath: ObservableObject {
    @Published var running = false
    @Published var phaseName = ""
    @Published var progress: Double = 0

    private struct Step {
        let name: String
        let seconds: Double
        let cue: [(Int, Double)]
    }

    private var steps: [Step] = []
    private var index = 0
    private var stepStart = Date()
    private weak var engine: VibeEngine?
    private var timer: DispatchSourceTimer?

    func start(engine: VibeEngine, inhale: Int, hold: Int, exhale: Int) {
        self.engine = engine
        steps = [Step(name: "吸う", seconds: Double(inhale), cue: [(1521, 0.3)])]
        if hold > 0 {
            steps.append(Step(name: "止める", seconds: Double(hold), cue: [(1519, 0.3)]))
        }
        steps.append(Step(name: "吐く", seconds: Double(exhale), cue: [(1520, 0.4), (1520, 0.4)]))
        engine.hold("breath", true)
        running = true
        index = 0
        enter()
        let t = DispatchSource.makeTimerSource(queue: .main)
        t.schedule(deadline: .now(), repeating: 0.05)
        t.setEventHandler { [weak self] in
            self?.tick()
        }
        t.resume()
        timer = t
    }

    private func enter() {
        let s = steps[index]
        phaseName = s.name
        stepStart = Date()
        engine?.play(s.cue)
    }

    private func tick() {
        let s = steps[index]
        let elapsed = Date().timeIntervalSince(stepStart)
        let frac = min(1.0, elapsed / max(0.1, s.seconds))
        switch s.name {
        case "吸う": progress = frac
        case "吐く": progress = 1.0 - frac
        default: progress = 1.0
        }
        if elapsed >= s.seconds {
            index = (index + 1) % steps.count
            enter()
        }
    }

    func stop() {
        timer?.cancel()
        timer = nil
        running = false
        phaseName = ""
        engine?.cancelSequence()
        engine?.hold("breath", false)
    }
}
