import SwiftUI

/// Nhập điểm một lượt: gõ số (có thể âm) hoặc bấm nút -1 / +1
struct RoundEditor: View {
    let players: [String]
    let initial: [Int]
    let title: String
    let onSave: ([Int]) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var texts: [String] = []

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(players.indices, id: \.self) { p in
                        HStack {
                            Text(players[p])
                            Spacer()
                            Button { bump(p, -1) } label: { Image(systemName: "minus.circle") }.buttonStyle(.borderless)
                            TextField("0", text: binding(p))
                                .keyboardType(.numbersAndPunctuation)
                                .multilineTextAlignment(.center)
                                .monospacedDigit()
                                .frame(width: 80)
                            Button { bump(p, 1) } label: { Image(systemName: "plus.circle") }.buttonStyle(.borderless)
                        }
                    }
                } footer: {
                    Text("Gõ số điểm bất kỳ, kể cả số âm (vd -3).")
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Huỷ") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") { onSave(values); dismiss() }
                }
            }
            .onAppear { if texts.isEmpty { texts = initial.map { $0 == 0 ? "" : String($0) } } }
        }
    }

    private var values: [Int] { players.indices.map { texts.indices.contains($0) ? (Int(texts[$0].trimmingCharacters(in: .whitespaces)) ?? 0) : 0 } }

    private func binding(_ p: Int) -> Binding<String> {
        Binding(get: { texts.indices.contains(p) ? texts[p] : "" },
                set: { new in
                    guard texts.indices.contains(p) else { return }
                    var t = new.filter { $0.isNumber || $0 == "-" }
                    if t.dropFirst().contains("-") { t = (t.first == "-" ? "-" : "") + t.filter(\.isNumber) }
                    texts[p] = t
                })
    }

    private func bump(_ p: Int, _ d: Int) {
        guard texts.indices.contains(p) else { return }
        let v = (Int(texts[p]) ?? 0) + d
        texts[p] = v == 0 ? "" : String(v)
    }
}
