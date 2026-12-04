import SwiftUI

struct CurrentGameView: View {
    @EnvironmentObject private var store: GameStore

    var body: some View {
        NavigationStack {
            if let g = store.current {
                ScoreBoard(game: g)
            } else {
                NewGameForm()
            }
        }
    }
}

struct NewGameForm: View {
    @EnvironmentObject private var store: GameStore
    @State private var title = ""
    @State private var players: [String] = Launch.shot == "setup" ? ["An", "Bình", "Chi", "Dũng"] : ["", ""]
    @State private var lowWins = false

    private var names: [String] {
        players.enumerated().map { $1.trimmingCharacters(in: .whitespaces).isEmpty ? "Người \($0 + 1)" : $1 }
    }

    var body: some View {
        Form {
            Section("Trò chơi") {
                TextField("Tên ván (vd: Tiến lên, Uno, Cờ tỷ phú)", text: $title)
                Picker("Ai thắng", selection: $lowWins) {
                    Text("Điểm cao nhất").tag(false)
                    Text("Điểm thấp nhất").tag(true)
                }
            }
            Section {
                ForEach(players.indices, id: \.self) { i in
                    HStack {
                        Image(systemName: "person.circle.fill").foregroundStyle(Color.accentColor)
                        TextField("Người \(i + 1)", text: $players[i])
                    }
                }
                .onDelete { o in if players.count - o.count >= 2 { players.remove(atOffsets: o) } }
                if players.count < 10 {
                    Button { players.append("") } label: { Label("Thêm người chơi", systemImage: "plus.circle") }
                }
            } header: {
                Text("Người chơi (\(players.count))")
            } footer: {
                Text("Từ 2 đến 10 người. Vuốt sang trái để xoá.")
            }
            Section {
                Button {
                    store.start(title: title.isEmpty ? "Ván mới" : title, players: names, lowWins: lowWins)
                } label: {
                    Label("Bắt đầu ghi điểm", systemImage: "play.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .listRowBackground(Color.clear)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Ván mới")
    }
}

struct ScoreBoard: View {
    @EnvironmentObject private var store: GameStore
    let game: Game

    @State private var adding = false
    @State private var editRound: Int?
    @State private var confirmEnd = false

    var body: some View {
        List {
            Section {
                ForEach(Array(game.ranking.enumerated()), id: \.offset) { i, r in
                    HStack {
                        Text("\(i + 1)").font(.headline).frame(width: 24)
                            .foregroundStyle(i == 0 ? Color.accentColor : .secondary)
                        Text(r.name).font(i == 0 ? .headline : .body)
                        if i == 0 && !game.rounds.isEmpty { Image(systemName: "crown.fill").foregroundStyle(.yellow) }
                        Spacer()
                        Text(verbatim: String(r.total)).font(.title3.weight(.bold)).monospacedDigit()
                    }
                }
            } header: {
                Text(game.lowWins ? "Bảng xếp hạng · thấp nhất thắng" : "Bảng xếp hạng · cao nhất thắng")
            }
            Section("Các lượt (\(game.rounds.count))") {
                if game.rounds.isEmpty {
                    Text("Bấm \"Thêm lượt\" để ghi điểm lượt đầu tiên.").foregroundStyle(.secondary)
                }
                ForEach(Array(game.rounds.enumerated()).reversed(), id: \.offset) { i, r in
                    Button { editRound = i } label: {
                        HStack(spacing: 6) {
                            Text("Lượt \(i + 1)").font(.subheadline).foregroundStyle(.secondary).frame(width: 64, alignment: .leading)
                            ForEach(game.players.indices, id: \.self) { p in
                                VStack(spacing: 2) {
                                    Text(short(game.players[p])).font(.caption2).foregroundStyle(.secondary)
                                    Text(signed(r.indices.contains(p) ? r[p] : 0)).font(.subheadline.weight(.semibold)).monospacedDigit()
                                }
                                .frame(maxWidth: .infinity)
                            }
                        }
                    }
                    .tint(.primary)
                }
            }
        }
        .navigationTitle(game.title)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("Kết thúc") { confirmEnd = true }
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    Button { store.undoRound() } label: { Label("Bỏ lượt cuối", systemImage: "arrow.uturn.backward") }
                        .disabled(game.rounds.isEmpty)
                    ShareLink(item: summary) { Label("Gửi bảng điểm", systemImage: "square.and.arrow.up") }
                } label: { Image(systemName: "ellipsis.circle") }
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button { adding = true } label: {
                Label("Thêm lượt", systemImage: "plus.circle.fill").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .padding(.horizontal)
            .padding(.bottom, 8)
        }
        .sheet(isPresented: $adding) {
            RoundEditor(players: game.players, initial: Array(repeating: 0, count: game.players.count), title: "Lượt \(game.rounds.count + 1)") {
                store.addRound($0)
            }
        }
        .sheet(item: Binding(get: { editRound.map { RoundRef(id: $0) } }, set: { editRound = $0?.id })) { ref in
            RoundEditor(players: game.players, initial: game.rounds[ref.id], title: "Sửa lượt \(ref.id + 1)") {
                store.update(round: ref.id, scores: $0)
            }
        }
        .confirmationDialog("Kết thúc ván này?", isPresented: $confirmEnd, titleVisibility: .visible) {
            Button("Kết thúc và lưu") { store.finish() }
        } message: {
            Text("Ván sẽ được lưu vào tab Đã chơi.")
        }
    }

    private var summary: String {
        ([game.title] + game.ranking.enumerated().map { "\($0 + 1). \($1.name): \($1.total)" }).joined(separator: "\n")
    }
}

struct RoundRef: Identifiable { let id: Int }

func signed(_ v: Int) -> String { v > 0 ? "+\(v)" : "\(v)" }
func short(_ s: String) -> String { s.count > 6 ? String(s.prefix(5)) + "…" : s }
