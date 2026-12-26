// swift-tools-version: 6.0
import PackageDescription

// Run the app's model and test sources on the host before compiling the iOS app.
let package = Package(
    name: "BillCollectorChecks",
    platforms: [.macOS(.v14)],
    targets: [
        .target(
            name: "BillCollector",
            path: "BillCollector",
            exclude: ["Assets.xcassets", "BillCollectorApp.swift", "BillEditor.swift",
                      "BillRow.swift", "Dashboard.swift", "Design.swift"]
        ),
        .testTarget(name: "BillCollectorTests", dependencies: ["BillCollector"], path: "BillCollectorTests")
    ]
)
