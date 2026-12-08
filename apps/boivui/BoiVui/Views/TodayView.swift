import SwiftUI

struct TodayView: View {
    @EnvironmentObject private var store: FortuneStore
    @State private var extra: Fortune? = nil
    @State private var now = Date()
    private let tick = Timer.publish(every: 30, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Text(now.formatted(.dateTime.weekday(.wide).day().month().year().locale(Locale(identifier: "vi"))))
                        .font(.footnote).foregroundStyle(.secondary)
                        .padding(.top, 8)

                    FortuneCard(fortune: store.today(for: now), tag: "Quẻ hôm nay", tagColor: Color.accentColor)

                    if let e = extra {
                        FortuneCard(fortune: e, tag: "Rút thêm", tagColor: .orange)
                            .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    }

                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                            extra = store.drawRandom()
                        }
                    } label: {
                        Label(extra == nil ? "Rút thêm một câu" : "Rút câu khác",
                              systemImage: "arrow.triangle.2.circlepath")
                            .font(.subheadline.bold())
                            .padding(.vertical, 10).padding(.horizontal, 18)
                            .background(Color.accentColor.opacity(0.15), in: Capsule())
                    }

                    Text("Chỉ dành cho giải trí — nội dung được chọn ngẫu nhiên từ danh sách có sẵn.")
                        .font(.caption2).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28).padding(.top, 8)
                }
                .padding(.horizontal, 20)
            }
            .navigationTitle("Hôm nay")
            .navigationBarTitleDisplayMode(.large)
            .onReceive(NotificationCenter.default.publisher(for: Demo.drawExtra)) { _ in
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { extra = store.drawRandom() }
            }
            .onReceive(tick) { _ in
                // Nếu qua ngày mới trong lúc app mở sẵn, Hôm nay tự đổi quẻ.
                if !Calendar.current.isDate(now, inSameDayAs: Date()) {
                    now = Date()
                    extra = nil
                }
            }
        }
    }
}

struct FortuneCard: View {
    let fortune: Fortune
    let tag: String
    let tagColor: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(tag)
                    .font(.caption.bold())
                    .foregroundStyle(tagColor)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(tagColor.opacity(0.12), in: Capsule())
                Spacer()
                Text("\(fortune.id + 1)/\(FortuneStore.count())")
                    .font(.caption2).foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Text(fortune.emoji).font(.system(size: 54))
            Text(fortune.title).font(.title2.bold())
            Text(fortune.body)
                .font(.body)
                .foregroundStyle(.primary.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color(.secondarySystemBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(tagColor.opacity(0.18), lineWidth: 1)
        )
    }
}
