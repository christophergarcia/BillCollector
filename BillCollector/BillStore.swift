import Foundation
import Observation

@MainActor @Observable
final class BillStore {
    private(set) var bills: [Bill] = []
    private(set) var isLoaded = false
    private let file: URL
    private let legacyFile: URL
    private let initialBills: [Bill]

    init(file: URL = URL.applicationSupportDirectory.appending(path: "Bills.json"),
         legacyFile: URL = URL.documentsDirectory.appending(path: "bills"),
         initialBills: [Bill] = []) {
        self.file = file
        self.legacyFile = legacyFile
        self.initialBills = initialBills
    }

    var total: Decimal { bills.reduce(0) { $0 + $1.amount } }

    func load() throws {
        guard !isLoaded else { return }
        if let data = try readIfPresent(file) {
            let decoded = try JSONDecoder().decode([Bill].self, from: data)
            guard Set(decoded.map(\.id)).count == decoded.count,
                  decoded.allSatisfy({ $0.due.isValid }) else { throw CocoaError(.fileReadCorruptFile) }
            bills = decoded.sorted(by: Bill.dueOrder)
        } else if let data = try readIfPresent(legacyFile) {
            try persist(LegacyBill.read(data))
        } else if !initialBills.isEmpty {
            try persist(initialBills)
        }
        isLoaded = true
    }

    private func readIfPresent(_ url: URL) throws -> Data? {
        do { return try Data(contentsOf: url) }
        catch let error as CocoaError where error.code == .fileReadNoSuchFile { return nil }
    }

    func save(_ bill: Bill) throws {
        guard isLoaded else { throw CocoaError(.fileReadUnknown) }
        var updated = bills
        if let index = updated.firstIndex(where: { $0.id == bill.id }) {
            updated[index] = bill
        } else {
            updated.append(bill)
        }
        try persist(updated)
    }

    func delete(_ id: Bill.ID) throws {
        guard isLoaded else { throw CocoaError(.fileReadUnknown) }
        try persist(bills.filter { $0.id != id })
    }

    private func persist(_ updated: [Bill]) throws {
        let sorted = updated.sorted(by: Bill.dueOrder)
        let data = try JSONEncoder().encode(sorted)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
        bills = sorted
    }
}

/// Read the local NSKeyedArchiver store written by the storyboard app.
final class LegacyBill: NSObject, NSSecureCoding {
    static var supportsSecureCoding: Bool { true }

    let bill: Bill

    required init?(coder: NSCoder) {
        guard let name = coder.decodeObject(of: NSString.self, forKey: "billName") as String?,
              let amount = coder.decodeObject(of: NSDecimalNumber.self, forKey: "amountDue"),
              let due = coder.decodeObject(of: NSDate.self, forKey: "dueDate") as Date? else { return nil }
        let estimate: Bool
        if coder.containsValue(forKey: "boxedEstimate") {
            guard let flag = coder.decodeObject(of: NSNumber.self, forKey: "boxedEstimate") else { return nil }
            estimate = flag.boolValue
        } else {
            estimate = coder.decodeBool(forKey: "isEstimate")
        }
        bill = Bill(name: name, amount: amount.decimalValue, due: BillDay(due), isEstimate: estimate)
    }

    func encode(with coder: NSCoder) { preconditionFailure("Legacy bills are read-only.") }

    static func read(_ data: Data) throws -> [Bill] {
        let decoder = try NSKeyedUnarchiver(forReadingFrom: normalizedFlags(in: data))
        decoder.requiresSecureCoding = true
        decoder.decodingFailurePolicy = .setErrorAndReturn
        for oldName in ["Bill_Collector.Bill", "BillCollector.Bill", "Bill"] {
            decoder.setClass(LegacyBill.self, forClassName: oldName)
        }
        let records = decoder.decodeObject(of: [NSArray.self, LegacyBill.self],
                                           forKey: NSKeyedArchiveRootObjectKey) as? [LegacyBill]
        decoder.finishDecoding()
        if let error = decoder.error { throw error }
        guard let records else { throw CocoaError(.coderReadCorrupt) }
        return records.map(\.bill)
    }

    // The original decoder accepted both primitive booleans and NSNumber references.
    // Distinguish them before decoding because requesting the wrong type poisons the unarchiver.
    private static func normalizedFlags(in data: Data) throws -> Data {
        guard var archive = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              var objects = archive["$objects"] as? [Any] else { throw CocoaError(.coderReadCorrupt) }
        var changed = false
        for index in objects.indices {
            guard var record = objects[index] as? [String: Any], record["billName"] != nil,
                  let flag = record["isEstimate"], !(flag is NSNumber) else { continue }
            record["boxedEstimate"] = record.removeValue(forKey: "isEstimate")
            objects[index] = record
            changed = true
        }
        guard changed else { return data }
        archive["$objects"] = objects
        return try PropertyListSerialization.data(fromPropertyList: archive, format: .binary, options: 0)
    }
}
