import Foundation

/// Mẹo đã lưu + hệ điều hành chọn cho bảng phím tắt. Chỉ lưu trên máy (UserDefaults).
final class Store: ObservableObject {
    @Published private(set) var saved: [String] {
        didSet { UserDefaults.standard.set(saved, forKey: "saved") }
    }
    @Published var platform: Platform {
        didSet { UserDefaults.standard.set(platform.rawValue, forKey: "platform") }
    }

    init() {
        saved = UserDefaults.standard.stringArray(forKey: "saved") ?? []
        platform = Platform(rawValue: UserDefaults.standard.string(forKey: "platform") ?? "") ?? .windows
    }

    func isSaved(_ tip: Tip) -> Bool { saved.contains(tip.id) }

    func toggle(_ tip: Tip) {
        if let i = saved.firstIndex(of: tip.id) { saved.remove(at: i) } else { saved.insert(tip.id, at: 0) }
    }

    func remove(at offsets: IndexSet) { saved.remove(atOffsets: offsets) }

    func clearSaved() { saved = [] }

    var savedTips: [Tip] { saved.compactMap { id in Content.tips.first { $0.id == id } } }

    /// Mẹo hôm nay: đổi mỗi ngày, cả ngày giữ nguyên.
    var tipOfTheDay: Tip {
        let day = Calendar.current.ordinality(of: .day, in: .era, for: Date()) ?? 0
        return Content.tips[day % Content.tips.count]
    }
}

enum Search {
    static func fold(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi"))
            .replacingOccurrences(of: "đ", with: "d")
    }

    static func tips(_ q: String) -> [Tip] {
        let k = fold(q.trimmingCharacters(in: .whitespaces))
        guard !k.isEmpty else { return [] }
        return Content.tips.filter { t in
            fold(t.title).contains(k) || fold(t.summary).contains(k) || t.steps.contains { fold($0).contains(k) }
        }
    }
}
