import SwiftUI

struct EventEditor: View {
    @EnvironmentObject private var store: EventStore
    @Environment(\.dismiss) private var dismiss
    @State var event: DayEvent
    let isNew: Bool

    private let emojis = ["🎉", "🎂", "🧧", "✈️", "📚", "💍", "🏃", "🎓", "🏖️", "❤️", "🎄", "⚽️"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Sự kiện") {
                    TextField("Tên (vd: Sinh nhật Lan)", text: $event.title)
                    DatePicker("Ngày", selection: $event.date, displayedComponents: .date)
                }
                Section("Biểu tượng") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 10) {
                        ForEach(emojis, id: \.self) { e in
                            Text(e).font(.system(size: 30))
                                .frame(width: 44, height: 44)
                                .background(event.emoji == e ? Color.accentColor.opacity(0.25) : .clear, in: Circle())
                                .onTapGesture { event.emoji = e }
                        }
                    }
                    .padding(.vertical, 4)
                }
                Section {
                    Toggle("Ghim lên đầu danh sách", isOn: $event.pinned)
                }
                if !isNew {
                    Section {
                        Button("Xoá sự kiện", role: .destructive) { store.delete(event); dismiss() }
                    }
                }
            }
            .navigationTitle(isNew ? "Thêm sự kiện" : "Sửa sự kiện")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Huỷ") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        event.title = event.title.trimmingCharacters(in: .whitespaces)
                        store.upsert(event)
                        dismiss()
                    }
                    .disabled(event.title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
