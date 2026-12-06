import Foundation

struct Fortune: Identifiable, Codable, Equatable {
    var id: Int        // vị trí trong danh sách gốc
    var emoji: String
    var title: String
    var body: String
}

struct DrawEntry: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var fortuneId: Int
    var date: Date
}

/// Danh sách câu nói + lịch sử các lần bốc quẻ. Lưu lịch sử trên máy.
final class FortuneStore: ObservableObject {
    @Published private(set) var history: [DrawEntry] = []

    private let historyKey = "boivui.history.v1"

    init() { load() }

    // Danh sách cố định: 60 câu động viên / lời khuyên vui, không phải tiên tri.
    // Giữ nguyên thứ tự để id ổn định (lịch sử tham chiếu theo id).
    static let all: [Fortune] = [
        .init(id: 0,  emoji: "🌱", title: "Bắt đầu nhỏ",            body: "Một việc nhỏ hôm nay vẫn hơn một kế hoạch lớn để mai."),
        .init(id: 1,  emoji: "☀️", title: "Ngày sáng",              body: "Hôm nay hợp để mở cửa sổ, hít thở thật sâu và cười với chính mình."),
        .init(id: 2,  emoji: "☕️", title: "Nghỉ một chút",          body: "Pha một cốc nước hoặc cà phê, ngồi im 5 phút. Mọi thứ vẫn ở đó."),
        .init(id: 3,  emoji: "🧭", title: "Đi đúng hướng",          body: "Điều bạn đang cố không hề vô ích. Giữ hướng, chậm cũng được."),
        .init(id: 4,  emoji: "📞", title: "Một cuộc gọi",           body: "Có một người đang nghĩ tới bạn. Nhắn cho họ một câu hỏi thăm."),
        .init(id: 5,  emoji: "🎒", title: "Bỏ bớt",                 body: "Trong túi, trong máy, trong đầu — thứ nào không cần nữa thì bỏ đi."),
        .init(id: 6,  emoji: "🪴", title: "Chăm cái nhỏ",           body: "Một cái cây, một thói quen, một người thân — chăm đều là sẽ lớn."),
        .init(id: 7,  emoji: "🎯", title: "Đủ là đủ",               body: "Không phải việc nào cũng cần hoàn hảo. Xong việc đã là một điểm cộng."),
        .init(id: 8,  emoji: "🌧️", title: "Mưa rồi tạnh",           body: "Nếu hôm nay hơi nặng lòng, ngày mai thường nhẹ hơn một ít."),
        .init(id: 9,  emoji: "🧘", title: "Hít thở",                body: "Hít vào 4 nhịp, thở ra 6 nhịp. Làm vài lần trước khi quyết định."),
        .init(id: 10, emoji: "📚", title: "Học một chút",           body: "Học một thứ mới nhỏ xíu hôm nay cũng được tính."),
        .init(id: 11, emoji: "🧹", title: "Dọn một góc",            body: "Dọn một góc bàn, một ngăn kéo — đầu óc cũng gọn theo."),
        .init(id: 12, emoji: "🤝", title: "Xin giúp",               body: "Không ai đi một mình cả. Hỏi một người bạn tin được."),
        .init(id: 13, emoji: "🌙", title: "Ngủ sớm",                body: "Nếu được chọn giữa làm thêm việc và ngủ sớm, hôm nay chọn ngủ."),
        .init(id: 14, emoji: "🔔", title: "Tin nhỏ",                body: "Một tin vui nhỏ đang trên đường — có khi chỉ là tin nhắn trả lời."),
        .init(id: 15, emoji: "🧩", title: "Ghép từ từ",             body: "Mỗi mảnh ghép đặt đúng chỗ, bức tranh sẽ hiện ra."),
        .init(id: 16, emoji: "🪁", title: "Gió ngược",              body: "Diều bay lên được là nhờ gió ngược — khó khăn hôm nay có việc của nó."),
        .init(id: 17, emoji: "🧺", title: "Chọn lại",               body: "Hôm nay hợp để xem lại cái gì nên giữ, cái gì nên buông."),
        .init(id: 18, emoji: "🕯️", title: "Giữ ấm trong",            body: "Dù ngoài kia ồn thế nào, bên trong vẫn có một chỗ yên."),
        .init(id: 19, emoji: "🪞", title: "Soi gương",              body: "Nói với mình đúng câu bạn sẽ nói cho người bạn thân nhất."),
        .init(id: 20, emoji: "🎁", title: "Quà nhỏ",                body: "Mua / nấu / tặng mình một món nhỏ, không cần lý do."),
        .init(id: 21, emoji: "🧊", title: "Bình tĩnh",              body: "Nếu thấy nóng mặt, đợi 10 phút rồi trả lời."),
        .init(id: 22, emoji: "⛰️", title: "Nhìn xa",                body: "Việc hôm nay 1 tuần sau còn quan trọng không? Nếu không, hạ bớt lo."),
        .init(id: 23, emoji: "🧦", title: "Ấm chân",                body: "Chuyện lớn giải sau — giờ đi ấm chân, uống miếng nước đã."),
        .init(id: 24, emoji: "🪄", title: "Một thói quen",          body: "Một thói quen tốt nho nhỏ, lặp đủ lâu sẽ đổi được cả tháng."),
        .init(id: 25, emoji: "🧠", title: "Viết ra",                body: "Viết ra giấy 3 việc cần làm. Bạn sẽ thấy nó ít hơn tưởng tượng."),
        .init(id: 26, emoji: "🚶", title: "Đi bộ",                  body: "Đi 10 phút. Cơ thể cảm ơn bạn, đầu óc cũng cảm ơn bạn."),
        .init(id: 27, emoji: "💬", title: "Lắng nghe",              body: "Trước khi muốn ai hiểu mình, thử nghe họ nói hết một lượt."),
        .init(id: 28, emoji: "🎈", title: "Nhẹ",                    body: "Hôm nay cho phép mình làm việc nhẹ, nghĩ nhẹ, nói nhẹ."),
        .init(id: 29, emoji: "🧵", title: "Gỡ một nút",             body: "Vấn đề rối thì gỡ một sợi, đừng kéo cả mớ."),
        .init(id: 30, emoji: "🍀", title: "May mắn tới sau",        body: "Thường thì may mắn tới sau khi bạn làm xong việc, không phải trước."),
        .init(id: 31, emoji: "⏳", title: "Đợi một chút",            body: "Việc đang chờ phản hồi — cứ để yên một ngày nữa."),
        .init(id: 32, emoji: "🧳", title: "Đổi chỗ",                body: "Thấy bí thì đổi chỗ ngồi, đổi quán, đổi đường đi làm."),
        .init(id: 33, emoji: "🧁", title: "Món ngọt",               body: "Một món ngọt vừa phải hợp với buổi chiều hôm nay."),
        .init(id: 34, emoji: "📸", title: "Chụp lại",               body: "Thấy gì đẹp thì chụp, 1 năm sau xem lại thấy có lý do."),
        .init(id: 35, emoji: "🛠️", title: "Sửa nhỏ",                body: "Sửa một thứ nhỏ đang hỏng — bóng đèn, bản lề, dây sạc."),
        .init(id: 36, emoji: "📝", title: "Trả lời đã",             body: "Tin nhắn còn đọng — trả lời 2 cái ngắn nhất trước."),
        .init(id: 37, emoji: "🎶", title: "Nghe bài cũ",            body: "Mở lại một bài hát bạn thích từ 5 năm trước."),
        .init(id: 38, emoji: "🧃", title: "Uống nước",              body: "Đứng lên, uống một cốc nước đi đã."),
        .init(id: 39, emoji: "🪴", title: "Trồng một việc",         body: "Việc tốt gieo hôm nay, đừng vội nhìn nó nảy mầm."),
        .init(id: 40, emoji: "🧭", title: "Nghe trực giác",         body: "Khi hai chọn lựa ngang nhau, chọn cái làm bạn thấy nhẹ hơn."),
        .init(id: 41, emoji: "🧱", title: "Chắc từng viên",         body: "Xây xong một viên gạch là đủ cho hôm nay."),
        .init(id: 42, emoji: "🏃", title: "Hoãn 1 việc",            body: "Hoãn một việc không cấp, dành sức cho việc đang dở."),
        .init(id: 43, emoji: "🧊", title: "Giữ lạnh đầu",           body: "Email / tin nhắn giận dữ — soạn xong, đọc lại rồi hãy gửi."),
        .init(id: 44, emoji: "🔑", title: "Mở một cửa",             body: "Hỏi một câu bạn từng ngại hỏi — có khi mở ra nhiều thứ."),
        .init(id: 45, emoji: "🫶", title: "Dễ với mình",            body: "Nói với bản thân đúng câu bạn muốn người khác nói với bạn."),
        .init(id: 46, emoji: "🧭", title: "Dừng lại 1 nhịp",        body: "Trước khi nhận thêm việc, đếm xem đang gánh bao nhiêu."),
        .init(id: 47, emoji: "🧺", title: "Giặt thay cho tắm",      body: "Có hôm, dọn / giặt đồ cũng chữa lành bằng đi chơi."),
        .init(id: 48, emoji: "🌊", title: "Thuận dòng",             body: "Khi mọi thứ không đi theo ý, đổi cách — đừng đổi mình."),
        .init(id: 49, emoji: "🎒", title: "Nhẹ hành lý",            body: "Trong đầu cũng có hành lý. Bỏ bớt một chuyện cũ."),
        .init(id: 50, emoji: "🧿", title: "Ngày bình",              body: "Một ngày không có gì đặc biệt cũng là ngày tốt."),
        .init(id: 51, emoji: "📅", title: "Chốt lịch",              body: "Việc đã lùi 2 lần — chốt một mốc rồi bước vào."),
        .init(id: 52, emoji: "🥗", title: "Ăn tử tế",               body: "Một bữa đàng hoàng hôm nay — dù chỉ 15 phút."),
        .init(id: 53, emoji: "💡", title: "Ý nhỏ sáng",             body: "Ghi ngay ý tưởng thoáng qua — không là mất."),
        .init(id: 54, emoji: "🧏", title: "Im vài phút",            body: "Vài phút không nói gì, không nghe gì, mắt nhìn ra xa."),
        .init(id: 55, emoji: "🪵", title: "Gọn nhà",                body: "Mỗi lần đi ngang một thứ 3 lần không dùng — cân nhắc bỏ."),
        .init(id: 56, emoji: "🧂", title: "Vừa đủ gia vị",          body: "Đời cần vừa đủ: không quá nhạt, không quá mặn."),
        .init(id: 57, emoji: "🎳", title: "Thử một lần",            body: "Thử lần này không mất gì. Không thử mới là mất."),
        .init(id: 58, emoji: "🧮", title: "Chia nhỏ",               body: "Số lớn trong đầu — chia ra tuần, ra ngày, ra bước."),
        .init(id: 59, emoji: "🌻", title: "Quay về ánh sáng",       body: "Nếu lạc một ít, cứ quay về thứ làm bạn thấy sống."),
    ]

