import SwiftUI

struct EventListView: View {
    @EnvironmentObject private var store: EventStore
    @State private var editing: DayEvent?
    @State private var adding = false

    var body: some View {
        NavigationStack {
            Group {
                if store.events.isEmpty {
                    VStack(spacing: 12) {
                        Text("🗓️").font(.system(size: 56))
                        Text("Chưa có sự kiện nào").font(.headline)
                        Text("Bấm + để thêm sinh nhật, kỳ thi, chuyến đi… và xem còn bao nhiêu ngày.")
                            .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }
                    .padding(32)
                } else {
                    List {
                        ForEach(store.sorted) { e in
                            Button { editing = e } label: { EventRow(event: e) }
                                .tint(.primary)
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) { store.delete(e) } label: { Label("Xoá", systemImage: "trash") }
                                }
                                .swipeActions(edge: .leading) {
                                    Button { store.togglePin(e) } label: {
                                        Label(e.pinned ? "Bỏ ghim" : "Ghim", systemImage: e.pinned ? "pin.slash" : "pin")
                                    }
                                    .tint(.orange)
                                }
                                .contextMenu {
                                    Button { store.togglePin(e) } label: { Label(e.pinned ? "Bỏ ghim" : "Ghim lên đầu", systemImage: "pin") }
                                    Button(role: .destructive) { store.delete(e) } label: { Label("Xoá", systemImage: "trash") }
                                }
                        }
                    }
                }
            }
            .navigationTitle("Đếm Ngày")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Menu {
                        Picker("Sắp xếp", selection: $store.sort) {
                            ForEach(SortMode.allCases) { Text($0.rawValue).tag($0) }
                        }
                    } label: { Image(systemName: "arrow.up.arrow.down.circle") }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { adding = true } label: { Image(systemName: "plus.circle.fill").font(.title3) }
                }
            }
            .sheet(isPresented: $adding) {
                EventEditor(event: DayEvent(title: "", date: Date().addingTimeInterval(86400 * 7), emoji: "🎉"), isNew: true)
            }
            .sheet(item: $editing) { e in EventEditor(event: e, isNew: false) }
        }
    }
}

struct EventRow: View {
    let event: DayEvent

    var body: some View {
        HStack(spacing: 14) {
            Text(event.emoji).font(.system(size: 34))
                .frame(width: 52, height: 52)
                .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    if event.pinned { Image(systemName: "pin.fill").font(.caption).foregroundStyle(.orange) }
                    Text(event.title).font(.headline)
                }
                Text(event.date.formatted(date: .long, time: .omitted)).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 0) {
                Text(verbatim: String(abs(event.daysLeft)))
                    .font(.system(size: 28, weight: .bold, design: .rounded)).monospacedDigit()
                    .foregroundStyle(event.daysLeft >= 0 ? Color.accentColor : .secondary)
                Text(label).font(.caption2).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private var label: String {
        switch event.daysLeft {
        case 0: return "hôm nay"
        case 1...: return "ngày nữa"
        default: return "ngày trước"
        }
    }
}
