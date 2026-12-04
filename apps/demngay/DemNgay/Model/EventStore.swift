import Foundation

struct DayEvent: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var date: Date
    var emoji: String
    var pinned = false

    /// Số ngày tới sự kiện (âm = đã qua), tính theo ngày lịch
    var daysLeft: Int {
        let cal = Calendar.current
        return cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: date)).day ?? 0
    }
}

enum SortMode: String, CaseIterable, Identifiable {
    case soonest = "Gần nhất trước"
    case latest = "Xa nhất trước"
    case name = "Theo tên"
    var id: String { rawValue }
}

/// Danh sách sự kiện, chỉ lưu trên máy (UserDefaults).
final class EventStore: ObservableObject {
    @Published var events: [DayEvent] = [] { didSet { save() } }
    @Published var sort: SortMode = .soonest

    private let key = "events.v1"

    init() {
        if let d = UserDefaults.standard.data(forKey: key), let list = try? JSONDecoder().decode([DayEvent].self, from: d) {
            events = list
        } else {
            events = EventStore.samples
        }
    }

    var sorted: [DayEvent] {
        let base: [DayEvent]
        switch sort {
        case .soonest: base = events.sorted { abs($0.daysLeft) < abs($1.daysLeft) }
        case .latest: base = events.sorted { abs($0.daysLeft) > abs($1.daysLeft) }
        case .name: base = events.sorted { $0.title.localizedCompare($1.title) == .orderedAscending }
        }
        return base.filter { $0.pinned } + base.filter { !$0.pinned }
    }

    func upsert(_ e: DayEvent) {
        if let i = events.firstIndex(where: { $0.id == e.id }) { events[i] = e } else { events.append(e) }
    }

    func delete(_ e: DayEvent) { events.removeAll { $0.id == e.id } }

    func togglePin(_ e: DayEvent) {
        if let i = events.firstIndex(where: { $0.id == e.id }) { events[i].pinned.toggle() }
    }

    private func save() {
        if let d = try? JSONEncoder().encode(events) { UserDefaults.standard.set(d, forKey: key) }
    }

    static var samples: [DayEvent] {
        let cal = Calendar.current
        func inDays(_ n: Int) -> Date { cal.date(byAdding: .day, value: n, to: Date()) ?? Date() }
        return [
            DayEvent(title: "Tết Nguyên Đán", date: inDays(60), emoji: "🧧"),
            DayEvent(title: "Sinh nhật mẹ", date: inDays(21), emoji: "🎂"),
            DayEvent(title: "Bắt đầu tập chạy", date: inDays(-45), emoji: "🏃"),
        ]
    }
}
