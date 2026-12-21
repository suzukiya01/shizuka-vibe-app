import SwiftUI

// スケジュールモード：5つのスロットに時刻・回数・強さ・メモを入れ、ONの間はその時刻に震える
struct ScheduleView: View {
    @EnvironmentObject var store: ScheduleStore
    @EnvironmentObject var vibe: VibeEngine

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("ONにしたスロットの時刻になると、無音で震えてメモを表示します。ONのスロットがある間は、ロック中も待機します。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                ForEach($store.slots) { $slot in
                    Section("スロット\(slot.id + 1)") {
                        Toggle(isOn: $slot.on) {
                            Text(String(format: "%02d:%02d", slot.hour, slot.minute))
                                .font(.title2.monospacedDigit())
                        }
                        DatePicker("時刻", selection: timeBinding($slot), displayedComponents: .hourAndMinute)
                        Stepper("回数 \(slot.pulses)回", value: $slot.pulses, in: 1...5)
                        Picker("強さ", selection: $slot.level) {
                            ForEach(Theme.levels, id: \.0) { l in
                                Text(l.1).tag(l.0)
                            }
                        }
                        .pickerStyle(.segmented)
                        TextField("メモ（鳴ったときに表示）", text: $slot.memo)
                        Button("この設定で試す") {
                            vibe.buzz(pulses: slot.pulses, level: slot.level)
                        }
                    }
                }
            }
            .navigationTitle("スケジュール")
        }
    }

    private func timeBinding(_ slot: Binding<Slot>) -> Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(bySettingHour: slot.wrappedValue.hour, minute: slot.wrappedValue.minute, second: 0, of: Date()) ?? Date()
            },
            set: { d in
                let c = Calendar.current.dateComponents([.hour, .minute], from: d)
                slot.wrappedValue.hour = c.hour ?? 0
                slot.wrappedValue.minute = c.minute ?? 0
                slot.wrappedValue.lastFired = ""
            }
        )
    }
}

// 鳴ったときに出る画面（メモを大きく表示）
struct AlertOverlay: View {
    let title: String
    let memo: String
    let onStop: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.88).ignoresSafeArea()
            VStack(spacing: 24) {
                Text(title)
                    .font(.system(size: 64, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                if !memo.isEmpty {
                    Text(memo)
                        .font(.title2.bold())
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }
                Button {
                    onStop()
                } label: {
                    Text("止める")
                        .font(.title3.bold())
                        .foregroundStyle(.black)
                        .frame(width: 220, height: 56)
                        .background(Theme.accent, in: Capsule())
                }
            }
        }
    }
}
