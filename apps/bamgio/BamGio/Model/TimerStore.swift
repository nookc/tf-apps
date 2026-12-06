import Foundation
import Combine

/// State chung cho bấm giờ và hẹn giờ. Lưu vào UserDefaults để khi app bị đóng/khoá máy mở lại không mất.
final class TimerStore: ObservableObject {
    // MARK: Bấm giờ (stopwatch, đếm lên)
    @Published private(set) var swRunning: Bool = false
    /// Mốc "bây giờ" khi lần cuối Start; dùng để tính thời gian đã chạy.
    @Published private(set) var swAnchor: Date? = nil
    /// Số giây đã tích luỹ trước khi Start lần này.
    @Published private(set) var swAccumulated: TimeInterval = 0
    @Published private(set) var swLaps: [TimeInterval] = []
    /// Thời điểm tuyệt đối của lần Lap trước (so với mốc chung). Dùng để tính thời gian từng vòng.
    @Published private(set) var swLastLapAt: TimeInterval = 0

    var swElapsed: TimeInterval {
        swAccumulated + (swRunning ? Date().timeIntervalSince(swAnchor ?? Date()) : 0)
    }

    func swStartPause() {
        if swRunning {
            swAccumulated += Date().timeIntervalSince(swAnchor ?? Date())
            swRunning = false
            swAnchor = nil
        } else {
            swAnchor = Date()
            swRunning = true
        }
        save()
    }

    func swReset() {
        swRunning = false
        swAnchor = nil
        swAccumulated = 0
        swLaps = []
        swLastLapAt = 0
        save()
    }

    func swLap() {
        let total = swElapsed
        let lap = max(0, total - swLastLapAt)
        swLaps.insert(lap, at: 0)
        swLastLapAt = total
        save()
    }

    // MARK: Hẹn giờ (countdown, đếm xuống)
    @Published private(set) var cdRunning: Bool = false
    /// Tổng thời gian đã đặt (giây).
    @Published var cdTotal: TimeInterval = 300
    /// Thời điểm kết thúc, khi đang chạy.
    @Published private(set) var cdEnd: Date? = nil
    /// Số giây còn lại khi đang tạm dừng.
    @Published private(set) var cdPaused: TimeInterval = 0
    /// Khi vừa chạy xong (chạm 0), bật cờ để UI báo.
    @Published var cdDoneAt: Date? = nil

    var cdRemaining: TimeInterval {
        if cdRunning {
            return max(0, (cdEnd ?? Date()).timeIntervalSince(Date()))
        }
        return cdPaused > 0 ? cdPaused : cdTotal
    }

    func cdStartPause() {
        if cdRunning {
            cdPaused = cdRemaining
            cdRunning = false
            cdEnd = nil
        } else {
            let left = cdPaused > 0 ? cdPaused : cdTotal
            guard left > 0 else { return }
            cdEnd = Date().addingTimeInterval(left)
            cdPaused = 0
            cdRunning = true
        }
        save()
    }

    func cdReset() {
        cdRunning = false
        cdEnd = nil
        cdPaused = 0
        cdDoneAt = nil
        save()
    }

    func cdSetTotal(_ seconds: TimeInterval) {
        cdTotal = max(1, seconds)
        cdReset()
    }

    /// Kiểm tra mỗi tick: nếu đang chạy đã về 0 thì dừng + báo.
    func checkCountdownDone() {
        if cdRunning, cdRemaining <= 0.001 {
            cdRunning = false
            cdEnd = nil
            cdPaused = 0
            cdDoneAt = Date()
            save()
        }
    }

    // MARK: Lưu / nạp
    private let key = "bamgio.state.v1"

    init() {
        load()
    }

    private struct Snapshot: Codable {
        var swRunning: Bool
        var swAnchor: Date?
        var swAccumulated: TimeInterval
        var swLaps: [TimeInterval]
        var swLastLapAt: TimeInterval
        var cdRunning: Bool
        var cdTotal: TimeInterval
        var cdEnd: Date?
        var cdPaused: TimeInterval
    }

    private func save() {
        let s = Snapshot(swRunning: swRunning, swAnchor: swAnchor, swAccumulated: swAccumulated,
                         swLaps: swLaps, swLastLapAt: swLastLapAt, cdRunning: cdRunning,
                         cdTotal: cdTotal, cdEnd: cdEnd, cdPaused: cdPaused)
        if let d = try? JSONEncoder().encode(s) {
            UserDefaults.standard.set(d, forKey: key)
        }
    }

    private func load() {
        guard let d = UserDefaults.standard.data(forKey: key),
              let s = try? JSONDecoder().decode(Snapshot.self, from: d) else { return }
        swRunning = s.swRunning
        swAnchor = s.swAnchor
        swAccumulated = s.swAccumulated
        swLaps = s.swLaps
        swLastLapAt = s.swLastLapAt
        cdRunning = s.cdRunning
        cdTotal = s.cdTotal > 0 ? s.cdTotal : 300
        cdEnd = s.cdEnd
        cdPaused = s.cdPaused
        // Nếu lúc bị đóng app bộ đếm đã quá hạn, dừng + báo xong luôn.
        if cdRunning, let e = cdEnd, e <= Date() {
            cdRunning = false
            cdEnd = nil
            cdPaused = 0
            cdDoneAt = e
        }
    }
}

enum Fmt {
    /// MM:SS.cc (centiseconds) cho bấm giờ.
    static func stopwatch(_ t: TimeInterval) -> String {
        let total = max(0, t)
        let m = Int(total) / 60
        let s = Int(total) % 60
        let cs = Int((total - floor(total)) * 100)
        return String(format: "%02d:%02d.%02d", m, s, cs)
    }

    /// H:MM:SS (bỏ H nếu < 1 giờ) cho hẹn giờ.
    static func countdown(_ t: TimeInterval) -> String {
        let total = max(0, Int(ceil(t)))
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%02d:%02d", m, s)
    }

    static func lap(_ t: TimeInterval) -> String { stopwatch(t) }
}
