import SwiftUI

@main
struct ShizukaApp: App {
    @StateObject private var vibe = VibeEngine()

    var body: some Scene {
        WindowGroup {
            ContentView().environmentObject(vibe)
        }
    }
}
