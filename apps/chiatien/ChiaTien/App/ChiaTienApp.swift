import SwiftUI

@main
struct ChiaTienApp: App {
    @StateObject private var store = HistoryStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
        }
    }
}

/// Tham số khởi chạy dùng để chụp ảnh màn hình tự động: -shot even|items|history
enum Launch {
    static var shot: String? {
        let a = ProcessInfo.processInfo.arguments
        if let i = a.firstIndex(of: "-shot"), i + 1 < a.count { return a[i + 1] }
        return nil
    }
}

struct RootView: View {
    @State private var tab: Int = {
        switch Launch.shot {
        case "items": return 1
        case "history": return 2
        default: return 0
        }
    }()

    var body: some View {
        TabView(selection: $tab) {
            EvenSplitView()
                .tabItem { Label("Chia đều", systemImage: "equal.circle") }
                .tag(0)
            ItemSplitView()
                .tabItem { Label("Theo món", systemImage: "list.bullet.rectangle") }
                .tag(1)
            HistoryView()
                .tabItem { Label("Lịch sử", systemImage: "clock.arrow.circlepath") }
                .tag(2)
        }
    }
}
