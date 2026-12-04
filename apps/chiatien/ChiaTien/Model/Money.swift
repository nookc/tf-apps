import Foundation

enum Money {
    private static let fmt: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.groupingSeparator = "."
        f.decimalSeparator = ","
        f.maximumFractionDigits = 0
        return f
    }()

    /// 125000 -> "125.000 đ"
    static func text(_ v: Double) -> String {
        (fmt.string(from: NSNumber(value: v.rounded())) ?? "0") + " đ"
    }

    /// Đọc số người dùng gõ: bỏ dấu chấm, phẩy, khoảng trắng, chữ "đ"
    static func parse(_ s: String) -> Double {
        let digits = s.filter { $0.isNumber }
        return Double(digits) ?? 0
    }

    /// Làm tròn lên tới bội số (vd 1.000 đ) để dễ trả tiền mặt
    static func roundUp(_ v: Double, to step: Double) -> Double {
        guard step > 0 else { return v }
        return (v / step).rounded(.up) * step
    }
}
