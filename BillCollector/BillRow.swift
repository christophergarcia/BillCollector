import SwiftUI

struct BillRow: View {
    let bill: Bill
    let today: BillDay
    let currency: BillCurrency
    let edit: () -> Void
    let pay: () -> Void
    let toggleEstimate: () -> Void
    let delete: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private var overdue: Bool { bill.due < today }

    var body: some View {
        HStack(spacing: 0) {
            Button(action: edit) {
                HStack(spacing: 12) {
                    VStack(spacing: 0) {
                        Text(bill.due.date.formatted(.dateTime.month(.abbreviated)).uppercased())
                            .font(.caption2.weight(.bold)).tracking(0.7)
                        Text(bill.due.date.formatted(.dateTime.day()))
                            .font(.system(.title3, design: .rounded, weight: .semibold))
                    }
                    .foregroundStyle(overdue ? Palette.coral : Palette.violet)
                    .padding(5).frame(minWidth: 48, minHeight: 51)
                    .background((overdue ? Palette.coral : Palette.violet).opacity(0.09), in: .rect(cornerRadius: 12))
                    let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 5)) : AnyLayout(HStackLayout(spacing: 6))
                    layout {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(bill.name).font(.headline).lineLimit(2)
                            Text(status).font(.caption.weight(.medium))
                                .foregroundStyle(overdue ? Palette.coral : Palette.muted)
                        }
                        Spacer(minLength: 0)
                        Text(currency.display(bill.amount)).font(.subheadline.weight(.semibold))
                            .monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(bill.name), \(currency.display(bill.amount)), \(bill.due.date.formatted(date: .long, time: .omitted)), \(status)")
            .accessibilityHint("Edit bill")
            Menu {
                Button("Edit bill", systemImage: "pencil", action: edit)
                Button("Mark paid", systemImage: "checkmark.circle", action: pay)
                Button(bill.isEstimate ? "Confirm amount" : "Mark as estimate", systemImage: "equal.approximately", action: toggleEstimate)
                Divider()
                Button("Delete bill", systemImage: "trash", role: .destructive, action: delete)
            } label: {
                Image(systemName: "ellipsis").frame(width: 38, height: 44).contentShape(.rect)
                    .foregroundStyle(Palette.muted)
            }
            .accessibilityLabel("Actions for \(bill.name)")
        }
        .padding(.leading, 12).padding(.vertical, 10)
        .background(Palette.panel, in: .rect(cornerRadius: 18))
        .overlay { RoundedRectangle(cornerRadius: 18).stroke(Palette.rule, lineWidth: 1).allowsHitTesting(false) }
        .padding(.vertical, 4)
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            Button("Mark paid", systemImage: "checkmark", action: pay).tint(Palette.teal)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button("Delete", systemImage: "trash", action: delete).tint(.red)
            Button(bill.isEstimate ? "Confirm" : "Estimate", systemImage: "pencil", action: toggleEstimate).tint(Palette.violet)
        }
    }

    private var status: String {
        let due = overdue ? "Overdue" : bill.due == today ? "Due today" : "Upcoming"
        return bill.isEstimate ? "\(due) · Estimate" : due
    }
}
