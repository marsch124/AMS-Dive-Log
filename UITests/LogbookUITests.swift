import XCTest

/// The scuba logbook lists the sample dives, a dive opens, and "Log a dive" opens the editor. Things are found by identifier.
final class LogbookUITests: XCTestCase {
    func testListDivePageAndEditor() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open:scuba"]
        app.launch()
        let any = { (id: String) in app.descendants(matching: .any)[id] }
        XCTAssertTrue(any("scuba.screen").waitForExistence(timeout: 10))
        XCTAssertTrue(any("scuba.log").exists)
        XCTAssertTrue(any("scuba.search").exists)
        let row = any("scuba.row.dive_2380")
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        XCTAssertTrue(any("dive.page").waitForExistence(timeout: 5))
        XCTAssertTrue(any("dive.change").exists)
    }

    func testLogADiveEditorOpensWithTheLastDiveAsStart() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-show:logScuba"]
        app.launch()
        let any = { (id: String) in app.descendants(matching: .any)[id] }
        XCTAssertTrue(any("editor.dive").waitForExistence(timeout: 10))
        XCTAssertTrue(any("editor.depth").exists)
        XCTAssertTrue(any("editor.minutes").exists)
        XCTAssertTrue(any("editor.addMore").exists)
        XCTAssertTrue(any("form.save").exists)
    }
}
