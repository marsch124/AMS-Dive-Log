import XCTest

/// Numbers opens with the sample logbook and shows its records and charts; Settings shows its cards.
final class NumbersUITests: XCTestCase {
    func testNumbersShowsRecords() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open:numbers"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["numbers.totals"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["numbers.record.Deepest"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["numbers.whose"].exists)
    }
    func testSettingsShowsCards() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open:settings"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["settings.operator"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["settings.sync"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["settings.copies"].exists)
    }
}
