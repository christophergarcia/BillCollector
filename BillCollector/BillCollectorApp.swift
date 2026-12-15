import SwiftUI

@main
struct BillCollectorApp: App {
    @State private var store = BillStore(initialBills: Self.simulatorSeed)

    var body: some Scene {
        WindowGroup {
            Dashboard(store: store)
        }
    }

    private static var simulatorSeed: [Bill] {
        #if DEBUG && targetEnvironment(simulator)
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return [] }
        return Bill.simulatorSamples()
        #else
        return []
        #endif
    }
}