    static func count() -> Int { all.count }
    static func get(_ id: Int) -> Fortune? { all.first { $0.id == id } }

    /// Quẻ hôm nay — chọn theo ngày / tháng / năm nên mở cả ngày vẫn ra một quẻ.
    func today(for date: Date = Date()) -> Fortune {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        let y = c.year ?? 0
        let m = c.month ?? 0
        let d = c.day ?? 0
        let seed = UInt64(y * 10000 + m * 100 + d)
        var g = SeededRNG(seed: seed)
        let idx = Int.random(in: 0..<Self.all.count, using: &g)
        return Self.all[idx]
    }

    /// Một quẻ bất kỳ (không ảnh hưởng Hôm nay).
    func drawRandom() -> Fortune {
        var g = SystemRandomNumberGenerator()
        let idx = Int.random(in: 0..<Self.all.count, using: &g)
        return Self.all[idx]
    }

    /// Ghi vào lịch sử (dùng khi bốc ở tab Bốc quẻ).
    func record(_ f: Fortune) {
        history.insert(DrawEntry(fortuneId: f.id, date: Date()), at: 0)
        if history.count > 200 { history = Array(history.prefix(200)) }
        save()
    }

    func delete(_ entry: DrawEntry) {
        history.removeAll { $0.id == entry.id }
        save()
    }

    func clear() {
        history = []
        save()
    }

    private func save() {
        if let d = try? JSONEncoder().encode(history) {
            UserDefaults.standard.set(d, forKey: historyKey)
        }
    }

    private func load() {
        if let d = UserDefaults.standard.data(forKey: historyKey),
           let list = try? JSONDecoder().decode([DrawEntry].self, from: d) {
            history = list
        }
    }
}

/// Bộ sinh số giả ngẫu nhiên dựa trên seed (SplitMix64).
/// Dùng cho "quẻ hôm nay" để kết quả cố định theo ngày.
struct SeededRNG: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { self.state = seed &+ 0x9E3779B97F4A7C15 }
    mutating func next() -> UInt64 {
        state = state &+ 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
