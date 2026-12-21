import Foundation
import AVFoundation
import AudioToolbox
import CoreHaptics
import UIKit

enum Phase {
    case idle, waiting, firing
}

final class VibeEngine: ObservableObject {
    @Published var phase: Phase = .idle
    @Published var remaining: Int = 0
    @Published var log: [String] = []

    var interval: Double = 1.0
    var intensity: Float = 1.0
    var maxPulses: Int = 0
    var lockSound: Int = 4095
    // だんだん短くする（加速）設定
    var accel: Bool = UserDefaults.standard.bool(forKey: "accel")
    var accelStep: Double = UserDefaults.standard.object(forKey: "accelStep") as? Double ?? 0.5
    var minInterval: Double = UserDefaults.standard.object(forKey: "minInterval") as? Double ?? 0.5

    private var audioEngine: AVAudioEngine?
    private var countdown: DispatchSourceTimer?
    private var pulser: DispatchSourceTimer?
    private var endDate = Date()
    private var haptics: CHHapticEngine?
    private var pulsesLeft = 0
    private var currentInterval: Double = 1.0

    private static let fmt: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    init() {
        prepareHaptics()
    }

    func addLog(_ s: String) {
        let line = "\(VibeEngine.fmt.string(from: Date())) \(s)"
        DispatchQueue.main.async {
            self.log.insert(line, at: 0)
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
        AudioServicesPlaySystemSound(SystemSoundID(lockSound))
    }

    // 無音を流し続けて、ロック中もアプリを止めないようにする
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

    func start(seconds: Int) {
        stop(writeLog: false)
        startKeepAlive()
        endDate = Date().addingTimeInterval(Double(seconds))
        remaining = seconds
        phase = .waiting
        let t = DispatchSource.makeTimerSource(queue: .main)
        t.schedule(deadline: .now(), repeating: 0.25)
        t.setEventHandler { [weak self] in
            guard let self = self else { return }
            let r = Int(ceil(self.endDate.timeIntervalSinceNow))
            self.remaining = max(0, r)
            if r <= 0 {
                self.countdown?.cancel()
                self.countdown = nil
                self.fire()
            }
        }
        t.resume()
        countdown = t
        addLog("\(seconds)秒タイマー開始")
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
        let active = UIApplication.shared.applicationState == .active
        addLog("時間です（\(active ? "画面表示中" : "裏・ロック中")）")
        pulsesLeft = maxPulses
        currentInterval = interval
        let p = DispatchSource.makeTimerSource(queue: .main)
        p.setEventHandler { [weak self] in
            self?.step()
        }
        p.schedule(deadline: .now())
        p.resume()
        pulser = p
    }

    // 1回震えて、次の振動を予約する（加速ありなら間隔を縮める）
    private func step() {
        pulse()
        guard phase == .firing, let p = pulser else { return }
        if accel {
            currentInterval = max(minInterval, currentInterval - accelStep)
        }
        p.schedule(deadline: .now() + currentInterval)
    }

    private func pulse() {
        if UIApplication.shared.applicationState == .active && haptics != nil {
            playStrength(duration: min(currentInterval * 0.8, 2.0))
        } else {
            systemPulse()
        }
        if maxPulses > 0 {
            pulsesLeft -= 1
            if pulsesLeft <= 0 {
                stop(writeLog: true)
            }
        }
    }

    func stop(writeLog: Bool = true) {
        countdown?.cancel()
        countdown = nil
        pulser?.cancel()
        pulser = nil
        if let e = audioEngine {
            e.stop()
            audioEngine = nil
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
        if phase != .idle && writeLog {
            addLog("停止")
        }
        phase = .idle
        remaining = 0
    }
}
