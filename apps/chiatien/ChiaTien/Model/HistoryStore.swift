import Foundation

struct SplitRecord: Codable, Identifiable, Equatable {
    var id = UUID()
    var date = Date()
    var title: String
    var total: Double
    /// tên người -> số tiền phải trả
    var shares: [Share]

    struct Share: Codable, Equatable, Hashable {
        var name: String
        var amount: Double
    }
}

/// Lịch sử các lần chia, chỉ lưu trên máy (UserDefaults), không gửi đi đâu.
final class HistoryStore: ObservableObject {
    @Published private(set) var records: [SplitRecord] = []
    private let key = "history.v1"

    init() {
        if Launch.shot != nil {
            records = HistoryStore.demo
            return
        }
        if let data = UserDefaults.standard.data(forKey: key),
           let list = try? JSONDecoder().decode([SplitRecord].self, from: data) {
            records = list
        }
    }

    func add(_ r: SplitRecord) {
        records.insert(r, at: 0)
        save()
    }

    func delete(at offsets: IndexSet) {
        records.remove(atOffsets: offsets)
        save()
    }

    func clear() {
        records.removeAll()
        save()
    }

    private func save() {
        guard Launch.shot == nil else { return }
        if let data = try? JSONEncoder().encode(records) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    static let demo: [SplitRecord] = [
        SplitRecord(date: Date().addingTimeInterval(-3600 * 3), title: "Lẩu tối thứ Sáu", total: 1_240_000,
                    shares: ["An", "Bình", "Chi", "Dũng"].map { .init(name: $0, amount: 310_000) }),
        SplitRecord(date: Date().addingTimeInterval(-86400 * 2), title: "Cà phê sáng", total: 185_000,
                    shares: [.init(name: "Lan", amount: 75_000), .init(name: "Minh", amount: 55_000), .init(name: "Hà", amount: 55_000)]),
        SplitRecord(date: Date().addingTimeInterval(-86400 * 6), title: "Tiền điện tháng 11", total: 960_000,
                    shares: ["Phòng 1", "Phòng 2", "Phòng 3"].map { .init(name: $0, amount: 320_000) }),
    ]
}
