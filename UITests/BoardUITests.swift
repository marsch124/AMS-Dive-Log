import XCTest

/// The board opens with the sample logbook and its tiles are there. Things are found by their identifier.
final class BoardUITests: XCTestCase {
    func testBoardShowsTilesAndLogButton() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["tile.dives"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["board.log"].exists)
    }
}
