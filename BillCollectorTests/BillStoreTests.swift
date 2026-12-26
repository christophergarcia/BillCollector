import Foundation
import Testing
@testable import BillCollector

@Suite @MainActor
struct BillStoreTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    private var file: URL { folder.appending(path: "Bills.json") }
    private var legacy: URL { folder.appending(path: "bills") }
    private func makeStore() -> BillStore { BillStore(file: file, legacyFile: legacy) }

    @Test func paymentsEditsAndDeletionSurviveRelaunch() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = makeStore()
        try store.load()
        let due = BillDay(Calendar.current.date(from: DateComponents(year: 2028, month: 1, day: 31))!)
        var rent = Bill(name: "Rent", amount: 975.13, due: due, isEstimate: false)
        let internet = Bill(name: "Internet", amount: 52.99, due: due, isEstimate: false)
        try store.save(rent)
        try store.save(internet)
        #expect(store.bills.map(\.name) == ["Internet", "Rent"])
        #expect(store.total == Decimal(string: "1028.12"))
        rent.markPaid()
        #expect(rent.due.month == 2 && rent.due.day == 29 && rent.isEstimate)
        try store.save(rent)
        rent.isEstimate = false
        rent.amount = 975.15
        try store.save(rent)
        try store.delete(internet.id)

        let reopened = makeStore()
        try reopened.load()
        #expect(reopened.bills == [rent])
        #expect(reopened.total == 975.15)
    }

    @Test(arguments: [false, true])
    func migratesLegacyBillsOnceAndKeepsOriginal(boxed: Bool) throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let encoder = NSKeyedArchiver(requiringSecureCoding: false)
        encoder.setClassName("Bill_Collector.Bill", for: ArchivedBillFixture.self)
        encoder.encode([ArchivedBillFixture(boxed: boxed)], forKey: NSKeyedArchiveRootObjectKey)
        encoder.finishEncoding()
        let source = encoder.encodedData
        try source.write(to: legacy)
        let store = makeStore()
        try store.load()
        let record = try #require(store.bills.first)
        #expect(record.name == "Water" && record.amount == 37.18 && record.isEstimate)
        #expect(record.due == BillDay(ArchivedBillFixture.date))
        #expect(try Data(contentsOf: legacy) == source)
        try store.delete(record.id)
        let reopened = makeStore()
        try reopened.load()
        #expect(reopened.bills.isEmpty)
    }

    @Test func failedReadAndWritePreserveExistingData() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let corrupt = Data("unreadable".utf8)
        try corrupt.write(to: file)
        let store = makeStore()
        #expect(throws: (any Error).self) { try store.load() }
        let bill = Bill(name: "Insurance", amount: 12, due: BillDay(.now), isEstimate: false)
        #expect(throws: (any Error).self) { try store.save(bill) }
        #expect(try Data(contentsOf: file) == corrupt)
        try FileManager.default.removeItem(at: file)
        try store.load()
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: true)
        #expect(throws: (any Error).self) { try store.save(bill) }
        #expect(store.bills.isEmpty)
    }

    @Test func rejectsInvalidCivilDaysAndDuplicateIDsWithoutOverwriting() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let valid = #"{"id":"00000000-0000-0000-0000-000000000001","name":"Gas","amount":1,"due":{"year":2027,"month":2,"day":28},"isEstimate":false}"#
        let impossible = valid.replacingOccurrences(of: #""day":28"#, with: #""day":30"#)
        for json in ["[\(impossible)]", "[\(valid),\(valid)]"] {
            let original = Data(json.utf8)
            try original.write(to: file)
            let store = makeStore()
            #expect(throws: (any Error).self) { try store.load() }
            #expect(!store.isLoaded)
            #expect(try Data(contentsOf: file) == original)
        }
    }

    @Test func seedsInitialBillsOnceWithoutResurrectingDeletedData() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let samples = Bill.simulatorSamples()
        let store = BillStore(file: file, legacyFile: legacy, initialBills: samples)
        try store.load()
        #expect(store.bills.count == 4)
        #expect(store.total == Decimal(string: "1712.39"))
        for bill in store.bills {
            try store.delete(bill.id)
        }
        let reopened = BillStore(file: file, legacyFile: legacy, initialBills: samples)
        try reopened.load()
        #expect(reopened.bills.isEmpty)
    }

    @Test func currencyEntryIsExactAndLocaleAware() {
        let us = BillCurrency(Locale(identifier: "en_US"))
        let de = BillCurrency(Locale(identifier: "de_DE"))
        #expect(us.parse("0") == 0)
        #expect(us.parse("0.01") == 0.01)
        #expect(de.parse("1200,65") == 1200.65)
        #expect(de.parse(de.input(155.05)) == 155.05)
        for invalid in ["", ".", "-1", "3.456", "12abc", "one", "1.2.3"] {
            #expect(us.parse(invalid) == nil)
        }
    }
}

@objc(ArchivedBillFixture)
private final class ArchivedBillFixture: NSObject, NSCoding {
    static let date = Date(timeIntervalSince1970: 1_709_208_000)
    let boxed: Bool
    init(boxed: Bool) { self.boxed = boxed }
    required init?(coder: NSCoder) { nil }

    func encode(with coder: NSCoder) {
        coder.encode("Water", forKey: "billName")
        coder.encode(NSDecimalNumber(string: "37.18"), forKey: "amountDue")
        coder.encode(Self.date, forKey: "dueDate")
        if boxed { coder.encode(NSNumber(value: true), forKey: "isEstimate") }
        else { coder.encode(true, forKey: "isEstimate") }
    }
}
