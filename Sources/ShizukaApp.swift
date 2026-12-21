import SwiftUI

@main
struct ShizukaApp: App {
    @StateObject private var vibe = VibeEngine()
    @StateObject private var store = ScheduleStore()

    var body: some Scene {
        WindowGroup {
            TabView {
                ClockView()
                    .tabItem { Label("時計", systemImage: "clock") }
                ContentView()
                    .tabItem { Label("タイマー", systemImage: "timer") }
                ScheduleView()
                    .tabItem { Label("スケジュール", systemImage: "calendar") }
                StationView()
                    .tabItem { Label("降りる駅", systemImage: "tram") }
                ModesView()
                    .tabItem { Label("モード", systemImage: "waveform.path") }
            }
            .tint(Theme.accent)
            .environmentObject(vibe)
            .environmentObject(store)
            .overlay {
                if let t = vibe.alertTitle {
                    AlertOverlay(title: t, memo: vibe.alertMemo) {
                        vibe.dismissAlert()
                    }
                    .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.3), value: vibe.alertTitle)
            .onAppear {
                store.attach(vibe)
            }
        }
    }
}
