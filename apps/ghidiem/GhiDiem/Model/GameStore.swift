import Foundation

struct Game: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var players: [String]
    /// rounds[i][p] = điểm người p ở lượt i
    var rounds: [[Int]] = []
    var lowWins = false
    var started = Date()

    func total(_ p: Int) -> Int { rounds.reduce(0) { $0 + ($1.indices.contains(p) ? $1[p] : 0) } }

    var leaders: [Int] {
        guard !players.isEmpty, !rounds.isEmpty else { return [] }
        let totals = players.indices.map(total)
        let best = lowWins ? totals.min()! : totals.max()!
        return players.indices.filter { totals[$0] == best }
    }

    /// Thứ hạng theo tổng điểm
    var ranking: [(name: String, total: Int)] {
        let list = players.indices.map { (players[$0], total($0)) }
        return list.sorted { lowWins ? $0.1 < $1.1 : $0.1 > $1.1 }.map { (name: $0.0, total: $0.1) }
    }
}

/// Ván đang chơi và các ván đã kết thúc, chỉ lưu trên máy.
final class GameStore: ObservableObject {
    @Published var current: Game? { didSet { save() } }
    @Published private(set) var finished: [Game] = [] { didSet { save() } }

    private let key = "games.v1"

    private struct Saved: Codable { var current: Game?; var finished: [Game] }

    init() {
        switch Launch.shot {
        case "board", "history":
            current = GameStore.demoBoard
            finished = GameStore.demoFinished
            return
        case "setup":
            return
        default: break
        }
        if let d = UserDefaults.standard.data(forKey: key), let s = try? JSONDecoder().decode(Saved.self, from: d) {
            current = s.current
            finished = s.finished
        }
    }

    func start(title: String, players: [String], lowWins: Bool) {
        current = Game(title: title, players: players, lowWins: lowWins)
    }

    func addRound(_ scores: [Int]) { current?.rounds.append(scores) }

    func undoRound() { if current?.rounds.isEmpty == false { current?.rounds.removeLast() } }

    func update(round: Int, scores: [Int]) {
        guard let c = current, c.rounds.indices.contains(round) else { return }
        current?.rounds[round] = scores
    }

    func finish() {
        guard let g = current else { return }
        if !g.rounds.isEmpty { finished.insert(g, at: 0) }
        current = nil
    }

    func deleteFinished(at o: IndexSet) { finished.remove(atOffsets: o) }

    private func save() {
        guard Launch.shot == nil else { return }
        if let d = try? JSONEncoder().encode(Saved(current: current, finished: finished)) {
            UserDefaults.standard.set(d, forKey: key)
        }
    }

    static let demoBoard = Game(title: "Tiến lên tối thứ Bảy", players: ["An", "Bình", "Chi", "Dũng"],
                                rounds: [[3, -1, -1, -1], [-2, 4, -1, -1], [-1, -1, 3, -1], [5, -2, -2, -1], [-1, 2, -1, 0], [2, -1, 1, -2]])
    static let demoFinished: [Game] = [
        Game(title: "Uno cả nhà", players: ["Bố", "Mẹ", "Lan", "Hùng"],
             rounds: [[0, 25, 40, 12], [18, 0, 22, 30], [9, 14, 0, 27]], lowWins: true,
             started: Date().addingTimeInterval(-86400 * 2)),
        Game(title: "Cờ tỷ phú", players: ["Minh", "Hà", "Tú"],
             rounds: [[1500, 900, 1200], [300, 700, -200]], started: Date().addingTimeInterval(-86400 * 5)),
    ]
}
