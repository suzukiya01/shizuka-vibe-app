import SwiftUI

@main
struct ShizukaApp: App {
    @StateObject private var vibe = VibeEngine()

    var body: some Scene {
        WindowGroup {
            TabView {
                ContentView()
                    .tabItem { Label("タイマー", systemImage: "timer") }
                StationView()
                    .tabItem { Label("降りる駅", systemImage: "tram") }
            }
            .environmentObject(vibe)
        }
    }
}
