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
    @EnvironmentObject private var store: TimerStore
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            StopwatchView()
                .tabItem { Label("Bấm giờ", systemImage: "stopwatch") }
                .tag(0)
            CountdownView()
                .tabItem { Label("Hẹn giờ", systemImage: "timer") }
                .tag(1)
        }
        .task { await runDemo() }
    }

    /// Ảnh App Store / video giới thiệu (chỉ khi mở bằng -shot hoặc -demo).
    @MainActor private func runDemo() async {
        guard Demo.active else { return }
        store.swReset()
        store.cdSetTotal(300)
        if let s = Demo.shot {
            switch s {
            case "countdown":
                tab = 1
                store.cdSetTotal(1500)
                store.cdStartPause()
            case "picker":
                tab = 1
            default:
                tab = 0
                store.swStartPause()
                for d in [1.3, 1.1, 1.4, 1.2] { await Demo.wait(d); store.swLap() }
                await Demo.wait(0.6)
                store.swStartPause()
            }
            return
        }
        // Video: bấm giờ + 3 vòng → dừng → hẹn giờ 1 phút chạy → tạm dừng → đặt lại
        tab = 0
        await Demo.wait(2)
        store.swStartPause()
        for d in [2.2, 1.9, 2.4] { await Demo.wait(d); store.swLap() }
        await Demo.wait(1.5)
        store.swStartPause()
        await Demo.wait(2.5)
        tab = 1
        await Demo.wait(2)
        store.cdSetTotal(60)
        await Demo.wait(1)
        store.cdStartPause()
        await Demo.wait(5)
        store.cdStartPause()
        await Demo.wait(2)
        store.cdReset()
    }
}
