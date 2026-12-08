import XCTest

/// 0.10 story lane: the cave project page shows its new cards (Timeline, Survey, Team, Booklet). Written, not run here.
final class Story010UITests: XCTestCase {
    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }

    func testProjectPageShowsTimelineSurveyTeamAndBooklet() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open:highlights"]
        app.launch()
        XCTAssertTrue(any(app, "highlights.card.hl_cave").waitForExistence(timeout: 10))
        any(app, "highlights.card.hl_cave").tap()
        XCTAssertTrue(any(app, "highlight.survey").waitForExistence(timeout: 5))
        XCTAssertTrue(any(app, "highlight.team").exists)
        XCTAssertTrue(any(app, "highlight.timeline").exists)
        XCTAssertTrue(any(app, "highlight.booklet").exists)
    }
}
