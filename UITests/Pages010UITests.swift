import XCTest

/// The 0.10 page tools under a book: small page pictures, Bookmark, Find, Measure, notes, Side by side.
/// Found by identifier; the highlight "hl_cave" of the sample logbook holds the book.
final class Pages010UITests: XCTestCase {
    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }

    func testBookToolsAreThere() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open:highlights"]
        app.launch()
        XCTAssertTrue(any(app, "highlights.card.hl_cave").waitForExistence(timeout: 10))
        any(app, "highlights.card.hl_cave").tap()
        XCTAssertTrue(any(app, "highlight.book").waitForExistence(timeout: 5))
        for id in ["pages.thumbs", "pages.bookmark", "pages.find", "pages.measure", "pages.sideBySide"] {
            XCTAssertTrue(any(app, id).exists, id)
        }
        any(app, "pages.measure").tap()
        XCTAssertTrue(any(app, "pages.measure.setScale").waitForExistence(timeout: 3))
    }
}
