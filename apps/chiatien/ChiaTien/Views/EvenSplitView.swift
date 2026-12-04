import SwiftUI

struct EvenSplitView: View {
    @EnvironmentObject private var store: HistoryStore

    @State private var total: Double = Launch.shot == "even" ? 1_240_000 : 0
    @State private var people = Launch.shot == "even" ? 4 : 2
    @State private var tipPercent = Launch.shot == "even" ? 5.0 : 0
    @State private var extra: Double = Launch.shot == "even" ? 30_000 : 0
    @State private var roundStep: Double = 1000
    @State private var title = ""
    @State private var saved = false

    private var grand: Double { total * (1 + tipPercent / 100) + extra }
    private var each: Double { people > 0 ? grand / Double(people) : 0 }
    private var eachRounded: Double { Money.roundUp(each, to: roundStep) }

    var body: some View {
        NavigationStack {
            Form {
                Section("Hóa đơn") {
                    MoneyField(title: "Tổng tiền", value: $total)
                    MoneyField(title: "Phí ship / phụ thu", value: $extra)
                    VStack(alignment: .leading) {
                        HStack {
                            Text("Tiền tip")
                            Spacer()
                            Text("\(Int(tipPercent))%").monospacedDigit().foregroundStyle(.secondary)
                        }
                        Slider(value: $tipPercent, in: 0...30, step: 1)
                    }
                }
                Section("Số người") {
                    Stepper(value: $people, in: 1...50) {
                        HStack {
                            Image(systemName: "person.2.fill").foregroundStyle(Color.accentColor)
                            Text("\(people) người")
                        }
                    }
                    Picker("Làm tròn lên", selection: $roundStep) {
                        Text("Không").tag(0.0)
                        Text("1.000 đ").tag(1000.0)
                        Text("5.000 đ").tag(5000.0)
                        Text("10.000 đ").tag(10000.0)
                    }
                }
                Section("Kết quả") {
                    ResultRow(name: "Tổng phải trả", amount: grand)
                    ResultRow(name: "Mỗi người", amount: eachRounded, highlight: true)
                    if roundStep > 0 && eachRounded * Double(people) > grand + 0.5 {
                        Text("Dư \(Money.text(eachRounded * Double(people) - grand)) sau khi làm tròn")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                Section {
                    TextField("Tên lần chia (vd: Lẩu tối thứ Sáu)", text: $title)
                    Button {
                        let shares = (1...people).map { SplitRecord.Share(name: "Người \($0)", amount: eachRounded) }
                        store.add(SplitRecord(title: title.isEmpty ? "Chia đều" : title, total: grand, shares: shares))
                        saved = true
                        title = ""
                    } label: {
                        Label("Lưu vào lịch sử", systemImage: "tray.and.arrow.down")
                    }
                    .disabled(total <= 0)
                    ShareLink(item: summary) {
                        Label("Gửi kết quả cho nhóm", systemImage: "square.and.arrow.up")
                    }
                    .disabled(total <= 0)
                }
            }
            .hideKeyboardOnTap()
            .navigationTitle("Chia đều")
            .alert("Đã lưu vào lịch sử", isPresented: $saved) { Button("OK", role: .cancel) {} }
        }
    }

    private var summary: String {
        "Tổng \(Money.text(grand)) chia \(people) người: mỗi người \(Money.text(eachRounded))."
    }
}
