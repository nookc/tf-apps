import SwiftUI

/// Ô nhập số tiền, tự thêm dấu chấm ngăn nghìn
struct MoneyField: View {
    let title: String
    @Binding var value: Double

    @State private var text = ""

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            TextField("0", text: $text)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 160)
                .onChange(of: text) { new in
                    let v = Money.parse(new)
                    value = v
                    let shown = v == 0 ? "" : String(Money.text(v).dropLast(2))
                    if shown != new { text = shown }
                }
            Text("đ").foregroundStyle(.secondary)
        }
        .onAppear { text = value == 0 ? "" : String(Money.text(value).dropLast(2)) }
    }
}

struct ResultRow: View {
    let name: String
    let amount: Double
    var highlight = false

    var body: some View {
        HStack {
            Text(name)
            Spacer()
            Text(Money.text(amount))
                .font(highlight ? .title2.weight(.bold) : .body.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(highlight ? Color.accentColor : .primary)
        }
    }
}

extension View {
    func hideKeyboardOnTap() -> some View {
        self.scrollDismissesKeyboard(.interactively)
    }
}
