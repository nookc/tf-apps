import SwiftUI

struct Person: Identifiable, Equatable {
    var id = UUID()
    var name: String
    var amount: Double
}

struct ItemSplitView: View {
    @EnvironmentObject private var store: HistoryStore

    @State private var people: [Person] = Launch.shot == "items"
        ? [Person(name: "Lan", amount: 65_000), Person(name: "Minh", amount: 45_000), Person(name: "Hà", amount: 45_000)]
        : [Person(name: "Người 1", amount: 0), Person(name: "Người 2", amount: 0)]
    @State private var shared: Double = Launch.shot == "items" ? 30_000 : 0
    @State private var splitSharedByOrder = false
    @State private var title = ""
    @State private var saved = false

    private var subtotal: Double { people.reduce(0) { $0 + $1.amount } }

    private func pay(_ p: Person) -> Double {
        guard !people.isEmpty else { return 0 }
        if splitSharedByOrder && subtotal > 0 {
            return p.amount + shared * p.amount / subtotal
        }
        return p.amount + shared / Double(people.count)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach($people) { $p in
                        VStack(alignment: .leading, spacing: 6) {
                            TextField("Tên", text: $p.name).font(.headline)
                            MoneyField(title: "Món đã gọi", value: $p.amount)
                        }
                        .padding(.vertical, 4)
                    }
                    .onDelete { people.remove(atOffsets: $0) }
                    Button {
                        people.append(Person(name: "Người \(people.count + 1)", amount: 0))
                    } label: {
                        Label("Thêm người", systemImage: "person.badge.plus")
                    }
                } header: {
                    Text("Mỗi người gọi gì")
                } footer: {
                    Text("Vuốt sang trái để xoá một người.")
                }
                Section("Phí chung (ship, phí dịch vụ, tip)") {
                    MoneyField(title: "Phí chung", value: $shared)
                    Toggle("Chia phí theo tỉ lệ món", isOn: $splitSharedByOrder)
                }
                Section("Mỗi người trả") {
                    ForEach(people) { p in
                        ResultRow(name: p.name.isEmpty ? "Chưa đặt tên" : p.name, amount: pay(p))
                    }
                    ResultRow(name: "Tổng cộng", amount: subtotal + shared, highlight: true)
                }
                Section {
                    TextField("Tên lần chia (vd: Cà phê sáng)", text: $title)
                    Button {
                        let shares = people.map { SplitRecord.Share(name: $0.name.isEmpty ? "Chưa đặt tên" : $0.name, amount: pay($0)) }
                        store.add(SplitRecord(title: title.isEmpty ? "Chia theo món" : title, total: subtotal + shared, shares: shares))
                        saved = true
                        title = ""
                    } label: {
                        Label("Lưu vào lịch sử", systemImage: "tray.and.arrow.down")
                    }
                    .disabled(subtotal <= 0)
                }
            }
            .hideKeyboardOnTap()
            .navigationTitle("Chia theo món")
            .toolbar { EditButton() }
            .alert("Đã lưu vào lịch sử", isPresented: $saved) { Button("OK", role: .cancel) {} }
        }
    }
}
