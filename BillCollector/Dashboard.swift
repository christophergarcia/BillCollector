import SwiftUI

private enum BillFilter: String, CaseIterable {
    case all = "All bills", upcoming = "Upcoming", overdue = "Overdue"

    func includes(_ bill: Bill, today: BillDay) -> Bool {
        switch self {
        case .all: true
        case .upcoming: bill.due >= today
        case .overdue: bill.due < today
        }
    }
}

private enum DashboardSheet: Identifiable {
    case add, edit(Bill), guide

    var id: String {
        switch self {
        case .add: "add"
        case .edit(let bill): bill.id.uuidString
        case .guide: "guide"
        }
    }
}

struct Dashboard: View {
    let store: BillStore
    @State private var sheet: DashboardSheet?
    @State private var filter = BillFilter.all
    @State private var pendingDelete: Bill?
    @State private var failure: String?
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        ZStack {
            LedgerBackground()
            if store.isLoaded {
                TimelineView(.everyMinute) { context in
                    ledger(now: context.date)
                }
            } else if let failure {
                ContentUnavailableView {
                    Label("Couldn’t open your bills", systemImage: "tray")
                } description: {
                    Text(failure)
                } actions: {
                    Button("Try again", action: load).buttonStyle(.glass)
                }
            } else {
                ProgressView("Opening bills")
            }
        }
        .foregroundStyle(Palette.ink)
        .tint(Palette.violet)
        .task { load() }
        .sheet(item: $sheet) { route in
            switch route {
            case .add:
                BillEditor(bill: nil, currency: BillCurrency(locale)) { bill in
                    try store.save(bill)
                    filter = .all
                }
            case .edit(let bill):
                BillEditor(bill: bill, currency: BillCurrency(locale), onSave: store.save)
            case .guide:
                BillGuide()
            }
        }
        .alert("Couldn’t update your bills", isPresented: Binding(
            get: { store.isLoaded && failure != nil }, set: { if !$0 { failure = nil } }
        )) { Button("OK") {} } message: { Text(failure ?? "") }
        .confirmationDialog("Delete this bill?", isPresented: Binding(
            get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }
        ), titleVisibility: .visible, presenting: pendingDelete) { bill in
            Button("Delete bill", role: .destructive) { change { try store.delete(bill.id) } }
            Button("Cancel", role: .cancel) {}
        } message: { bill in Text("Remove \(bill.name) from your schedule?") }
    }

    private func load() {
        failure = nil
        change { try store.load() }
    }

    private func change(_ action: () throws -> Void) {
        do { try action() } catch { failure = error.localizedDescription }
    }

    private func ledger(now: Date) -> some View {
        let today = BillDay(now)
        let overdueCount = store.bills.filter { $0.due < today }.count
        let visible = store.bills.filter { filter.includes($0, today: today) }
        return List {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    EnvelopeMark()
                        .padding(3).frame(width: 34, height: 34)
                        .background(Color(red: 0.14, green: 0.12, blue: 0.26).gradient, in: .rect(cornerRadius: 10))
                    Text("Bill Collector").font(.headline.weight(.semibold))
                    Spacer()
                    if sizeClass == .regular { addButton }
                    Button { sheet = .guide } label: {
                        Image(systemName: "questionmark").font(.body.weight(.semibold))
                            .frame(width: 32, height: 34)
                    }
                    .buttonStyle(.glass).buttonBorderShape(.circle)
                    .accessibilityLabel("Bill guide")
                }
                .padding(.bottom, 24)

                Text(now.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                    .modifier(LabelCaps()).foregroundStyle(Palette.violet)
                Text("Overview")
                    .font(.system(.largeTitle, design: .serif, weight: .medium))
                    .fontWidth(.expanded).accessibilityAddTraits(.isHeader)
                    .padding(.top, 3).padding(.bottom, 16)

                BalanceCard(total: store.total, nextBill: store.bills.first, currency: BillCurrency(locale))
                GlassEffectContainer(spacing: 7) {
                    let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
                    layout {
                        metric(.upcoming, count: store.bills.count - overdueCount, symbol: "calendar", color: Palette.teal)
                        metric(.overdue, count: overdueCount, symbol: "clock.badge.exclamationmark", color: Palette.coral)
                    }
                }
                .padding(.top, 12)

                HStack(alignment: .center) {
                    Text("Bill schedule")
                        .font(.system(.title2, design: .serif, weight: .medium))
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Menu {
                        Picker("Show bills", selection: $filter) {
                            ForEach(BillFilter.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Text(filter.rawValue)
                            Image(systemName: "chevron.down").font(.caption2.bold())
                        }
                        .font(.subheadline.weight(.medium)).foregroundStyle(Palette.muted)
                        .frame(minHeight: 44)
                    }
                    .accessibilityLabel("Filter schedule, \(filter.rawValue)")
                }
                .padding(.top, 18)
            }
            .ledgerRow()

            if visible.isEmpty {
                emptySchedule
                    .padding(.vertical, 4)
                    .ledgerRow()
            } else {
                ForEach(visible) { bill in
                    BillRow(bill: bill, today: today, currency: BillCurrency(locale),
                            edit: { sheet = .edit(bill) },
                            pay: { pay(bill) }, toggleEstimate: { toggleEstimate(bill) },
                            delete: { pendingDelete = bill })
                        .ledgerRow()
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, 0)
        .frame(maxWidth: 720)
        .safeAreaBar(edge: .bottom) {
            if sizeClass != .regular {
                addButton
                    .padding(.vertical, 9)
                    .frame(maxWidth: .infinity)
                    .background {
                        Rectangle().fill(.regularMaterial)
                            .mask(LinearGradient(stops: [.init(color: .clear, location: 0),
                                                         .init(color: .black, location: 0.22)],
                                                 startPoint: .top, endPoint: .bottom))
                            .ignoresSafeArea(edges: .bottom)
                    }
            }
        }
    }

    private var addButton: some View {
        Button { sheet = .add } label: {
            Label("Add bill", systemImage: "plus")
                .font(.headline).foregroundStyle(.white).padding(.horizontal, 22).padding(.vertical, 7)
        }
        .buttonStyle(.glassProminent)
        .tint(Color(red: 0.37, green: 0.28, blue: 0.68))
        .accessibilityIdentifier("addBill")
    }

    private func metric(_ scope: BillFilter, count: Int, symbol: String, color: Color) -> some View {
        Button {
            filter = filter == scope ? .all : scope
        } label: {
            HStack(spacing: 9) {
                Image(systemName: symbol)
                    .font(.body.weight(.medium)).foregroundStyle(color)
                    .frame(width: 32, height: 32).background(color.opacity(0.10), in: .circle)
                VStack(alignment: .leading, spacing: 1) {
                    Text(count, format: .number).font(.title3.bold()).monospacedDigit()
                    Text(scope.rawValue).font(.caption).foregroundStyle(Palette.muted)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12).padding(.vertical, 11)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.tint(color.opacity(filter == scope ? 0.18 : 0.035)).interactive(), in: .rect(cornerRadius: 19))
        .overlay { RoundedRectangle(cornerRadius: 19).stroke(filter == scope ? color : .clear, lineWidth: 1.5) }
        .accessibilityLabel("\(scope.rawValue), \(count) bills")
        .accessibilityAddTraits(filter == scope ? .isSelected : [])
    }

    private var emptySchedule: some View {
        VStack(spacing: 7) {
            ReceiptIllustration().padding(.bottom, 6)
            Text(filter == .all ? "Your schedule is clear" : "No \(filter.rawValue.lowercased()) bills")
                .font(.headline)
            Text(filter == .all ? "Add your first bill to start your schedule." : "See the rest of your schedule in All bills.")
                .font(.subheadline).foregroundStyle(Palette.muted).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(.horizontal, 18).padding(.vertical, 20)
        .background(Palette.panel.opacity(0.80), in: .rect(cornerRadius: 22))
        .overlay { RoundedRectangle(cornerRadius: 22).stroke(Palette.rule, lineWidth: 1) }
    }

    private func pay(_ bill: Bill) {
        var next = bill
        next.markPaid()
        change { try store.save(next) }
    }

    private func toggleEstimate(_ bill: Bill) {
        var updated = bill
        updated.isEstimate.toggle()
        change { try store.save(updated) }
    }
}

private extension View {
    func ledgerRow() -> some View {
        listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
            .listRowSeparator(.hidden).listRowBackground(Color.clear)
    }
}

private struct BalanceCard: View {
    let total: Decimal
    let nextBill: Bill?
    let currency: BillCurrency
    @Environment(\.horizontalSizeClass) private var sizeClass
    @ScaledMetric(relativeTo: .largeTitle) private var amountSize = 48.0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Label("Total due", systemImage: "circle.dotted.circle")
                .modifier(LabelCaps()).foregroundStyle(Color(white: 0.9))
            Text(currency.display(total))
                .font(.system(size: amountSize, weight: .medium, design: .rounded))
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.32)
                .contentTransition(.numericText()).padding(.top, 4)
            Spacer(minLength: 23)
            Rectangle().fill(.white.opacity(0.27)).frame(height: 1)
            ViewThatFits(in: .horizontal) {
                HStack { footerLabel; Spacer(minLength: 8); footerValue }
                VStack(alignment: .leading, spacing: 4) { footerLabel; footerValue }
            }
            .padding(.top, 11)
        }
        .padding(20).frame(maxWidth: .infinity, minHeight: sizeClass == .regular ? 238 : 181, alignment: .leading)
        .foregroundStyle(.white)
        .background {
            Color.black
                .overlay { Image("BalanceArtwork").resizable().scaledToFill() }
                .clipped()
                .overlay {
                    LinearGradient(stops: [.init(color: .black.opacity(0.30), location: 0),
                                           .init(color: .black.opacity(0.54), location: 0.58),
                                           .init(color: .clear, location: 0.92)],
                                   startPoint: .leading, endPoint: .trailing)
                }
                .overlay {
                    LinearGradient(stops: [.init(color: .clear, location: 0.52), .init(color: .black.opacity(0.76), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                }
        }
        .clipShape(.rect(cornerRadius: 24))
        .overlay { RoundedRectangle(cornerRadius: 24).stroke(.white.opacity(0.20), lineWidth: 1) }
        .shadow(color: .indigo.opacity(0.18), radius: 10, y: 5)
        .accessibilityElement(children: .combine)
    }

    private var footerLabel: some View {
        Label("Next due", systemImage: "calendar").font(.caption.weight(.semibold))
    }

    private var footerValue: some View {
        Text(nextBill.map { "\($0.name) · \($0.due.date.formatted(.dateTime.month(.abbreviated).day()))" } ?? "No bills scheduled")
            .font(.caption.weight(.medium)).lineLimit(2)
    }
}
