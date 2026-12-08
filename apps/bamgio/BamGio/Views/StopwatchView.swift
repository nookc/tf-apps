import SwiftUI

struct StopwatchView: View {
    @EnvironmentObject private var store: TimerStore
    @State private var tick = Date()
    private let timer = Timer.publish(every: 0.03, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Spacer(minLength: 8)
                // TimelineView vẽ lại số liên tục khi đang chạy (trước đây số chỉ đổi khi bấm nút)
                TimelineView(.periodic(from: .now, by: store.swRunning ? 0.03 : 3600)) { _ in
                    Text(Fmt.stopwatch(store.swElapsed))
                        .font(.system(size: 76, weight: .thin, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.5)
                        .padding(.horizontal, 24)
                }

                HStack(spacing: 20) {
                    Button {
                        if store.swRunning || store.swElapsed > 0 { store.swLap() }
                    } label: {
                        CircleLabel(text: "Lap", tint: .gray)
                    }
                    .disabled(store.swElapsed == 0 && !store.swRunning)

                    Button { store.swStartPause() } label: {
                        CircleLabel(text: store.swRunning ? "Dừng" : "Bắt đầu",
                                    tint: store.swRunning ? .red : .green)
                    }
                }

                if !store.swRunning && store.swElapsed > 0 {
                    Button { store.swReset() } label: {
                        Label("Đặt lại", systemImage: "arrow.counterclockwise")
                            .font(.subheadline)
                    }
                    .foregroundStyle(.secondary)
                }

                lapsList
            }
            .onReceive(timer) { tick = $0 }
            .navigationTitle("Bấm giờ")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var lapsList: some View {
        Group {
            if store.swLaps.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "list.bullet")
                        .font(.title2).foregroundStyle(.tertiary)
                    Text("Bấm Lap khi đang chạy để ghi lại từng vòng.")
                        .font(.footnote).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.vertical, 24)
                Spacer()
            } else {
                let best = store.swLaps.min() ?? 0
                let worst = store.swLaps.max() ?? 0
                List {
                    ForEach(Array(store.swLaps.enumerated()), id: \.offset) { i, lap in
                        let number = store.swLaps.count - i
                        HStack {
                            Text("Lap \(number)").monospacedDigit().foregroundStyle(.secondary)
                            Spacer()
                            Text(Fmt.lap(lap))
                                .monospacedDigit()
                                .foregroundStyle(color(for: lap, best: best, worst: worst))
                        }
                    }
                }
                .listStyle(.plain)
            }
        }
    }

    private func color(for lap: TimeInterval, best: TimeInterval, worst: TimeInterval) -> Color {
        if store.swLaps.count < 2 { return .primary }
        if lap == best { return .green }
        if lap == worst { return .red }
        return .primary
    }
}

struct CircleLabel: View {
    let text: String
    let tint: Color

    var body: some View {
        Text(text)
            .font(.headline)
            .frame(width: 88, height: 88)
            .background(tint.opacity(0.18), in: Circle())
            .overlay(Circle().stroke(tint.opacity(0.45), lineWidth: 2))
            .foregroundStyle(tint)
    }
}
