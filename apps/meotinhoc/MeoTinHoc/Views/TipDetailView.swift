import SwiftUI

struct TipDetailView: View {
    @EnvironmentObject private var store: Store
    let tip: Tip

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let c = Content.category(tip.category) {
                    Label(c.name, systemImage: c.icon)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                }
                Text(tip.title)
                    .font(.largeTitle.bold())
                Text(tip.summary)
                    .font(.title3)
                    .foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 14) {
                    ForEach(Array(tip.steps.enumerated()), id: \.offset) { i, step in
                        HStack(alignment: .top, spacing: 12) {
                            Text(verbatim: "\(i + 1)")
                                .font(.subheadline.bold())
                                .foregroundStyle(.white)
                                .frame(width: 28, height: 28)
                                .background(Color.accentColor, in: Circle())
                            Text(step)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                if let note = tip.note {
                    Label(note, systemImage: "exclamationmark.triangle")
                        .font(.subheadline)
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
            .padding()
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                ShareLink(item: shareText) { Image(systemName: "square.and.arrow.up") }
                Button {
                    withAnimation { store.toggle(tip) }
                } label: {
                    Image(systemName: store.isSaved(tip) ? "bookmark.fill" : "bookmark")
                }
                .accessibilityLabel(store.isSaved(tip) ? "Bỏ lưu" : "Lưu mẹo")
            }
        }
    }

    private var shareText: String {
        var s = tip.title + "\n" + tip.summary + "\n"
        for (i, step) in tip.steps.enumerated() { s += "\(i + 1). \(step)\n" }
        if let n = tip.note { s += "Lưu ý: \(n)\n" }
        return s
    }
}
