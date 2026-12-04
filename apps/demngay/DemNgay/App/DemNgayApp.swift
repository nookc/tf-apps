import SwiftUI

@main
struct DemNgayApp: App {
    @StateObject private var store = EventStore()

    var body: some Scene {
        WindowGroup {
            EventListView()
                .environmentObject(store)
        }
    }
}
