import Foundation
import ActivityKit
import AVFoundation
import AudioToolbox
import CoreHaptics
import UIKit

enum Phase {
    case idle, waiting, paused, firing
}

final class VibeEngine: ObservableObject {
    @Published var phase: Phase = .idle
    @Published var remaining: Int = 0
    @Published var log: [String] = []
    @Published var alertTitle: String?
    @Published var alertMemo: String = ""
    // 看板猫のひとこと（空なら吹き出しなし）
    @Published var catLine: String = ""

    var interval: Double = 1.0
    var intensity: Float = 1.0
    var maxPulses: Int = 0
    var lockSound: Int = 4095
    // 0より大きいと、震え終わったらこの秒数後にまた震える（くり返しモード）
    var repeatEvery: Int = 0
    // タイマーの予告振動（残り秒数）
    var warnAt: [Int] = []

    private var audioEngine: AVAudioEngine?
    private var holds: Set<String> = []
    private var countdown: DispatchSourceTimer?
    private var pulser: DispatchSourceTimer?
    private var endDate = Date()
    private var haptics: CHHapticEngine?
    private var pulsesLeft = 0
    private var currentInterval: Double = 1.0
    private var cycles = 0
    private var fireStart = Date()
    private var warned: Set<Int> = []
    private var seq: [DispatchWorkItem] = []
    private var catReset: DispatchWorkItem?
    private var autoStopItem: DispatchWorkItem?
    private var activity: Activity<TimerAttributes>?

    private static let fmt: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    init() {
        prepareHaptics()
        // v0.7：基本の振動を大きく。ロック中とくり返しの強さを一度だけ「最強」に切り替える
        let d = UserDefaults.standard
        if !d.bool(forKey: "v07strong") {
            d.set(9999, forKey: "lockSound")
            d.set(9999, forKey: "repeatLevel")
            d.set(true, forKey: "v07strong")
        }
        let saved = d.integer(forKey: "lockSound")
        if saved != 0 {
            lockSound = saved
        }
        // ロック画面・ダイナミックアイランドの「止める」
        NotificationCenter.default.addObserver(forName: Notification.Name("shizukaStop"), object: nil, queue: .main) { [weak self] _ in
            self?.stop()
            self?.alertTitle = nil
        }
    }

    func addLog(_ s: String) {
        let line = "\(VibeEngine.fmt.string(from: Date())) \(s)"
        DispatchQueue.main.async {
            self.log.insert(line, at: 0)
            if self.log.count > 100 {
                self.log.removeLast()
            }
        }
    }

