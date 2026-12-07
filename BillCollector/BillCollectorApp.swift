import SwiftUI

@main
struct BillCollectorApp: App {
    @State private var store = BillStore()

    var body: some Scene {
        WindowGroup {
            Dashboard(store: store)
        }
    }
}
