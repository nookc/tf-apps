import SwiftUI

struct ShortcutsView: View {
    @EnvironmentObject private var store: Store
    @State private var query = ""

    private var groups: [String] {
        var seen: [String] = []
        for s in Content.shortcuts where !seen.contains(s.group) { seen.append(s.group) }
        return seen
    }

    private func keys(_ s: Shortcut) -> String? { store.platform == .windows ? s.windows : s.mac }

    private var filtered: [Shortcut] {
        let k = Search.fold(query.trimmingCharacters(in: .whitespaces))
        return Content.shortcuts.filter { s in
            keys(s) != nil && (k.isEmpty || Search.fold(s.action).contains(k) || Search.fold(keys(s) ?? "").contains(k))
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Hệ điều hành", selection: $store.platform) {
                        ForEach(Platform.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
                ForEach(groups, id: \.self) { g in
                    let items = filtered.filter { $0.group == g }
                    if !items.isEmpty {
                        Section(g) {
                            ForEach(items) { s in
                                HStack {
                                    Text(s.action)
                                    Spacer(minLength: 12)
                                    KeyCaps(text: keys(s) ?? "")
                                }
                            }
                        }
                    }
                }
                if filtered.isEmpty {
                    Text("Không có phím tắt nào khớp.").foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Phím tắt")
            .searchable(text: $query, prompt: "Tìm thao tác, vd: dán")
            .animation(.default, value: store.platform)
        }
    }
}

/// "Ctrl + Shift + T" → các nút phím riêng.
struct KeyCaps: View {
    let text: String
    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(text.components(separatedBy: " + ").enumerated()), id: \.offset) { i, k in
                if i > 0 { Text("+").font(.caption).foregroundStyle(.secondary) }
                Text(k)
                    .font(.system(.footnote, design: .rounded).weight(.semibold))
                    .padding(.horizontal, 7).padding(.vertical, 4)
                    .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(Color(.separator)))
                    .shadow(color: .black.opacity(0.08), radius: 0, x: 0, y: 1.5)
            }
        }
        .fixedSize()
        .accessibilityLabel(text)
    }
}
