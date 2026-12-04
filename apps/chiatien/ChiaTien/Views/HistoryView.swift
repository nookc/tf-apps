import SwiftUI

struct HistoryView: View {
    @EnvironmentObject private var store: HistoryStore
    @State private var confirmClear = false

    var body: some View {
        NavigationStack {
            Group {
                if store.records.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "clock.arrow.circlepath").font(.system(size: 44)).foregroundStyle(.secondary)
                        Text("Chưa có lần chia nào").font(.headline)
                        Text("Bấm \"Lưu vào lịch sử\" ở tab Chia đều hoặc Theo món để giữ lại kết quả.")
                            .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }
                    .padding(32)
                } else {
                    List {
                        ForEach(store.records) { r in
                            NavigationLink {
                                RecordDetail(record: r)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(r.title).font(.headline)
                                        Spacer()
                                        Text(Money.text(r.total)).monospacedDigit().font(.subheadline.weight(.semibold))
                                    }
                                    Text("\(r.shares.count) người · \(r.date.formatted(date: .abbreviated, time: .shortened))")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                .padding(.vertical, 2)
                            }
                        }
                        .onDelete(perform: store.delete)
                    }
                }
            }
            .navigationTitle("Lịch sử")
            .toolbar {
                if !store.records.isEmpty {
                    Button("Xoá hết", role: .destructive) { confirmClear = true }
                }
            }
            .confirmationDialog("Xoá toàn bộ lịch sử?", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("Xoá hết", role: .destructive) { store.clear() }
            }
        }
    }
}

struct RecordDetail: View {
    let record: SplitRecord

    var body: some View {
        List {
            Section {
                ResultRow(name: "Tổng", amount: record.total, highlight: true)
                Text(record.date.formatted(date: .complete, time: .shortened)).foregroundStyle(.secondary)
            }
            Section("Từng người") {
                ForEach(record.shares, id: \.self) { s in
                    ResultRow(name: s.name, amount: s.amount)
                }
            }
            Section {
                ShareLink(item: text) { Label("Gửi cho nhóm", systemImage: "square.and.arrow.up") }
            }
        }
        .navigationTitle(record.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var text: String {
        ([record.title + ": tổng " + Money.text(record.total)] + record.shares.map { "- \($0.name): \(Money.text($0.amount))" })
            .joined(separator: "\n")
    }
}
