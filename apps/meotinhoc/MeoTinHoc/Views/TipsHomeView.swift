import SwiftUI

struct TipsHomeView: View {
    @EnvironmentObject private var store: Store
    @Binding var path: NavigationPath
    @State private var query = ""

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    home
                } else {
                    results
                }
            }
            .navigationTitle("Mẹo Tin Học")
            .searchable(text: $query, prompt: "Tìm mẹo, vd: chụp màn hình")
            .navigationDestination(for: Tip.self) { TipDetailView(tip: $0) }
            .navigationDestination(for: Category.self) { CategoryView(category: $0) }
        }
    }

    private var home: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                NavigationLink(value: store.tipOfTheDay) {
                    TodayCard(tip: store.tipOfTheDay)
                }
                .buttonStyle(.plain)

                Text("Chủ đề")
                    .font(.title3.bold())
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(Content.categories) { c in
                        NavigationLink(value: c) { CategoryTile(category: c) }
                            .buttonStyle(.plain)
                    }
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
    }

    private var results: some View {
        let found = Search.tips(query)
        return List {
            if found.isEmpty {
                Text("Không có mẹo nào khớp \"\(query)\". Thử từ khác, vd \"wifi\", \"excel\", \"mật khẩu\".")
                    .foregroundStyle(.secondary)
            }
            ForEach(found) { t in
                NavigationLink(value: t) { TipRow(tip: t, showCategory: true) }
            }
        }
    }
}

struct TodayCard: View {
    let tip: Tip
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Mẹo hôm nay", systemImage: "sparkles")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white.opacity(0.9))
            Text(tip.title)
                .font(.title2.bold())
                .foregroundStyle(.white)
                .multilineTextAlignment(.leading)
            Text(tip.summary)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.9))
                .multilineTextAlignment(.leading)
            HStack {
                Text(Content.category(tip.category)?.name ?? "")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(.white.opacity(0.2), in: Capsule())
                Spacer()
                Image(systemName: "chevron.right")
            }
            .foregroundStyle(.white)
            .padding(.top, 4)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [Color(red: 0.05, green: 0.47, blue: 0.64), Color(red: 0.03, green: 0.30, blue: 0.46)],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

struct CategoryTile: View {
    let category: Category
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: category.icon)
                .font(.title2)
                .foregroundStyle(Color.accentColor)
                .frame(width: 44, height: 44)
                .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            Text(category.name)
                .font(.headline)
            Text("\(Content.tips.filter { $0.category == category.id }.count) mẹo")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct TipRow: View {
    let tip: Tip
    var showCategory = false
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(tip.title).font(.body.weight(.medium))
            Text(showCategory ? "\(Content.category(tip.category)?.name ?? "") · \(tip.summary)" : tip.summary)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(.vertical, 2)
    }
}

struct CategoryView: View {
    let category: Category
    var body: some View {
        List {
            Section {
                ForEach(Content.tips.filter { $0.category == category.id }) { t in
                    NavigationLink(value: t) { TipRow(tip: t) }
                }
            } footer: {
                Text(category.blurb)
            }
        }
        .navigationTitle(category.name)
    }
}
