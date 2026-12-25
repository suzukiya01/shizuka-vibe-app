import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct ShizukaWidgetBundle: WidgetBundle {
    var body: some Widget {
        TimerLiveActivity()
    }
}

private let accent = Color(red: 1.0, green: 0.435, blue: 0.31)

// ロック画面とダイナミックアイランドの残り時間
struct TimerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TimerAttributes.self) { context in
            LockView(title: context.attributes.title, state: context.state)
                .activityBackgroundTint(Color.black.opacity(0.8))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "timer")
                        .foregroundStyle(accent)
                        .font(.title2)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Button(intent: StopTimerIntent()) {
                        Text("止める").bold()
                    }
                    .tint(accent)
                }
                DynamicIslandExpandedRegion(.center) {
                    TimeLabel(state: context.state)
                        .font(.system(size: 34, weight: .medium, design: .rounded))
                        .monospacedDigit()
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.attributes.title)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } compactLeading: {
                Image(systemName: "timer")
                    .foregroundStyle(accent)
            } compactTrailing: {
                TimeLabel(state: context.state)
                    .monospacedDigit()
                    .frame(maxWidth: 56)
            } minimal: {
                Image(systemName: "timer")
                    .foregroundStyle(accent)
            }
        }
    }
}

struct LockView: View {
    let title: String
    let state: TimerAttributes.ContentState

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("しずか時計・\(title)")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.7))
                TimeLabel(state: state)
                    .font(.system(size: 40, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
            }
            Spacer()
            Button(intent: StopTimerIntent()) {
                Text("止める").bold()
            }
            .buttonStyle(.borderedProminent)
            .tint(accent)
        }
        .padding(16)
    }
}

struct TimeLabel: View {
    let state: TimerAttributes.ContentState

    var body: some View {
        if state.firing {
            Text("時間です")
        } else if state.paused {
            Text(mmss(state.remaining))
        } else {
            Text(timerInterval: Date()...max(Date(), state.endDate), countsDown: true)
        }
    }

    private func mmss(_ s: Int) -> String {
        if s >= 3600 {
            return String(format: "%d:%02d:%02d", s / 3600, s % 3600 / 60, s % 60)
        }
        return String(format: "%02d:%02d", s / 60, s % 60)
    }
}
