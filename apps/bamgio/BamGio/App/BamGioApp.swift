import SwiftUI

@main
struct BamGioApp: App {
    @StateObject private var store = TimerStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
        }
    }
}

struct RootView: View {
    var body: some View {
        TabView {
            StopwatchView()
                .tabItem { Label("Bấm giờ", systemImage: "stopwatch") }
            CountdownView()
                .tabItem { Label("Hẹn giờ", systemImage: "timer") }
        }
    }
}
