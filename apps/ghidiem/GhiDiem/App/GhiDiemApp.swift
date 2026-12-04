import SwiftUI

@main
struct GhiDiemApp: App {
    @StateObject private var store = GameStore()

    var body: some Scene {
        WindowGroup {
            RootView().environmentObject(store)
        }
    }
}

/// Tham số khởi chạy để chụp ảnh màn hình tự động: -shot board|setup|history
enum Launch {
    static var shot: String? {
        let a = ProcessInfo.processInfo.arguments
        if let i = a.firstIndex(of: "-shot"), i + 1 < a.count { return a[i + 1] }
        return nil
    }
}

struct RootView: View {
    @State private var tab: Int = Launch.shot == "history" ? 1 : 0

    var body: some View {
        TabView(selection: $tab) {
            CurrentGameView()
                .tabItem { Label("Ván hiện tại", systemImage: "list.number") }
                .tag(0)
            HistoryView()
                .tabItem { Label("Đã chơi", systemImage: "trophy") }
                .tag(1)
        }
    }
}
