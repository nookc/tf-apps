import Foundation

enum Platform: String, CaseIterable, Identifiable {
    case windows = "Windows"
    case mac = "macOS"
    var id: String { rawValue }
}

struct Category: Identifiable, Hashable {
    let id: String
    let name: String
    let icon: String      // SF Symbol
    let blurb: String
}

struct Tip: Identifiable, Hashable {
    let id: String
    let category: String
    let title: String
    let summary: String
    let steps: [String]
    let note: String?

    init(_ id: String, _ category: String, _ title: String, _ summary: String, _ steps: [String], note: String? = nil) {
        self.id = id; self.category = category; self.title = title
        self.summary = summary; self.steps = steps; self.note = note
    }
}

struct Shortcut: Identifiable, Hashable {
    let id: String
    let group: String
    let action: String
    let windows: String?
    let mac: String?
}

enum Content {
    static let categories: [Category] = [
        Category(id: "win", name: "Windows", icon: "pc", blurb: "Mẹo dùng Windows 10 và 11"),
        Category(id: "mac", name: "macOS", icon: "laptopcomputer", blurb: "Mẹo dùng máy Mac"),
        Category(id: "iphone", name: "iPhone", icon: "iphone", blurb: "Mẹo dùng iPhone, iOS"),
        Category(id: "web", name: "Trình duyệt", icon: "globe", blurb: "Chrome, Edge, Safari, Firefox"),
        Category(id: "office", name: "Word & Excel", icon: "doc.text", blurb: "Soạn thảo và bảng tính"),
        Category(id: "safe", name: "Bảo mật", icon: "lock.shield", blurb: "Giữ tài khoản và máy an toàn"),
        Category(id: "net", name: "Mạng & Wi‑Fi", icon: "wifi", blurb: "Sửa lỗi mạng thường gặp"),
        Category(id: "care", name: "Bảo trì máy", icon: "wrench.and.screwdriver", blurb: "Giữ máy chạy nhanh, bền"),
    ]

    static func category(_ id: String) -> Category? { categories.first { $0.id == id } }