    // 画面表示中の振動（強さを変えられる）
    private func prepareHaptics() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else {
            addLog("この端末は強さ調整の振動に非対応")
            return
        }
        do {
            let e = try CHHapticEngine()
            e.resetHandler = { [weak self] in
                try? self?.haptics?.start()
            }
            try e.start()
            haptics = e
        } catch {
            addLog("触覚エンジン失敗: \(error.localizedDescription)")
        }
    }

    func playStrength(duration: Double = 1.0) {
        guard let e = haptics else {
            systemPulse()
            return
        }
        do {
            try e.start()
            let ev = CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.3)
                ],
                relativeTime: 0,
                duration: duration)
            let pattern = try CHHapticPattern(events: [ev], parameters: [])
            let player = try e.makePlayer(with: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            addLog("触覚再生失敗: \(error.localizedDescription)")
            systemPulse()
        }
    }

    // ロック中でも使えるシステム振動（4095=通常、1521/1520/1519=弱め）
    func systemPulse() {
        playSystem(lockSound)
    }

    // システム振動を鳴らす。9999（最強）は「強」を2回つなげる
    func playSystem(_ level: Int) {
        if level == 9999 {
            AudioServicesPlaySystemSound(SystemSoundID(4095))
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.42) {
                AudioServicesPlaySystemSound(SystemSoundID(4095))
            }
        } else {
            AudioServicesPlaySystemSound(SystemSoundID(level))
        }
    }

    // 知らせ方：0=振動だけ、1=振動＋光、2=光だけ（設定画面と共有）
    var notifyMode: Int {
        UserDefaults.standard.integer(forKey: "notifyMode")
    }

    // ライトの明るさ（0.1〜1.0）
    var lightLevel: Float {
        let v = UserDefaults.standard.double(forKey: "lightLevel")
        return Float(v > 0 ? min(v, 1.0) : 0.5)
    }

    private var torchOff: DispatchWorkItem?

    // 夜（22時〜翌7時）は光らせない設定
    private var nightQuiet: Bool {
        guard UserDefaults.standard.bool(forKey: "lightNightOff") else { return false }
        let h = Calendar.current.component(.hour, from: Date())
        return h >= 22 || h < 7
    }

    // ライトを少しの間だけ点ける
    func flash(_ seconds: Double = 0.4) {
        if nightQuiet {
            return
        }
        guard let d = AVCaptureDevice.default(for: .video), d.hasTorch else {
            addLog("この端末はライトを使えません")
            return
        }
        do {
            try d.lockForConfiguration()
            try d.setTorchModeOn(level: lightLevel)
            d.unlockForConfiguration()
        } catch {
            addLog("ライトを点けられませんでした（\(UIApplication.shared.applicationState == .active ? "画面表示中" : "ロック中")）")
            return
        }
        torchOff?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.lightOff()
        }
        torchOff = item
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: item)
    }

    func lightOff() {
        guard let d = AVCaptureDevice.default(for: .video), d.hasTorch, d.torchMode != .off else { return }
        if (try? d.lockForConfiguration()) != nil {
            d.torchMode = .off
            d.unlockForConfiguration()
        }
    }

    // 強さを指定して1回知らせる（設定に応じて振動・光）
    func pulseLevel(_ level: Int) {
        if notifyMode != 0 {
            flash(0.35)
        }
        if notifyMode == 2 {
            return
        }
        if UIApplication.shared.applicationState == .active && haptics != nil {
            let keep = intensity
            intensity = Theme.intensity(level)
            playStrength(duration: level == 9999 ? 0.8 : 0.35)
            intensity = keep
        } else {
            playSystem(level)
        }
    }

    // （強さ, 次までの秒）の並びを順に鳴らす
    func play(_ steps: [(Int, Double)]) {
        cancelSequence()
        var t: Double = 0
        for step in steps {
            let level = step.0
            let item = DispatchWorkItem { [weak self] in
                self?.pulseLevel(level)
            }
            seq.append(item)
            DispatchQueue.main.asyncAfter(deadline: .now() + t, execute: item)
            t += step.1
        }
    }

    func buzz(pulses: Int, level: Int, gap: Double = 0.7) {
        play(Array(repeating: (level, gap), count: max(1, pulses)))
    }

    func cancelSequence() {
        for item in seq {
            item.cancel()
        }
        seq.removeAll()
        lightOff()
    }

    // 知らせのテスト：指定秒数後に、今の設定で3回知らせる（ロック中の確認用）
    func test(after seconds: Double = 10) {
        hold("test", true)
        addLog("\(Int(seconds))秒後にテストします。画面をロックしてください")
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
            guard let self = self else { return }
            let active = UIApplication.shared.applicationState == .active
            self.addLog("テスト（\(active ? "画面表示中" : "ロック中")）")
            self.buzz(pulses: 3, level: self.lockSound, gap: 1.0)
            DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
                self.hold("test", false)
            }
                                                                  }
    }

    // 自分で作ったリズム（タップの間隔、秒）
    var rhythm: [Double] {
        (UserDefaults.standard.array(forKey: "rhythm") as? [Double]) ?? []
    }

    var useRhythm: Bool {
        UserDefaults.standard.bool(forKey: "useRhythm") && !rhythm.isEmpty
    }

    private func rhythmSteps() -> [(Int, Double)] {
        let gaps = rhythm
        var steps: [(Int, Double)] = []
        for i in 0...gaps.count {
            steps.append((lockSound, i < gaps.count ? gaps[i] : 0))
        }
        return steps
    }

    func playRhythm() {
        guard !rhythm.isEmpty else { return }
        play(rhythmSteps())
    }

    // ロック画面・ダイナミックアイランドに残り時間を出す
    func updateActivity(firing: Bool = false) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let state = TimerAttributes.ContentState(endDate: endDate, paused: phase == .paused, remaining: remaining, firing: firing)
        let content = ActivityContent(state: state, staleDate: nil)
        if let a = activity {
            Task {
                await a.update(content)
            }
        } else {
            do {
                activity = try Activity.request(attributes: TimerAttributes(title: repeatEvery > 0 ? "くり返し" : "タイマー"), content: content, pushType: nil)
            } catch {
                addLog("ロック画面に表示できませんでした")
            }
        }
    }

    func endActivity() {
        guard let a = activity else { return }
        activity = nil
        Task {
            await a.end(nil, dismissalPolicy: .immediate)
        }
    }

    // 一時停止・再開・延長
    func pause() {
        guard phase == .waiting else { return }
        countdown?.cancel()
        countdown = nil
        remaining = max(1, Int(ceil(endDate.timeIntervalSinceNow)))
        phase = .paused
        updateActivity()
        addLog("一時停止（残り\(remaining)秒）")
    }

    func resume() {
        guard phase == .paused else { return }
        phase = .waiting
        startCountdown(remaining)
        updateActivity()
        addLog("再開")
    }

    func extend(_ seconds: Int) {
        switch phase {
        case .waiting:
            countdown?.cancel()
            countdown = nil
            warned = warned.filter { $0 > remaining + seconds }
            startCountdown(until: endDate.addingTimeInterval(Double(seconds)))
        case .paused:
            remaining += seconds
        case .firing:
            // 鳴っている時の「+1分」は、もう少しだけ寝かせる
            pulser?.cancel()
            pulser = nil
            autoStopItem?.cancel()
            cancelSequence()
            alertTitle = nil
            phase = .waiting
            startCountdown(seconds)
            catSay("……\(seconds / 60)分だけだぞ", for: 4)
        case .idle:
            return
        }
        updateActivity()
        addLog("\(seconds / 60)分延長")
    }

    // 振動で時刻を伝える：長い振動＝時（12時間）、短い振動＝15分単位
    func tellTime() {
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
        var h = (c.hour ?? 0) % 12
        if h == 0 {
            h = 12
        }
        let q = (c.minute ?? 0) / 15
        var steps: [(Int, Double)] = Array(repeating: (4095, 0.8), count: h)
        if q > 0 {
            steps[steps.count - 1].1 = 1.6
            steps += Array(repeating: (1520, 0.5), count: q)
        }
        play(steps)
        addLog("時刻を振動で（\(h)時・\(q * 15)分台）")
    }

    func showAlert(_ title: String, _ memo: String) {
        alertTitle = title
        alertMemo = memo
    }

    func dismissAlert() {
        cancelSequence()
        if phase == .firing && repeatEvery == 0 {
            stop()
        }
        alertTitle = nil
        catSay("……起きたよ。仕方ない", for: 3)
    }

    // 看板猫：何か待っている間は寝ている
    var catIdle: String {
        holds.contains("timer") || holds.contains("schedule") ? "Zzz…" : ""
    }

    func catSay(_ text: String, for seconds: Double = 4) {
        catReset?.cancel()
        catLine = text
        let item = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            self.catLine = self.catIdle
        }
        catReset = item
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: item)
    }

    // 無音を流し続けて、ロック中もアプリを止めないようにする（使う機能ごとに予約）
    func hold(_ key: String, _ on: Bool) {
        let isNew = on && !holds.contains(key)
        if on {
            holds.insert(key)
        } else {
            holds.remove(key)
        }
        if isNew && (key == "timer" || key == "schedule") {
            DispatchQueue.main.async {
                self.catSay("後で起こしてくれ")
            }
        } else if !on {
            DispatchQueue.main.async {
                if self.catLine == "Zzz…" {
                    self.catLine = self.catIdle
                }
            }
        }
        if holds.isEmpty {
            stopKeepAlive()
        } else if audioEngine == nil {
            startKeepAlive()
        }
    }

    private func startKeepAlive() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, options: [.mixWithOthers])
            try session.setActive(true)
            let engine = AVAudioEngine()
            let node = AVAudioPlayerNode()
            engine.attach(node)
            let format = engine.mainMixerNode.outputFormat(forBus: 0)
            engine.connect(node, to: engine.mainMixerNode, format: format)
            let frames = AVAudioFrameCount(max(format.sampleRate, 8000))
            guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else {
                addLog("無音データを作れませんでした")
                return
            }
            buf.frameLength = frames
            if let data = buf.floatChannelData {
                for ch in 0..<Int(format.channelCount) {
                    memset(data[ch], 0, Int(frames) * MemoryLayout<Float>.size)
                }
            }
            try engine.start()
            node.scheduleBuffer(buf, at: nil, options: .loops, completionHandler: nil)
            node.play()
            audioEngine = engine
            addLog("無音再生で待機開始")
        } catch {
            addLog("音声の準備に失敗: \(error.localizedDescription)")
        }
    }

    private func stopKeepAlive() {
        if let e = audioEngine {
            e.stop()
            audioEngine = nil
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    // ここからタイマー
    func start(seconds: Int) {
        stop(writeLog: false)
        hold("timer", true)
        phase = .waiting
        cycles = 0
        warned = Set(warnAt.filter { $0 >= seconds })
        startCountdown(seconds)
        updateActivity()
        if repeatEvery > 0 {
            addLog("\(seconds)秒ごとのくり返し開始")
        } else {
            addLog("\(seconds)秒タイマー開始")
        }
    }

    private func startCountdown(_ seconds: Int) {
        startCountdown(until: Date().addingTimeInterval(Double(seconds)))
    }

    private func startCountdown(until date: Date) {
        endDate = date
        remaining = max(0, Int(ceil(date.timeIntervalSinceNow)))
        let t = DispatchSource.makeTimerSource(queue: .main)
        t.schedule(deadline: .now(), repeating: 0.1)
        t.setEventHandler { [weak self] in
            guard let self = self else { return }
            let r = Int(ceil(self.endDate.timeIntervalSinceNow))
            self.remaining = max(0, r)
            if self.repeatEvery == 0 {
                for w in self.warnAt where r <= w && r > 0 && !self.warned.contains(w) {
                    self.warned.insert(w)
                    self.buzz(pulses: w >= 300 ? 1 : 2, level: 1520)
                    self.addLog("残り\(w / 60)分の予告")
                }
            }
            if r <= 0 {
                self.countdown?.cancel()
                self.countdown = nil
                self.fire()
            }
        }
        t.resume()
        countdown = t
    }

    // 位置情報などで、時間より前に知らせたいとき
    func fireNow(reason: String) {
        guard phase == .waiting else { return }
        countdown?.cancel()
        countdown = nil
        addLog(reason)
        fire()
    }

    private func fire() {
        phase = .firing
        fireStart = Date()
        let active = UIApplication.shared.applicationState == .active
        if repeatEvery == 0 || cycles == 0 {
            addLog("時間です（\(active ? "画面表示中" : "裏・ロック中")）")
        }
        if repeatEvery == 0 {
            showAlert("時間です", "")
            updateActivity(firing: true)
        }
        pulsesLeft = maxPulses
        currentInterval = interval
        // 止め忘れ防止：止めるまで続く設定のとき、決めた時間で自動的に止める
        let limit = UserDefaults.standard.integer(forKey: "autoStop")
        autoStopItem?.cancel()
        if maxPulses == 0 && repeatEvery == 0 && limit > 0 {
            let item = DispatchWorkItem { [weak self] in
                guard let self = self, self.phase == .firing else { return }
                self.stop(writeLog: false)
                self.addLog("\(limit / 60)分たったので自動で止めました")
                self.alertTitle = nil
                self.catSay("……勝手に止めといた", for: 6)
            }
            autoStopItem = item
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(limit), execute: item)
        }
        let p = DispatchSource.makeTimerSource(queue: .main)
        p.setEventHandler { [weak self] in
            self?.step()
        }
        p.schedule(deadline: .now())
        p.resume()
        pulser = p
    }

    // 1回震えて、次の振動を予約する
    private func step() {
        pulse()
        guard phase == .firing, let p = pulser else { return }
        p.schedule(deadline: .now() + currentInterval)
    }

    private func pulse() {
        if useRhythm && notifyMode != 2 {
            // 自分で作ったリズムで1セット鳴らし、終わってから次のセット
            playRhythm()
            currentInterval = max(interval, rhythm.reduce(0, +) + 1.0)
        } else if notifyMode != 0 {
            flash(min(currentInterval * 0.6, 1.0))
        }
        if useRhythm && notifyMode != 2 {
            // リズムで鳴らし済み
        } else if notifyMode == 2 {
            // 光だけ
        } else if UIApplication.shared.applicationState == .active && haptics != nil {
            playStrength(duration: min(currentInterval * 0.8, 2.0))
        } else {
            systemPulse()
        }
        if maxPulses > 0 {
            pulsesLeft -= 1
            if pulsesLeft <= 0 {
                if repeatEvery > 0 {
                    // くり返しモード：静かに待って、また震える
                    pulser?.cancel()
                    pulser = nil
                    cycles += 1
                    phase = .waiting
                    // 震え始めから数えて、次の間隔で震える
                    startCountdown(until: fireStart.addingTimeInterval(Double(repeatEvery)))
                    updateActivity()
                } else {
                    stop(writeLog: true)
                }
            }
        }
    }

    func stop(writeLog: Bool = true) {
        countdown?.cancel()
        countdown = nil
        pulser?.cancel()
        pulser = nil
        autoStopItem?.cancel()
        autoStopItem = nil
        lightOff()
        endActivity()
        hold("timer", false)
        if phase != .idle && writeLog {
            addLog("停止")
        }
        phase = .idle
        remaining = 0
    }
}
