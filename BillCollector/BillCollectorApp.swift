import SwiftUI

@main
struct BillCollectorApp: App {
    @State private var store = Self.makeStore()

    var body: some Scene {
        WindowGroup {
            Dashboard(store: store)
        }
    }

    private static func makeStore() -> BillStore {
        // Release UI tests also relaunch with the same temporary schedule.
        let environment = ProcessInfo.processInfo.environment
        if environment["BILL_TEST_SESSION"] != nil || environment["XCTestConfigurationFilePath"] != nil || environment["XCTestBundlePath"] != nil {
            let session = environment["BILL_TEST_SESSION"].flatMap(UUID.init(uuidString:))
            let folder = URL.temporaryDirectory.appending(path: (session ?? UUID()).uuidString)
            let samples = environment["BILL_TEST_SCHEDULE"] == "long" ? testSchedule() : []
            return BillStore(file: folder.appending(path: "Bills.json"),
                             legacyFile: folder.appending(path: "bills"), initialBills: samples)
        }
        #if DEBUG && targetEnvironment(simulator)
        return BillStore(initialBills: Bill.simulatorSamples())
        #else
        return BillStore()
        #endif
    }

    private static func testSchedule() -> [Bill] {
        let today = BillDay(.now).date
        let calendar = Calendar(identifier: .gregorian)
        return (0..<120).map { index in
            let due = calendar.date(byAdding: .day, value: index - 60, to: today)!
            return Bill(name: "Invoice \(index)", amount: Decimal(index + 1), due: BillDay(due), isEstimate: false)
        }
    }
}
