import XCTest

/// 0.10: breath-hold tables open from the freediving plans, and the timer starts.
final class Safety010UITests: XCTestCase {
    func testBreathTablesOpenAndStart() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open:free"]
        app.launch()
        let any = app.descendants(matching: .any)
        any["free.switch.plans"].firstMatch.tap()
        XCTAssertTrue(any["free.tables"].waitForExistence(timeout: 10))
        any["free.tables"].tap()
        XCTAssertTrue(any["free.tables.start"].waitForExistence(timeout: 5))
        any["free.tables.start"].tap()
        XCTAssertTrue(any["free.tables.clock"].waitForExistence(timeout: 5))
    }
}
