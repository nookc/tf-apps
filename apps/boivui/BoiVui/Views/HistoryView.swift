import SwiftUI

struct HistoryView: View {
    @EnvironmentObject private var store: FortuneStore
    @State private var selected: Fortune? = nil
    @State private var confirmClear = false

    var body: some View {
        NavigationStack {
            Group {
                if store.history.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 42)).foregroundStyle(.tertiary)
                        Text("Chưa bốc thẻ nào").font(.headline)
                        Text("Qua tab Bốc quẻ, chạm vào ống thẻ để rút lần đầu.")
                            .font(.subheadline).foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(32)
                } else {
                    List {
                        ForEach(store.history) { entry in
                            if let f = FortuneStore.get(entry.fortuneId) {
                                Button { selected = f } label: {
                                    HistoryRow(entry: entry, fortune: f)
                                }
                                .tint(.primary)
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) { store.delete(entry) } label: {
                                        Label("Xoá", systemImage: "trash")
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Lịch sử")
            .toolbar {
                if !store.history.isEmpty {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button(role: .destructive) { confirmClear = true } label: {
                            Image(systemName: "trash")
                        }
                    }
                }
            }
            .confirmationDialog("Xoá toàn bộ lịch sử?",
                                isPresented: $confirmClear, titleVisibility: .visible) {
                Button("Xoá hết", role: .destructive) { store.clear() }
                Button("Huỷ", role: .cancel) {}
            }
            .sheet(item: $selected) { f in
                NavigationStack {
                    ScrollView {
                        FortuneCard(fortune: f, tag: "Thẻ đã rút", tagColor: .purple)
                            .padding(20)
                    }
                    .navigationTitle("Thẻ #\(f.id + 1)")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Đóng") { selected = nil }
                        }
                    }
                }
            }
        }
    }
}

private struct HistoryRow: View {
    let entry: DrawEntry
    let fortune: Fortune

    var body: some View {
        HStack(spacing: 14) {
            Text(fortune.emoji).font(.system(size: 30))
                .frame(width: 44, height: 44)
                .background(Color.accentColor.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 2) {
                Text(fortune.title).font(.headline)
                Text(fortune.body).font(.caption).foregroundStyle(.secondary)
                    .lineLimit(2)
                Text(entry.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption2).foregroundStyle(.tertiary)
            }
            Spacer()
        }
        .padding(.vertical, 2)
    }
}
