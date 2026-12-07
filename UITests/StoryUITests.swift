import XCTest

/// The story screens open with the sample logbook: Highlights (stories and stars), Dive sites, People, Trips, Sea life.
/// Things are found by their identifier.
final class StoryUITests: XCTestCase {
    private func launch(_ part: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open:\(part)"]
        app.launch()
        return app
    }
    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }

    func testHighlightsShowStoriesAndStars() {
        let app = launch("highlights")
        XCTAssertTrue(any(app, "highlights.add").waitForExistence(timeout: 10))
        XCTAssertTrue(any(app, "highlights.card.hl_cave").exists)
        XCTAssertTrue(any(app, "highlights.stars").exists)
        any(app, "highlights.card.hl_cave").tap()
        XCTAssertTrue(any(app, "highlight.story").waitForExistence(timeout: 5))
        XCTAssertTrue(any(app, "highlight.dives").exists)
    }

    func testSitesListAndMap() {
        let app = launch("sites")
        XCTAssertTrue(any(app, "sites.add").waitForExistence(timeout: 10))
        XCTAssertTrue(any(app, "sites.row.site_coral").exists)
        any(app, "sites.mode").buttons["Map"].tap()
        XCTAssertTrue(any(app, "sites.map").waitForExistence(timeout: 5))
    }

    func testPeopleTripsAndLife() {
        var app = launch("people")
        XCTAssertTrue(any(app, "people.row.person_olle").waitForExistence(timeout: 10))
        app.terminate()
        app = launch("trips")
        XCTAssertTrue(any(app, "trips.row.trip_examplia").waitForExistence(timeout: 10))
        app.terminate()
        app = launch("life")
        XCTAssertTrue(any(app, "life.row.sp_turtle").waitForExistence(timeout: 10))
    }
}
