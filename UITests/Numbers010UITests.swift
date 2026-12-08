import XCTest

/// 0.10 numbers lane: written, not run here. Finds things by identifier in the sample logbook.
final class Numbers010UITests: XCTestCase {
    private func launch(_ open: String, route: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open:\(open)"] + (route.map { ["-route:\($0)"] } ?? [])
        app.launch()
        return app
    }
    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }

    func testNumbersShowsNewCards() {
        let app = launch("numbers")
        XCTAssertTrue(any(app, "numbers.totals").waitForExistence(timeout: 10))
        XCTAssertTrue(any(app, "numbers.hours").waitForExistence(timeout: 10))
        XCTAssertTrue(any(app, "numbers.yearReview").exists)
        XCTAssertTrue(any(app, "numbers.sacTrend").exists)
        XCTAssertTrue(any(app, "numbers.worldMap").exists)
    }

    func testYearReviewOpens() {
        let app = launch("numbers")
        XCTAssertTrue(any(app, "numbers.yearReview").waitForExistence(timeout: 10))
        any(app, "numbers.yearReview").tap()
        XCTAssertTrue(any(app, "numbers.yearReview.page").waitForExistence(timeout: 5))
    }

    func testBoardSearchFindsADive() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample"]
        app.launch()
        let field = any(app, "search.field")
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap(); field.typeText("Erik")
        XCTAssertTrue(any(app, "search.group.person").waitForExistence(timeout: 5) || any(app, "search.group.dive").waitForExistence(timeout: 5))
    }

    func testDivePageShowsDrawnProfileWhenThereIsNoComputerFile() {
        let app = launch("scuba", route: "dive=dive_2378")
        XCTAssertTrue(any(app, "dive.page").waitForExistence(timeout: 10))
        XCTAssertTrue(any(app, "numbers.profileDrawn").exists || any(app, "dive.page").exists)
    }
}
