import Foundation
import Testing
@testable import BillCollector

/// SplitMix64 makes each stream independent of test scheduling and system entropy.
private struct Cases {
    private var state: UInt64
    let seed: UInt64

    init(stream: UInt64) throws {
        let text = ProcessInfo.processInfo.environment["BILL_FUZZ_SEED"] ?? "45329"
        seed = try #require(UInt64(text), "BILL_FUZZ_SEED must be an unsigned decimal integer")
        state = seed &+ stream
    }

    mutating func number(_ count: Int) -> Int {
        state &+= 0x9e3779b97f4a7c15
        var value = state
        value = (value ^ (value >> 30)) &* 0xbf58476d1ce4e5b9
        value = (value ^ (value >> 27)) &* 0x94d049bb133111eb
        return Int((value ^ (value >> 31)) % UInt64(count))
    }

    mutating func pick<T>(_ options: [T]) -> T { options[number(options.count)] }

    mutating func bill() -> Bill {
        let year = pick([2000, 2027, 2028, 2100, 2001 + number(199)])
        let month = 1 + number(12)
        let last = monthLength(year, month)
        let day = pick([1, last, 1 + number(last)])
        let date = Calendar(identifier: .gregorian).date(from: DateComponents(
            year: year, month: month, day: day, hour: 12
        ))!
        return Bill(id: id(number(1_000_000)), name: pick(["Gas", "gas", "Rent", "Water"]),
                    amount: Decimal(number(10_000_000)) / 100, due: BillDay(date),
                    isEstimate: number(2) == 1)
    }
}

private func id(_ index: Int) -> UUID {
    UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", index))!
}

private func monthLength(_ year: Int, _ month: Int) -> Int {
    let leap = year.isMultiple(of: 400) || (year.isMultiple(of: 4) && !year.isMultiple(of: 100))
    return [31, leap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][month - 1]
}

private func orderKey(_ bill: Bill) -> (Int, Int, Int, String, String) {
    (bill.due.year, bill.due.month, bill.due.day, bill.name.lowercased(), bill.id.uuidString)
}

@Suite
struct BillFuzzTests {
    @Test func paymentsAndSchedule() throws {
        var cases = try Cases(stream: 0)
        print("80,000 payment and schedule cases, BILL_FUZZ_SEED=\(cases.seed)")
        for index in 0..<80_000 {
            let original = cases.bill()
            var other = cases.bill()
            if cases.number(2) == 0 { other.due = original.due }
            let due = original.due
            let month = due.month % 12 + 1
            let year = due.year + (month == 1 ? 1 : 0)
            let day = min(due.day, monthLength(year, month))
            let overdue = (due.year, due.month, due.day) < (other.due.year, other.due.month, other.due.day)
            var paid = original
            paid.markPaid()
            guard (paid.due.year, paid.due.month, paid.due.day) == (year, month, day),
                  paid.isEstimate, paid.id == original.id, paid.name == original.name,
                  paid.amount == original.amount,
                  Bill.dueOrder(original, other) == (orderKey(original) < orderKey(other)),
                  BillFilter.all.includes(original, today: other.due),
                  BillFilter.overdue.includes(original, today: other.due) == overdue,
                  BillFilter.upcoming.includes(original, today: other.due) == !overdue else {
                Issue.record("Seed \(cases.seed) case \(index), \(original), other \(other), paid \(paid)")
                return
            }
        }
    }

    @Test func localizedAmounts() throws {
        var cases = try Cases(stream: 1)
        print("20,000 currency cases, BILL_FUZZ_SEED=\(cases.seed)")
        for index in 0..<20_000 {
            let (locale, scale) = cases.pick([("en_US", 100), ("de_DE", 100), ("ja_JP", 1), ("ar_KW", 1000)])
            let currency = BillCurrency(Locale(identifier: locale))
            let units = cases.pick([0, 1, scale - 1, cases.number(1_000_000_000)])
            let value = Decimal(units) / Decimal(scale)
            let input = currency.input(value)
            let separator = currency.locale.decimalSeparator!
            let extra = String(repeating: "1", count: String(scale).count)
            let bad = cases.pick(["-\(input)", "\(units)\(separator)\(extra)", input + "x",
                                  input + separator + separator, String(repeating: "9", count: 39)])
            guard currency.parse(" \(input)\n") == value, currency.parse(bad) == nil else {
                Issue.record("Seed \(cases.seed) case \(index), \(locale) \(value), valid \(input), invalid \(bad)")
                return
            }
        }
    }

    @Test @MainActor func persistentActions() throws {
        var cases = try Cases(stream: 2)
        print("512 store actions in 32 schedules, BILL_FUZZ_SEED=\(cases.seed)")
        for sequence in 0..<32 {
            let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
            defer { try? FileManager.default.removeItem(at: folder) }
            let file = folder.appending(path: "Bills.json")
            func open() -> BillStore { BillStore(file: file, legacyFile: folder.appending(path: "bills")) }
            var store = open()
            try store.load()
            var expected = [UUID: Bill]()
            var trace = [String]()
            do {
                for step in 0..<16 {
                    let key = id(cases.number(4))
                    var bill = cases.bill()
                    bill.id = key
                    switch cases.number(6) {
                    case 0 where step > 0:
                        trace.append("delete \(key)")
                        try store.delete(key)
                        expected[key] = nil
                    case 1 where step > 0:
                        trace.append("relaunch")
                        store = open()
                        try store.load()
                    default:
                        if var old = expected[key], cases.number(2) == 0 {
                            if cases.number(2) == 0 { old.markPaid() } else { old.isEstimate.toggle() }
                            bill = old
                        }
                        trace.append("save \(bill)")
                        try store.save(bill)
                        expected[key] = bill
                    }
                    let sorted = expected.values.sorted { orderKey($0) < orderKey($1) }
                    let cents = sorted.reduce(0) { $0 + NSDecimalNumber(decimal: $1.amount * 100).int64Value }
                    let disk = try JSONDecoder().decode([Bill].self, from: Data(contentsOf: file))
                    guard store.bills == sorted, disk == sorted, store.total == Decimal(cents) / 100 else {
                        Issue.record("Seed \(cases.seed) sequence \(sequence), \(trace), disk \(disk), total \(store.total)")
                        return
                    }
                }

                let good = try Data(contentsOf: file)
                let damaged: Data
                switch cases.number(3) {
                case 0:
                    damaged = good.prefix(cases.number(good.count))
                case 1:
                    let bill = cases.bill()
                    damaged = try JSONEncoder().encode([bill, bill])
                default:
                    let data = try JSONEncoder().encode(cases.bill())
                    var record = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
                    record["due"] = ["year": 2027, "month": 2, "day": 29 + cases.number(3)]
                    damaged = try JSONSerialization.data(withJSONObject: [record])
                }
                try damaged.write(to: file)
                let recovering = open()
                do {
                    try recovering.load()
                    Issue.record("Seed \(cases.seed) sequence \(sequence) accepted \(String(decoding: damaged, as: UTF8.self))")
                    return
                } catch { /* A damaged file must stay untouched and retryable. */ }
                #expect(throws: (any Error).self) { try recovering.delete(id(0)) }
                #expect(try Data(contentsOf: file) == damaged)
                try good.write(to: file)
                try recovering.load()
                #expect(recovering.bills == store.bills)
            } catch {
                Issue.record("Seed \(cases.seed) sequence \(sequence), \(trace), error \(error)")
                return
            }
        }
    }
}
