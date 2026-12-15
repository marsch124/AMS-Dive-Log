import XCTest

/// 0.10.2: the How it works guide shows the retaken pictures, including the new third picture of a dive's page.
final class Guide0102UITests: XCTestCase {
    func testGuideShowsNewPictures() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-show:guide"]
        app.launch()
        let any = app.descendants(matching: .any)
        XCTAssertTrue(any["guide.page"].waitForExistence(timeout: 20))
        let board = any.matching(NSPredicate(format: "label BEGINSWITH %@", "Picture of The board"))
        XCTAssertTrue(board.firstMatch.waitForExistence(timeout: 10), "the board picture should be in the guide")
        let divePage = any.matching(NSPredicate(format: "label BEGINSWITH %@", "Picture of A dive's page"))
        var swipes = 0
        while divePage.count < 3 && swipes < 12 { app.swipeUp(); swipes += 1 }
        XCTAssertEqual(divePage.count, 3, "a dive's page should have three pictures")
    }
}
