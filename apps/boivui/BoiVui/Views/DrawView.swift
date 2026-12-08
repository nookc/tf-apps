import SwiftUI

struct DrawView: View {
    @EnvironmentObject private var store: FortuneStore
    @State private var drawn: Fortune? = nil
    @State private var shaking = false
    @State private var shakeOffset: CGFloat = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer()

                Button {
                    draw()
                } label: {
                    Image(systemName: "wand.and.stars")
                        .font(.system(size: 110, weight: .thin))
                        .foregroundStyle(Color.accentColor)
                        .padding(28)
                        .background(Color.accentColor.opacity(0.12), in: Circle())
                        .overlay(Circle().stroke(Color.accentColor.opacity(0.3), lineWidth: 2))
                        .offset(x: shakeOffset)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Lắc ống thẻ")

                Text(shaking ? "Đang lắc…" : (drawn == nil ? "Chạm vào ống thẻ để rút một thẻ" : "Rút lại một thẻ khác?"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                if let f = drawn {
                    FortuneCard(fortune: f, tag: "Thẻ của bạn", tagColor: .purple)
                        .padding(.horizontal, 20)
                        .transition(.opacity.combined(with: .scale(scale: 0.95)))
                }

                Spacer()

                Text("Chỉ dành cho giải trí.")
                    .font(.caption2).foregroundStyle(.tertiary)
            }
            .navigationTitle("Bốc quẻ")
            .navigationBarTitleDisplayMode(.inline)
        }
        .onReceive(NotificationCenter.default.publisher(for: Demo.draw)) { _ in draw() }
    }

    private func draw() {
        guard !shaking else { return }
        shaking = true
        withAnimation(.easeInOut(duration: 0.08).repeatCount(8, autoreverses: true)) {
            shakeOffset = 10
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            shakeOffset = 0
            let f = store.drawRandom()
            store.record(f)
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                drawn = f
            }
            shaking = false
        }
    }
}
