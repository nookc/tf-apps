import SwiftUI

struct SavedView: View {
    @EnvironmentObject private var store: Store

    var body: some View {
        NavigationStack {
            Group {
                if store.savedTips.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "bookmark")
                            .font(.system(size: 44))
                            .foregroundStyle(.secondary)
                        Text("Chưa lưu mẹo nào")
                            .font(.headline)
                        Text("Mở một mẹo và chạm biểu tượng dấu trang để lưu lại xem sau.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(32)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(store.savedTips) { t in
                            NavigationLink(value: t) { TipRow(tip: t, showCategory: true) }
                        }
                        .onDelete { store.remove(at: $0) }
                    }
                }
            }
            .navigationTitle("Đã lưu")
            .navigationDestination(for: Tip.self) { TipDetailView(tip: $0) }
            .toolbar { if !store.savedTips.isEmpty { EditButton() } }
        }
    }
}
