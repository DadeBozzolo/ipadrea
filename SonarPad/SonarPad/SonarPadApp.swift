import SwiftUI

@main
struct SonarPadApp: App {
    @StateObject private var audioManager = AudioEngineManager()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(audioManager)
                .preferredColorScheme(.dark)
        }
    }
}
