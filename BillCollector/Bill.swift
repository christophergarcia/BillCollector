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