    static let tips: [Tip] = [
        // Windows
        Tip("w1", "win", "Chụp một vùng màn hình", "Không cần cài thêm phần mềm, Windows có sẵn công cụ cắt màn hình.",
            ["Nhấn Windows + Shift + S.", "Kéo chuột chọn vùng cần chụp (hoặc chọn cửa sổ, toàn màn hình ở thanh trên cùng).",
             "Ảnh được chép vào bộ nhớ tạm: dán (Ctrl + V) vào Zalo, Word, Paint…",
             "Bấm vào thông báo hiện ra góc phải nếu muốn vẽ, đánh dấu hoặc lưu thành tệp."]),
        Tip("w2", "win", "Xem lại những thứ đã sao chép", "Lịch sử bộ nhớ tạm giữ nhiều đoạn văn bản và ảnh bạn đã copy.",
            ["Nhấn Windows + V.", "Lần đầu, bấm Bật (Turn on).", "Từ đó mỗi lần nhấn Windows + V sẽ hiện danh sách, bấm vào mục muốn dán.",
             "Bấm biểu tượng ghim để giữ mục hay dùng, kể cả khi khởi động lại máy."]),
        Tip("w3", "win", "Chia đôi màn hình nhanh", "Đặt hai cửa sổ cạnh nhau để vừa xem vừa làm.",
            ["Chọn cửa sổ thứ nhất, nhấn Windows + ← (hoặc →).", "Windows gợi ý các cửa sổ còn lại cho nửa bên kia, bấm chọn một cái.",
             "Trên Windows 11, rê chuột lên nút phóng to để chọn các kiểu chia 3, 4 ô."]),
        Tip("w4", "win", "Mở lại tab hoặc cửa sổ lỡ đóng trong File Explorer", "Tìm lại thư mục vừa mở.",
            ["Mở File Explorer (Windows + E).", "Mục Gần đây (Recent) ở trang Home liệt kê tệp và thư mục vừa mở.",
             "Trong trình duyệt, Ctrl + Shift + T mở lại tab vừa đóng."]),
        Tip("w5", "win", "Tắt ứng dụng bị treo", "Khi một phần mềm không phản hồi.",
            ["Nhấn Ctrl + Shift + Esc để mở Task Manager.", "Chọn ứng dụng bị treo trong danh sách.", "Bấm End task (Kết thúc tác vụ)."],
            note: "Dữ liệu chưa lưu trong ứng dụng đó sẽ mất."),
        Tip("w6", "win", "Tắt ứng dụng tự chạy khi khởi động", "Máy khởi động chậm thường do quá nhiều ứng dụng tự chạy.",
            ["Mở Task Manager (Ctrl + Shift + Esc).", "Vào thẻ Startup apps (Ứng dụng khởi động).",
             "Bấm chuột phải vào ứng dụng không cần thiết, chọn Disable.", "Khởi động lại máy để thấy khác biệt."],
            note: "Không tắt phần mềm diệt virus hay driver âm thanh, bàn phím."),
        Tip("w7", "win", "Gõ biểu tượng cảm xúc và ký tự đặc biệt", "Bảng emoji có sẵn trong Windows.",
            ["Đặt con trỏ ở chỗ cần gõ.", "Nhấn Windows + . (dấu chấm).", "Chọn emoji, ký hiệu (©, →, °) hoặc kaomoji."]),
        Tip("w8", "win", "Khoá máy khi rời bàn", "Một phím tắt giữ máy an toàn khi bạn đi ra ngoài.",
            ["Nhấn Windows + L.", "Máy về màn hình khoá, ứng dụng vẫn chạy nguyên.", "Mở lại bằng mật khẩu hoặc mã PIN."]),
        Tip("w9", "win", "Ghi lại màn hình", "Quay video màn hình không cần phần mềm ngoài.",
            ["Windows 11: mở Snipping Tool, chọn biểu tượng máy quay, bấm New và chọn vùng cần quay.",
             "Hoặc nhấn Windows + Alt + R để quay cửa sổ đang mở bằng Xbox Game Bar.",
             "Video được lưu trong thư mục Videos."]),

        // macOS
        Tip("m1", "mac", "Chụp màn hình trên Mac", "Ba kiểu chụp hay dùng nhất.",
            ["Cmd + Shift + 3: chụp toàn màn hình.", "Cmd + Shift + 4: kéo chọn một vùng.",
             "Cmd + Shift + 4 rồi nhấn phím cách: chụp một cửa sổ.", "Cmd + Shift + 5: mở bảng chụp/quay màn hình, chọn nơi lưu."]),
        Tip("m2", "mac", "Tìm mọi thứ bằng Spotlight", "Mở ứng dụng, tệp, tính toán nhanh chỉ bằng bàn phím.",
            ["Nhấn Cmd + Phím cách.", "Gõ tên ứng dụng hoặc tệp rồi nhấn Return.",
             "Gõ phép tính (vd 125*8) hoặc đổi đơn vị (vd 10 inch to cm) để xem kết quả ngay."]),
        Tip("m3", "mac", "Thoát ứng dụng bị treo", "Khi ứng dụng quay vòng mãi.",
            ["Nhấn Cmd + Option + Esc.", "Chọn ứng dụng bị treo.", "Bấm Force Quit (Buộc thoát)."]),
        Tip("m4", "mac", "Xem nhanh tệp không cần mở", "Quick Look cho xem ảnh, PDF, video ngay trong Finder.",
            ["Chọn tệp trong Finder.", "Nhấn phím cách để xem nhanh.", "Nhấn phím cách lần nữa để đóng."]),
        Tip("m5", "mac", "Chuyển nhanh giữa các ứng dụng", "Thay vì bấm chuột vào Dock.",
            ["Giữ Cmd, nhấn Tab liên tục để chọn ứng dụng.", "Thả Cmd để chuyển sang.",
             "Cmd + ` (phím dưới Esc) chuyển giữa các cửa sổ của cùng một ứng dụng."]),
        Tip("m6", "mac", "Dán văn bản không kèm định dạng", "Dán chữ vào email, tài liệu mà không mang theo phông và màu gốc.",
            ["Copy đoạn chữ như bình thường.", "Nhấn Cmd + Option + Shift + V để dán dạng chữ thuần (trong hầu hết ứng dụng)."]),

        // iPhone
        Tip("i1", "iphone", "Biến bàn phím thành bàn di chuột", "Di chuyển con trỏ chính xác khi sửa văn bản.",
            ["Khi đang gõ, chạm và giữ phím cách.", "Bàn phím chuyển xám, kéo ngón tay để di chuyển con trỏ.", "Thả tay để gõ tiếp."]),
        Tip("i2", "iphone", "Quét tài liệu bằng ứng dụng Ghi chú", "Không cần ứng dụng scan riêng.",
            ["Mở Ghi chú, tạo ghi chú mới.", "Chạm biểu tượng kẹp giấy hoặc máy ảnh, chọn Quét tài liệu.",
             "Đưa máy lên tài liệu, iPhone tự chụp và cắt góc.", "Chạm Lưu, có thể chia sẻ thành PDF."]),
        Tip("i3", "iphone", "Copy chữ trong ảnh", "Live Text nhận chữ trong ảnh và camera.",
            ["Mở ảnh có chữ trong ứng dụng Ảnh.", "Chạm và giữ lên chữ, kéo chọn đoạn cần lấy.", "Chọn Sao chép hoặc Tra cứu, Dịch."]),
        Tip("i4", "iphone", "Hoàn tác khi gõ nhầm", "Lắc máy hoặc dùng cử chỉ ba ngón.",
            ["Vuốt ba ngón sang trái để hoàn tác, sang phải để làm lại.", "Hoặc lắc nhẹ iPhone, chọn Hoàn tác."]),
        Tip("i5", "iphone", "Tìm nhanh cài đặt", "Không phải lục từng mục trong Cài đặt.",
            ["Mở Cài đặt.", "Vuốt xuống ở trang đầu để hiện ô tìm kiếm.", "Gõ tên cài đặt, vd \"độ sáng\", \"hotspot\"."]),
        Tip("i6", "iphone", "Chia sẻ mật khẩu Wi‑Fi cho người bên cạnh", "Không cần đọc mật khẩu.",
            ["Mở khoá iPhone của bạn, đặt gần iPhone/iPad của người kia.", "Người kia chọn mạng Wi‑Fi đó.",
             "Trên máy bạn hiện bảng Chia sẻ mật khẩu, chạm Chia sẻ."],
            note: "Hai người cần có Apple ID của nhau trong Danh bạ."),

        // Web
        Tip("b1", "web", "Mở lại tab vừa đóng", "Lỡ tay đóng tab quan trọng.",
            ["Windows: Ctrl + Shift + T.", "Mac: Cmd + Shift + T.", "Nhấn nhiều lần để mở lại các tab đóng trước đó."]),
        Tip("b2", "web", "Tìm chữ trong trang", "Nhảy tới đúng đoạn cần đọc.",
            ["Nhấn Ctrl + F (Mac: Cmd + F).", "Gõ từ cần tìm, nhấn Enter để sang kết quả tiếp theo."]),
        Tip("b3", "web", "Phóng to, thu nhỏ trang", "Chữ quá bé hoặc trang bị tràn.",
            ["Ctrl + dấu + để phóng to, Ctrl + dấu − để thu nhỏ (Mac dùng Cmd).", "Ctrl + 0 (Mac: Cmd + 0) để về cỡ mặc định."]),
        Tip("b4", "web", "Duyệt web ẩn danh", "Không lưu lịch sử, cookie trên máy sau khi đóng.",
            ["Chrome, Edge: Ctrl + Shift + N (Mac: Cmd + Shift + N).", "Firefox: Ctrl + Shift + P.", "Safari: Cmd + Shift + N."],
            note: "Ẩn danh không giấu bạn với nhà mạng, công ty hay trang web bạn vào."),
        Tip("b5", "web", "Xoá bộ nhớ đệm khi trang bị lỗi", "Trang hiển thị sai, không tải được nội dung mới.",
            ["Nhấn Ctrl + Shift + Delete (Mac Chrome: Cmd + Shift + Delete).", "Chọn khoảng thời gian, tích Ảnh và tệp được lưu trong bộ nhớ đệm.",
             "Bấm Xoá dữ liệu, rồi tải lại trang."]),
        Tip("b6", "web", "Tải lại trang bỏ qua bộ nhớ đệm", "Khi muốn chắc chắn thấy bản mới nhất.",
            ["Windows: Ctrl + F5 hoặc Ctrl + Shift + R.", "Mac: Cmd + Shift + R."]),

        // Office
        Tip("o1", "office", "Cố định dòng tiêu đề trong Excel", "Cuộn xuống vẫn thấy tiêu đề cột.",
            ["Chọn thẻ View (Xem).", "Bấm Freeze Panes → Freeze Top Row (Cố định hàng trên cùng)."]),
        Tip("o2", "office", "Tự điền chuỗi số, ngày", "Không cần gõ tay từng ô.",
            ["Gõ hai giá trị đầu, vd 1 và 2.", "Chọn cả hai ô, kéo nút vuông nhỏ ở góc dưới phải xuống.", "Excel tự điền 3, 4, 5…"]),
        Tip("o3", "office", "Tách họ tên thành nhiều cột", "Flash Fill đoán theo mẫu bạn gõ.",
            ["Bên cạnh cột họ tên, gõ tên của dòng đầu tiên.", "Sang dòng thứ hai, nhấn Ctrl + E.", "Excel tự điền tên cho các dòng còn lại."]),
        Tip("o4", "office", "Tính tổng nhanh", "Không cần nhớ công thức.",
            ["Chọn ô ngay dưới cột số.", "Nhấn Alt + = (Mac: Cmd + Shift + T).", "Nhấn Enter để nhận tổng."]),
        Tip("o5", "office", "Bỏ định dạng chữ trong Word", "Đoạn văn dán vào lộn xộn phông chữ.",
            ["Chọn đoạn chữ.", "Nhấn Ctrl + Space để bỏ định dạng ký tự.", "Nhấn Ctrl + Q để bỏ định dạng đoạn văn."]),
        Tip("o6", "office", "Tạo mục lục tự động trong Word", "Mục lục cập nhật số trang theo tiêu đề.",
            ["Gán kiểu Heading 1, Heading 2 cho các tiêu đề (thẻ Home → Styles).",
             "Đặt con trỏ ở đầu tài liệu, chọn thẻ References → Table of Contents.",
             "Khi sửa nội dung, bấm Update Table để cập nhật."]),

        // Safe
        Tip("s1", "safe", "Bật xác minh 2 bước", "Lớp khoá thứ hai cho tài khoản quan trọng.",
            ["Vào phần Bảo mật của tài khoản (Google, Facebook, Zalo, ngân hàng…).", "Bật Xác minh 2 bước / 2FA.",
             "Ưu tiên ứng dụng xác thực hoặc khoá bảo mật thay vì SMS nếu có.", "Lưu mã dự phòng ở nơi an toàn."]),
        Tip("s2", "safe", "Nhận diện tin nhắn lừa đảo", "Dấu hiệu thường gặp của tin nhắn, email giả mạo.",
            ["Giục bạn làm gấp: \"tài khoản sẽ bị khoá trong 24 giờ\".", "Đường link lạ, sai chính tả tên miền ngân hàng hay dịch vụ.",
             "Hỏi mật khẩu, mã OTP, số thẻ.", "Khi nghi ngờ, tự mở ứng dụng chính thức hoặc gọi tổng đài thay vì bấm link."],
            note: "Ngân hàng không bao giờ hỏi mã OTP của bạn."),
        Tip("s3", "safe", "Mật khẩu mạnh, dễ nhớ", "Dùng cụm từ dài thay vì ký tự rối.",
            ["Ghép 4–5 từ ngẫu nhiên, vd \"meo-xanh-ban-phim-mua\".", "Mỗi trang một mật khẩu khác nhau.",
             "Dùng trình quản lý mật khẩu (iCloud Keychain, Google Password Manager, Bitwarden) để khỏi phải nhớ."]),
        Tip("s4", "safe", "Cập nhật hệ điều hành", "Bản cập nhật vá các lỗ hổng bảo mật.",
            ["Windows: Settings → Windows Update → Check for updates.", "Mac: Cài đặt hệ thống → Cài đặt chung → Cập nhật phần mềm.",
             "iPhone: Cài đặt → Cài đặt chung → Cập nhật phần mềm, bật Cập nhật tự động."]),
        Tip("s5", "safe", "Sao lưu theo quy tắc 3‑2‑1", "Không mất dữ liệu khi hỏng máy.",
            ["Giữ 3 bản dữ liệu quan trọng.", "Trên 2 loại thiết bị khác nhau (máy tính + ổ cứng ngoài).",
             "1 bản để ở nơi khác (đám mây như iCloud, Google Drive, OneDrive)."]),

        // Net
        Tip("n1", "net", "Wi‑Fi có sóng mà không vào mạng", "Các bước tự sửa trước khi gọi nhà mạng.",
            ["Rút điện modem/router 30 giây rồi cắm lại, đợi 2–3 phút.", "Trên máy, tắt Wi‑Fi rồi bật lại.",
             "Thử máy khác: nếu tất cả đều mất mạng, lỗi ở modem hoặc nhà mạng.",
             "Windows: Settings → Network & internet → Advanced → Network reset (nếu chỉ máy bạn bị)."]),
        Tip("n2", "net", "Xem mật khẩu Wi‑Fi đã lưu", "Quên mật khẩu mà máy đã từng kết nối.",
            ["Windows 11: Settings → Network & internet → Wi‑Fi → Manage known networks → chọn mạng → View Wi‑Fi security key.",
             "Mac: mở Keychain Access, tìm tên mạng, tích Show password.",
             "iPhone (iOS 16+): Cài đặt → Wi‑Fi → chạm (i) cạnh mạng → chạm Mật khẩu."]),
        Tip("n3", "net", "Kiểm tra tốc độ mạng", "Biết mạng chậm do đâu.",
            ["Mở trang đo tốc độ (vd fast.com) trên trình duyệt.", "Đo khi đứng gần router và khi ở xa để so sánh.",
             "Dùng dây mạng LAN nếu cần ổn định, nhất là khi chơi game hay gọi video."]),
        Tip("n4", "net", "Đặt router ở chỗ tốt", "Sóng Wi‑Fi mạnh hơn mà không tốn tiền.",
            ["Đặt ở giữa nhà, trên cao, thoáng.", "Tránh để sau tủ kim loại, bể cá, lò vi sóng.", "Nhà nhiều tầng cân nhắc thêm bộ mesh."]),

        // Care
        Tip("c1", "care", "Dọn ổ đĩa trên Windows", "Giải phóng dung lượng an toàn.",
            ["Settings → System → Storage.", "Bấm Temporary files, chọn mục cần xoá (tệp tạm, thùng rác…), bấm Remove files.",
             "Bật Storage Sense để Windows tự dọn định kỳ."]),
        Tip("c2", "care", "Kiểm tra dung lượng trên Mac", "Xem cái gì chiếm nhiều chỗ.",
            ["Cài đặt hệ thống → Cài đặt chung → Dung lượng.", "Xem từng mục, bấm (i) để xoá tệp lớn hoặc không dùng.",
             "Bật Tối ưu hoá dung lượng để đưa tệp cũ lên iCloud."]),
        Tip("c3", "care", "Giữ pin laptop bền", "Thói quen sạc giúp pin lâu chai.",
            ["Không để máy nóng khi sạc, tránh đặt trên chăn, gối.", "Bật chế độ sạc tối ưu (Mac: Sạc pin được tối ưu hoá; nhiều laptop Windows có giới hạn sạc 80%).",
             "Không cần xả cạn pin mới sạc."]),
        Tip("c4", "care", "Khởi động lại định kỳ", "Đơn giản mà sửa được nhiều lỗi lặt vặt.",
            ["Khởi động lại máy ít nhất mỗi tuần một lần.", "Chọn Restart (Khởi động lại), không chỉ gập máy hay Sleep.",
             "Nhiều bản cập nhật chỉ áp dụng sau khi khởi động lại."]),
        Tip("c5", "care", "Vệ sinh bàn phím, màn hình", "Lau đúng cách để không hỏng máy.",
            ["Tắt máy, rút sạc.", "Dùng khăn sợi nhỏ hơi ẩm, không xịt nước trực tiếp lên máy.", "Dùng bình khí nén thổi bụi khe phím."]),
    ]

