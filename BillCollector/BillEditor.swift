import SwiftUI

struct BillEditor: View {
    let bill: Bill?
    let onSave: (Bill) throws -> Void
    private let currency: BillCurrency
    @State private var name: String
    @State private var amount: String
    @State private var due: Date
    @State private var estimate: Bool
    @State private var errorMessage: String?
    @FocusState private var focused: Field?
    @Environment(\.dismiss) private var dismiss

    private enum Field { case name, amount }

    init(bill: Bill?, currency: BillCurrency = BillCurrency(), onSave: @escaping (Bill) throws -> Void) {
        self.bill = bill
        self.currency = currency
        self.onSave = onSave
        _name = State(initialValue: bill?.name ?? "")
        _amount = State(initialValue: bill.map { currency.input($0.amount) } ?? "")
        let nextMonth = Calendar.current.dateInterval(of: .month, for: .now)?.end ?? .now
        _due = State(initialValue: bill?.due.date ?? nextMonth)
        _estimate = State(initialValue: bill?.isEstimate ?? false)
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var value: Decimal? { currency.parse(amount) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent {
                        TextField("e.g. Electricity", text: $name)
                            .multilineTextAlignment(.trailing).textInputAutocapitalization(.words)
                            .focused($focused, equals: .name).submitLabel(.next)
                            .onSubmit { focused = .amount }
                    } label: { Text("Name") }
                    .accessibilityIdentifier("billName")
                    LabeledContent {
                        TextField(currency.input(0), text: $amount)
                            .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                            .focused($focused, equals: .amount)
                    } label: { Text("Amount (\(currency.code))") }
                    .accessibilityIdentifier("billAmount")
                } header: {
                    Text("Bill details")
                } footer: {
                    if !amount.isEmpty && value == nil {
                        Text("Enter a valid amount, such as \(currency.input(12.50)).")
                            .foregroundStyle(Palette.coral)
                    }
                }
                Section {
                    DatePicker("Due date", selection: $due, displayedComponents: .date)
                    Toggle("Estimated amount", isOn: $estimate)
                        .tint(Palette.green)
                } footer: {
                    Text("Mark an amount as estimated until your statement arrives.")
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background { LedgerBackground() }
            .navigationTitle(bill == nil ? "New bill" : "Edit bill")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(trimmedName.isEmpty || value == nil)
                        .accessibilityIdentifier("saveBill")
                }
            }
        }
        .tint(Palette.blue)
        .alert("Couldn’t save the bill", isPresented: Binding(
            get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } }
        )) { Button("OK") {} } message: { Text(errorMessage ?? "") }
    }

    private func save() {
        guard let value, !trimmedName.isEmpty else { return }
        do {
            try onSave(Bill(id: bill?.id ?? UUID(), name: trimmedName, amount: value,
                            due: BillDay(due), isEstimate: estimate))
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct BillGuide: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 25) {
                    guideRow("calendar", "Build your schedule", "Add a bill with its amount and due date. Your schedule puts the earliest due date first.")
                    guideRow("checkmark.circle", "Roll a bill forward", "Choose Mark paid from a bill’s menu, or swipe right. Its due date moves forward one month and its amount becomes an estimate.")
                    guideRow("pencil", "Confirm an estimate", "When the statement arrives, edit the bill or choose Confirm amount from its menu.")
                }
                .padding(24).frame(maxWidth: 550, alignment: .leading)
            }
            .background { LedgerBackground() }
            .navigationTitle("Bill guide")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .tint(Palette.blue)
    }

    private func guideRow(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol).frame(width: 38, height: 38).foregroundStyle(Palette.blue)
                .glassEffect(.regular, in: .circle)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(detail).font(.body).foregroundStyle(Palette.muted)
            }
        }
    }
}
