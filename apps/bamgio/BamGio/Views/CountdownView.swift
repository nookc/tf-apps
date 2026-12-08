import SwiftUI

struct CountdownView: View {
    @EnvironmentObject private var store: TimerStore
    @State private var tick = Date()
    @State private var h: Int = 0
    @State private var m: Int = 5
    @State private var s: Int = 0
    @State private var flash = false
    @State private var lastDoneSignal: Date? = nil
    private let timer = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()

    private let presets: [(name: String, sec: TimeInterval)] = [
        ("1’", 60), ("3’", 180), ("5’", 300), ("10’", 600), ("25’", 1500),
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Spacer(minLength: 8)

                if store.cdRunning || store.cdRemaining != store.cdTotal {
                    // TimelineView vẽ lại số liên tục khi đang đếm (trước đây số đứng yên tới khi bấm nút)
                    TimelineView(.periodic(from: .now, by: store.cdRunning ? 0.1 : 3600)) { _ in
                        Text(Fmt.countdown(store.cdRemaining))
                            .font(.system(size: 76, weight: .thin, design: .rounded))
                            .monospacedDigit()
                            .lineLimit(1).minimumScaleFactor(0.5)
                            .foregroundStyle(flash ? Color.red : .primary)
                            .padding(.horizontal, 24)
                    }
                } else {
                    pickers
                }

                HStack(spacing: 10) {
                    ForEach(presets, id: \.name) { p in
                        Button {
                            store.cdSetTotal(p.sec)
                            syncSliders(from: p.sec)
                        } label: {
                            Text(p.name)
                                .font(.subheadline.bold())
                                .frame(minWidth: 48, minHeight: 36)
                                .background(.secondary.opacity(0.12), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }

                HStack(spacing: 20) {
                    Button { store.cdReset(); flash = false } label: {
                        CircleLabel(text: "Đặt lại", tint: .gray)
                    }
                    .disabled(store.cdRemaining == store.cdTotal && !store.cdRunning)

                    Button {
                        if !store.cdRunning && store.cdRemaining == store.cdTotal {
                            let secs = TimeInterval(h * 3600 + m * 60 + s)
                            if secs > 0 { store.cdSetTotal(secs) }
                        }
                        store.cdStartPause()
                    } label: {
                        CircleLabel(text: store.cdRunning ? "Dừng" : "Bắt đầu",
                                    tint: store.cdRunning ? .red : .green)
                    }
                    .disabled(!store.cdRunning && (h + m + s) == 0 && store.cdRemaining == 0)
                }

                Spacer()
            }
            .onReceive(timer) { _ in
                tick = Date()
                store.checkCountdownDone()
                // Chỉ bật flash một lần cho mỗi lần hết giờ (so với mốc cdDoneAt).
                if let d = store.cdDoneAt, d != lastDoneSignal {
                    lastDoneSignal = d
                    withAnimation(.easeInOut(duration: 0.3).repeatCount(6, autoreverses: true)) {
                        flash.toggle()
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.1) {
                        flash = false
                        store.cdDoneAt = nil
                    }
                }
            }
            .onAppear { syncSliders(from: store.cdTotal) }
            .navigationTitle("Hẹn giờ")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var pickers: some View {
        HStack(spacing: 0) {
            wheelPicker(value: $h, range: 0..<24, unit: "giờ")
            wheelPicker(value: $m, range: 0..<60, unit: "phút")
            wheelPicker(value: $s, range: 0..<60, unit: "giây")
        }
        .frame(height: 160)
        .padding(.horizontal, 12)
    }

    private func wheelPicker(value: Binding<Int>, range: Range<Int>, unit: String) -> some View {
        VStack(spacing: 2) {
            Picker(unit, selection: value) {
                ForEach(range, id: \.self) { Text("\($0)").tag($0) }
            }
            .pickerStyle(.wheel)
            .frame(maxWidth: .infinity)
            Text(unit).font(.caption2).foregroundStyle(.secondary)
        }
    }

    private func syncSliders(from secs: TimeInterval) {
        let total = Int(secs)
        h = total / 3600
        m = (total % 3600) / 60
        s = total % 60
    }
}
