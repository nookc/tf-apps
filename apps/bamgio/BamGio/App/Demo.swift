import Foundation

/// Chế độ chụp ảnh App Store (-shot <tên>) và quay video giới thiệu (-demo) trên simulator.
/// Chỉ bật khi app được mở kèm tham số dòng lệnh; người dùng bình thường không bao giờ thấy.
enum Demo {
    static let args = ProcessInfo.processInfo.arguments
    static var shot: String? {
        guard let i = args.firstIndex(of: "-shot"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
    static var demo: Bool { args.contains("-demo") }
    static var active: Bool { shot != nil || demo }
    static let draw = Notification.Name("demo.draw")
    static let drawExtra = Notification.Name("demo.drawExtra")

    static func wait(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1_000_000_000)) }
}
