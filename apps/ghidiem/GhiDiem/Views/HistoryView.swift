import SwiftUI

struct HistoryView: View {
    @EnvironmentObject private var store: GameStore

    var body: some View {
        NavigationStack {
            Group {
                if store.finished.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "trophy").font(.system(size: 44)).foregroundStyle(.secondary)
                        Text("Chưa có ván nào kết thúc").font(.headline)
                        Text("Bấm \"Kết thúc\" ở ván hiện tại để lưu kết quả vào đây.")
                            .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }
                    .padding(32)
                } else {
                    List {
                        ForEach(store.finished) { g in
                            NavigationLink { FinishedDetail(game: g) } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(g.title).font(.headline)
                                    if let w = g.ranking.first {
                                        Label(w.name + " thắng với " + String(w.total) + " điểm", systemImage: "crown.fill")
                                            .font(.subheadline).foregroundStyle(Color.accentColor)
                                    }
                                    Text("\(g.players.count) người · \(g.rounds.count) lượt · \(g.started.formatted(date: .abbreviated, time: .omitted))")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                .padding(.vertical, 2)
                            }
                        }
                        .onDelete(perform: store.deleteFinished)
                    }
                }
            }
            .navigationTitle("Đã chơi")
        }
    }
}

struct FinishedDetail: View {
    let game: Game

    var body: some View {
        List {
            Section("Xếp hạng") {
                ForEach(Array(game.ranking.enumerated()), id: \.offset) { i, r in
                    HStack {
                        Text("\(i + 1). \(r.name)")
                        Spacer()
                        Text(verbatim: String(r.total)).monospacedDigit().fontWeight(.semibold)
                    }
                }
            }
            Section("Các lượt") {
                ForEach(Array(game.rounds.enumerated()), id: \.offset) { i, r in
                    VStack(alignment: .leading) {
                        Text("Lượt \(i + 1)").font(.caption).foregroundStyle(.secondary)
                        Text(game.players.indices.map { "\(game.players[$0]) \(signed(r.indices.contains($0) ? r[$0] : 0))" }.joined(separator: "   "))
                            .font(.subheadline)
                    }
                }
            }
        }
        .navigationTitle(game.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
