import XCTest

final class BillFlowTests: XCTestCase {
    @MainActor
    func testCreatePayConfirmEditAndDeleteBill() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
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
