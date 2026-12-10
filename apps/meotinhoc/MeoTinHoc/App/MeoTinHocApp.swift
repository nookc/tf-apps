import SwiftUI

@main
struct MeoTinHocApp: App {
    @StateObject private var store = Store()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var store: Store
    @State private var tab = 0
    @State private var demoPath = NavigationPath()

    var body: some View {
        TabView(selection: $tab) {
            TipsHomeView(path: $demoPath)
                .tabItem { Label("Mẹo", systemImage: "lightbulb") }
                .tag(0)
            ShortcutsView()
                .tabItem { Label("Phím tắt", systemImage: "keyboard") }
                .tag(1)
            SavedView()
                .tabItem { Label("Đã lưu", systemImage: "bookmark") }
                .tag(2)
        }
        .task { await runDemo() }
    }

    /// Ảnh App Store / video giới thiệu (chỉ khi mở bằng -shot hoặc -demo).
    @MainActor private func runDemo() async {
        guard Demo.active else { return }
        store.clearSaved()
        let w1 = Content.tips.first { $0.id == "w1" }!
        if let s = Demo.shot {
            switch s {
            case "detail":
                tab = 0
                await Demo.wait(0.5)
                demoPath.append(w1)
            case "shortcuts":
                store.platform = .windows
                tab = 1
            case "saved":
                for id in ["w1", "s2", "o3", "i1"] { if let t = Content.tips.first(where: { $0.id == id }) { store.toggle(t) } }
                tab = 2
            default:
                tab = 0
            }
            return
        }
        // Video: trang Mẹo → mở 1 mẹo → lưu → Phím tắt (Windows ↔ Mac) → Đã lưu
        tab = 0
        await Demo.wait(3)
        demoPath.append(w1)
        await Demo.wait(3.5)
        store.toggle(w1)
        await Demo.wait(2)
        demoPath = NavigationPath()
        await Demo.wait(1.5)
        tab = 1
        await Demo.wait(3)
        store.platform = .mac
        await Demo.wait(3)
        store.platform = .windows
        await Demo.wait(2)
        tab = 2
        await Demo.wait(3)
        tab = 0
    }
}
