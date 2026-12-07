import XCTest

/// Certificates open with the sample logbook; the three views are there; the career shows its numbers.
final class PapersUITests: XCTestCase {
    func testCertificatesAndCareer() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open:certificates"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["papers.add"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["papers.ladder.diver"].exists)
        app.buttons["List"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["papers.group.diving"].waitForExistence(timeout: 5))
        app.terminate()
        app.launchArguments = ["-uiTesting", "-sample", "-open:career"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["career.students"].waitForExistence(timeout: 10))
    }
}
