import SwiftUI

@main
struct BoiVuiApp: App {
    @StateObject private var store = FortuneStore()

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
            TodayView()
                .tabItem { Label("Hôm nay", systemImage: "sun.max") }
            DrawView()
                .tabItem { Label("Bốc quẻ", systemImage: "hand.tap") }
            HistoryView()
                .tabItem { Label("Lịch sử", systemImage: "clock.arrow.circlepath") }
        }
    }
}
