import Foundation

/// A due date is a civil day. Traveling between time zones must not move a bill.
struct BillDay: Codable, Equatable, Comparable {
    let year: Int
    let month: Int
    let day: Int

    private static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }

    init(_ date: Date) {
        let parts = Self.calendar.dateComponents([.year, .month, .day], from: date)
        year = parts.year!
        month = parts.month!
        day = parts.day!
    }

    // Calendar.date(from:) normalizes impossible dates instead of reporting corruption.
    var isValid: Bool {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return DateComponents(year: year, month: month, day: day).isValidDate(in: calendar)
    }

    var date: Date {
        Self.calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    var nextMonth: BillDay {
        BillDay(Self.calendar.date(byAdding: .month, value: 1, to: date)!)
    }

    static func < (lhs: Self, rhs: Self) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }
}

struct Bill: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var amount: Decimal
    var due: BillDay
    var isEstimate: Bool

    mutating func markPaid() {
        due = due.nextMonth
        isEstimate = true
    }

    static func dueOrder(_ lhs: Bill, _ rhs: Bill) -> Bool {
        if lhs.due != rhs.due { return lhs.due < rhs.due }
        let order = lhs.name.localizedCaseInsensitiveCompare(rhs.name)
        return order == .orderedSame ? lhs.id.uuidString < rhs.id.uuidString : order == .orderedAscending
    }
}

enum BillFilter: String, CaseIterable {
    case all = "All bills", upcoming = "Upcoming", overdue = "Overdue"

    func includes(_ bill: Bill, today: BillDay) -> Bool {
        switch self {
        case .all: true
        case .upcoming: bill.due >= today
        case .overdue: bill.due < today
        }
    }
}

extension Bill {
    static func simulatorSamples(relativeTo now: Date = .now) -> [Bill] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        let today = BillDay(now).date
        let offset: (Int) -> BillDay = { days in
            BillDay(calendar.date(byAdding: .day, value: days, to: today)!)
        }
        let nextMonth = calendar.date(byAdding: .month, value: 1, to: today)!
        let firstOfNextMonth = BillDay(calendar.date(from: DateComponents(
            year: calendar.component(.year, from: nextMonth),
            month: calendar.component(.month, from: nextMonth),
            day: 1,
            hour: 12
        ))!)
        return [
            Bill(name: "Electricity", amount: Decimal(string: "78.40")!, due: offset(-3), isEstimate: true),
            Bill(name: "Internet", amount: Decimal(string: "59.99")!, due: offset(1), isEstimate: false),
            Bill(name: "Car insurance", amount: Decimal(string: "124.00")!, due: offset(7), isEstimate: false),
            Bill(name: "Rent", amount: Decimal(string: "1450.00")!, due: firstOfNextMonth, isEstimate: false),
        ]
    }
}

struct BillCurrency {
    let locale: Locale

    init(_ locale: Locale = .autoupdatingCurrent) { self.locale = locale }

    var code: String { locale.currency?.identifier ?? "USD" }

    func display(_ amount: Decimal) -> String {
        amount.formatted(.currency(code: code).locale(locale))
    }

    func input(_ amount: Decimal) -> String {
        amount.formatted(.number.locale(locale).grouping(.never).precision(.fractionLength(0...38)))
    }

    func parse(_ input: String) -> Decimal? {
        let separator = locale.decimalSeparator ?? "."
        let parts = input.trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: separator)
        let digits = parts.joined()
        guard parts.count <= 2, !digits.isEmpty, digits.count <= 38,
              digits.allSatisfy({ $0.isWholeNumber && $0.wholeNumberValue! < 10 }) else { return nil }
        let currency = NumberFormatter()
        currency.locale = locale
        currency.numberStyle = .currency
        currency.currencyCode = code
        guard parts.count == 1 || parts[1].count <= currency.maximumFractionDigits else { return nil }

        let normalized = parts.map { $0.map { String($0.wholeNumberValue!) }.joined() }.joined(separator: ".")
        return Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX"))
    }
}
