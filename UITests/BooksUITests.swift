import XCTest

/// The old logbooks list opens with the sample logbook, and its typing desk shows the page stepper.
final class BooksUITests: XCTestCase {
    func testBooksListAndDesk() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open:oldBooks"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["books.total"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["books.add"].exists)
        let row = app.descendants(matching: .any)["books.row"].firstMatch
        XCTAssertTrue(row.exists)
        row.tap()
        XCTAssertTrue(app.descendants(matching: .any)["book.pageLabel"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["book.nextNotDone"].exists)
    }
}
