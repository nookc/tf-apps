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
    @EnvironmentObject private var store: FortuneStore
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            TodayView()
                .tabItem { Label("Hôm nay", systemImage: "sun.max") }
                .tag(0)
            DrawView()
                .tabItem { Label("Bốc quẻ", systemImage: "hand.tap") }
                .tag(1)
            HistoryView()
                .tabItem { Label("Lịch sử", systemImage: "clock.arrow.circlepath") }
                .tag(2)
        }
        .task { await runDemo() }
    }

    /// Ảnh App Store / video giới thiệu (chỉ khi mở bằng -shot hoặc -demo).
    @MainActor private func runDemo() async {
        guard Demo.active else { return }
        store.clear()
        if let s = Demo.shot {
            switch s {
            case "draw":
                tab = 1
                await Demo.wait(0.8)
                NotificationCenter.default.post(name: Demo.draw, object: nil)
            case "history":
                for _ in 0..<6 { store.record(store.drawRandom()) }
                tab = 2
            default:
                tab = 0
                await Demo.wait(0.8)
                NotificationCenter.default.post(name: Demo.drawExtra, object: nil)
            }
            return
        }
        // Video: Hôm nay → rút thêm → Bốc quẻ (2 lần) → Lịch sử → Hôm nay
        tab = 0
        await Demo.wait(3)
        NotificationCenter.default.post(name: Demo.drawExtra, object: nil)
        await Demo.wait(3.5)
        tab = 1
        await Demo.wait(2)
        NotificationCenter.default.post(name: Demo.draw, object: nil)
        await Demo.wait(4)
        NotificationCenter.default.post(name: Demo.draw, object: nil)
        await Demo.wait(4)
        tab = 2
        await Demo.wait(4)
        tab = 0
    }
}
