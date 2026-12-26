import GameplayKit
import XCTest

final class BillFlowTests: XCTestCase {

    @MainActor
    private func reviewApp(largeText: Bool = false) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchEnvironment["BILL_TEST_SESSION"] = UUID().uuidString
        app.launchEnvironment["BILL_TEST_SCHEDULE"] = "long"
        if largeText {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]
        }
        return app
    }

    @MainActor
    func testAccessibility() throws {
        let app = reviewApp()
        app.launch()
        XCTAssertTrue(app.buttons["addBill"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["Upcoming, 60 bills"].exists)
        // Audit the control tree. Verify actual scaled geometry in a second launch below.
        try app.performAccessibilityAudit(for: [.elementDetection, .hitRegion, .sufficientElementDescription, .trait])
        try assertContrast(app.buttons["addBill"])
        try assertContrast(app.staticTexts["Overview"])
    }

    // Sample the rendered center of a text control, excluding the bezel and rounded corners.
    // The system contrast scanner can sample the surrounding material or another Duo display.
    @MainActor
    private func assertContrast(_ element: XCUIElement) throws {
        let image = try XCTUnwrap(element.screenshot().image.cgImage)
        let w = image.width, h = image.height
        var rgba = [UInt8](repeating: 0, count: w * h * 4)
        try rgba.withUnsafeMutableBytes { bytes in
            let context = try XCTUnwrap(CGContext(data: bytes.baseAddress, width: w, height: h,
                bitsPerComponent: 8, bytesPerRow: w * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        func linear(_ byte: UInt8) -> Double {
            let c = Double(byte) / 255
            return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        var samples = [Double]()
        for y in h/4 ..< 3*h/4 {
            for x in w/6 ..< 5*w/6 {
                let i = (y * w + x) * 4
                let red = linear(rgba[i]), green = linear(rgba[i+1]), blue = linear(rgba[i+2])
                samples.append(0.2126 * red + 0.7152 * green + 0.0722 * blue)
            }
        }
        samples.sort()
        guard samples.count >= 100 else { return XCTFail("Missing text pixels") }
        let contrast = (samples[samples.count * 98 / 100] + 0.05) / (samples[samples.count / 50] + 0.05)
        print("Rendered contrast for \(element.label): \(contrast)")
        XCTAssertGreaterThanOrEqual(contrast, 4.5, element.label)
    }

    @MainActor
    func testAccessibilityLargeText() throws {
        let normal = reviewApp()
        normal.launch()
        XCTAssertTrue(normal.buttons["addBill"].waitForExistence(timeout: 8))
        let original = normal.staticTexts["Overview"].frame
        normal.terminate()

        let app = reviewApp(largeText: true)
        app.launch()
        XCTAssertTrue(app.buttons["addBill"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["Upcoming, 60 bills"].exists)
        let text = app.staticTexts["Overview"]
        XCTAssertTrue(text.exists)
        XCTAssertGreaterThan(text.frame.height, original.height * 1.15)
        XCTAssertTrue(app.frame.insetBy(dx: -1, dy: -1).contains(text.frame))
        XCTAssertFalse(text.label.contains("…"))
        try app.performAccessibilityAudit(for: [.sufficientElementDescription, .hitRegion])
    }

    @MainActor
    func testPerformanceBudgets() {
        let app = reviewApp()
        let start = ProcessInfo.processInfo.systemUptime
        app.launch()
        XCTAssertTrue(app.buttons["addBill"].waitForExistence(timeout: 8))
        let launch = ProcessInfo.processInfo.systemUptime - start
        print("Launch to content including XCTest overhead: \(launch) s")
        XCTAssertLessThan(launch, 8)
        let list = app.collectionViews.firstMatch
        XCTAssertTrue(list.waitForExistence(timeout: 4))
        let options = XCTMeasureOptions()
        options.iterationCount = 2
        // XCTest discards a warm-up. Also bound the very first interaction.
        var round = 0
        measure(metrics: [XCTMemoryMetric(application: app),
                          XCTOSSignpostMetric.scrollingAndDecelerationMetric], options: options) {
            let began = ProcessInfo.processInfo.systemUptime
            list.swipeUp(velocity: .fast)
            list.swipeDown(velocity: .fast)
            let elapsed = ProcessInfo.processInfo.systemUptime - began
            print("Scroll round \(round) including XCTest waits: \(elapsed) s")
            XCTAssertLessThan(elapsed, 9)
            round += 1
        }
        XCTAssertTrue(app.buttons["addBill"].exists)
    }

    @MainActor
    private func launch(longSchedule: Bool = false) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchEnvironment["BILL_TEST_SESSION"] = UUID().uuidString
        if longSchedule { app.launchEnvironment["BILL_TEST_SCHEDULE"] = "long" }
        app.launch()
        return app
    }

    @MainActor
    func testSeededScheduleInteractions() throws {
        let seed: UInt64 = 45329
        let random = GKLinearCongruentialRandomSource(seed: seed)
        let app = launch(longSchedule: true)
        let upcoming = random.nextBool()
        let filter = upcoming ? "Upcoming" : "Overdue"
        let name = "Invoice \((upcoming ? 60 : 0) + random.nextInt(upperBound: 2))"
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name + ",")).firstMatch
        let metric = app.buttons["\(filter), 60 bills"]
        XCTAssertTrue(metric.waitForExistence(timeout: 5))
        metric.tap()
        XCTAssertTrue(app.buttons["Filter schedule, " + filter].exists)

        var actions = ["guide", "edit", "estimate", "estimate", "estimate"]
        var estimated = false
        while !actions.isEmpty {
            let action = actions.remove(at: random.nextInt(upperBound: actions.count))
            XCTContext.runActivity(named: "Seed \(seed) • \(name) • \(action)") { _ in
                switch action {
                case "guide":
                    app.buttons["Bill guide"].tap()
                    app.buttons["Done"].tap()
                case "edit":
                    row.tap()
                    XCTAssertTrue(app.buttons["saveBill"].isEnabled)
                    app.buttons["Cancel"].tap()
                default:
                    app.buttons["Actions for " + name].tap()
                    app.buttons[estimated ? "Confirm amount" : "Mark as estimate"].tap()
                    estimated.toggle()
                }
                XCTAssertEqual(row.label.contains("Estimate"), estimated)
            }
        }
        let schedule = app.collectionViews.firstMatch
        for _ in 0..<(2 + random.nextInt(upperBound: 3)) {
            schedule.swipeUp(velocity: random.nextBool() ? .fast : .default)
        }
        XCTAssertFalse(row.isHittable)
        schedule.swipeDown(velocity: .fast)
        app.terminate()
        app.launch()
        XCTAssertTrue(metric.waitForExistence(timeout: 5))
        metric.tap()
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertEqual(row.label.contains("Estimate"), estimated)
    }

    @MainActor
    func testCreatePayConfirmEditAndDeleteBill() throws {
        let app = launch()
        let name = "Water " + String(UUID().uuidString.prefix(6))
        app.buttons["addBill"].tap()
        XCTAssertFalse(app.buttons["saveBill"].isEnabled)
        let fields = app.textFields
        fields["billName"].tap()
        fields["billName"].typeText(name)
        fields["billAmount"].tap()
        fields["billAmount"].typeText("32.10")
        app.buttons["saveBill"].tap()
        let actions = app.buttons["Actions for " + name]
        XCTAssertTrue(actions.waitForExistence(timeout: 5))
        actions.tap()
        app.buttons["Mark paid"].tap()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
        XCTAssertTrue(row.label.contains("Estimate"))
        actions.tap()
        app.buttons["Confirm amount"].tap()
        XCTAssertFalse(row.label.contains("Estimate"))
        row.tap()
        let amount = fields["billAmount"]
        amount.tap()
        amount.tap(withNumberOfTaps: 3, numberOfTouches: 1)
        amount.typeText("36.75")
        XCTAssertEqual(amount.value as? String, "36.75")
        XCTAssertTrue(app.buttons["saveBill"].isEnabled)
        app.buttons["saveBill"].tap()
        XCTAssertTrue(actions.waitForExistence(timeout: 5))
        app.terminate()
        app.launch()
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("36.75"))
        actions.tap()
        app.buttons["Delete bill"].tap()
        app.buttons["Delete bill"].tap()
        XCTAssertTrue(actions.waitForNonExistence(timeout: 5))
    }
}