    static let shortcuts: [Shortcut] = [
        // Cơ bản
        Shortcut(id: "k1", group: "Cơ bản", action: "Sao chép", windows: "Ctrl + C", mac: "Cmd + C"),
        Shortcut(id: "k2", group: "Cơ bản", action: "Cắt", windows: "Ctrl + X", mac: "Cmd + X"),
        Shortcut(id: "k3", group: "Cơ bản", action: "Dán", windows: "Ctrl + V", mac: "Cmd + V"),
        Shortcut(id: "k4", group: "Cơ bản", action: "Hoàn tác", windows: "Ctrl + Z", mac: "Cmd + Z"),
        Shortcut(id: "k5", group: "Cơ bản", action: "Làm lại", windows: "Ctrl + Y", mac: "Cmd + Shift + Z"),
        Shortcut(id: "k6", group: "Cơ bản", action: "Chọn tất cả", windows: "Ctrl + A", mac: "Cmd + A"),
        Shortcut(id: "k7", group: "Cơ bản", action: "Lưu", windows: "Ctrl + S", mac: "Cmd + S"),
        Shortcut(id: "k8", group: "Cơ bản", action: "In", windows: "Ctrl + P", mac: "Cmd + P"),
        Shortcut(id: "k9", group: "Cơ bản", action: "Tìm trong trang/tài liệu", windows: "Ctrl + F", mac: "Cmd + F"),
        // Hệ thống
        Shortcut(id: "s1", group: "Hệ thống", action: "Chuyển ứng dụng", windows: "Alt + Tab", mac: "Cmd + Tab"),
        Shortcut(id: "s2", group: "Hệ thống", action: "Đóng cửa sổ/ứng dụng", windows: "Alt + F4", mac: "Cmd + Q"),
        Shortcut(id: "s3", group: "Hệ thống", action: "Khoá màn hình", windows: "Windows + L", mac: "Ctrl + Cmd + Q"),
        Shortcut(id: "s4", group: "Hệ thống", action: "Hiện màn hình nền", windows: "Windows + D", mac: "Cmd + F3"),
        Shortcut(id: "s5", group: "Hệ thống", action: "Mở trình quản lý tệp", windows: "Windows + E", mac: "Cmd + Option + Space"),
        Shortcut(id: "s6", group: "Hệ thống", action: "Tìm kiếm", windows: "Windows + S", mac: "Cmd + Space"),
        Shortcut(id: "s7", group: "Hệ thống", action: "Buộc thoát ứng dụng treo", windows: "Ctrl + Shift + Esc", mac: "Cmd + Option + Esc"),
        Shortcut(id: "s8", group: "Hệ thống", action: "Mở cài đặt", windows: "Windows + I", mac: "Cmd + ,"),
        Shortcut(id: "s9", group: "Hệ thống", action: "Bảng emoji", windows: "Windows + .", mac: "Ctrl + Cmd + Space"),
        Shortcut(id: "s10", group: "Hệ thống", action: "Lịch sử bộ nhớ tạm", windows: "Windows + V", mac: nil),
        Shortcut(id: "s11", group: "Hệ thống", action: "Chia màn hình trái/phải", windows: "Windows + ← / →", mac: nil),
        // Chụp màn hình
        Shortcut(id: "c1", group: "Chụp màn hình", action: "Chụp một vùng", windows: "Windows + Shift + S", mac: "Cmd + Shift + 4"),
        Shortcut(id: "c2", group: "Chụp màn hình", action: "Chụp toàn màn hình", windows: "PrtScn", mac: "Cmd + Shift + 3"),
        Shortcut(id: "c3", group: "Chụp màn hình", action: "Chụp và lưu ngay thành tệp", windows: "Windows + PrtScn", mac: "Cmd + Shift + 3"),
        Shortcut(id: "c4", group: "Chụp màn hình", action: "Quay màn hình", windows: "Windows + Alt + R", mac: "Cmd + Shift + 5"),
        // Văn bản
        Shortcut(id: "t1", group: "Văn bản", action: "Chữ đậm", windows: "Ctrl + B", mac: "Cmd + B"),
        Shortcut(id: "t2", group: "Văn bản", action: "Chữ nghiêng", windows: "Ctrl + I", mac: "Cmd + I"),
        Shortcut(id: "t3", group: "Văn bản", action: "Gạch chân", windows: "Ctrl + U", mac: "Cmd + U"),
        Shortcut(id: "t4", group: "Văn bản", action: "Về đầu dòng", windows: "Home", mac: "Cmd + ←"),
        Shortcut(id: "t5", group: "Văn bản", action: "Về cuối dòng", windows: "End", mac: "Cmd + →"),
        Shortcut(id: "t6", group: "Văn bản", action: "Nhảy từng từ", windows: "Ctrl + ← / →", mac: "Option + ← / →"),
        Shortcut(id: "t7", group: "Văn bản", action: "Xoá cả từ phía trước", windows: "Ctrl + Backspace", mac: "Option + Delete"),
        Shortcut(id: "t8", group: "Văn bản", action: "Dán không định dạng", windows: "Ctrl + Shift + V", mac: "Cmd + Option + Shift + V"),
        // Trình duyệt
        Shortcut(id: "b1", group: "Trình duyệt", action: "Mở tab mới", windows: "Ctrl + T", mac: "Cmd + T"),
        Shortcut(id: "b2", group: "Trình duyệt", action: "Đóng tab", windows: "Ctrl + W", mac: "Cmd + W"),
        Shortcut(id: "b3", group: "Trình duyệt", action: "Mở lại tab vừa đóng", windows: "Ctrl + Shift + T", mac: "Cmd + Shift + T"),
        Shortcut(id: "b4", group: "Trình duyệt", action: "Sang tab kế tiếp", windows: "Ctrl + Tab", mac: "Ctrl + Tab"),
        Shortcut(id: "b5", group: "Trình duyệt", action: "Tải lại trang", windows: "F5", mac: "Cmd + R"),
        Shortcut(id: "b6", group: "Trình duyệt", action: "Tải lại bỏ qua bộ nhớ đệm", windows: "Ctrl + F5", mac: "Cmd + Shift + R"),
        Shortcut(id: "b7", group: "Trình duyệt", action: "Cửa sổ ẩn danh", windows: "Ctrl + Shift + N", mac: "Cmd + Shift + N"),
        Shortcut(id: "b8", group: "Trình duyệt", action: "Lên thanh địa chỉ", windows: "Ctrl + L", mac: "Cmd + L"),
        Shortcut(id: "b9", group: "Trình duyệt", action: "Phóng to / thu nhỏ", windows: "Ctrl + + / −", mac: "Cmd + + / −"),
        // Excel
        Shortcut(id: "e1", group: "Excel", action: "Tính tổng nhanh", windows: "Alt + =", mac: "Cmd + Shift + T"),
        Shortcut(id: "e2", group: "Excel", action: "Điền nhanh theo mẫu", windows: "Ctrl + E", mac: "Ctrl + E"),
        Shortcut(id: "e3", group: "Excel", action: "Ngày hôm nay", windows: "Ctrl + ;", mac: "Ctrl + ;"),
        Shortcut(id: "e4", group: "Excel", action: "Sửa ô đang chọn", windows: "F2", mac: "Ctrl + U"),
        Shortcut(id: "e5", group: "Excel", action: "Xuống dòng trong ô", windows: "Alt + Enter", mac: "Option + Return"),
        Shortcut(id: "e6", group: "Excel", action: "Nhảy tới cuối vùng dữ liệu", windows: "Ctrl + mũi tên", mac: "Cmd + mũi tên"),
    ]
}
