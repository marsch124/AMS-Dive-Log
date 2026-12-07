import XCTest

/// The freediving part opens with the sample logbook: the switch, the sessions, the log button, the editor.
final class FreeUITests: XCTestCase {
    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open:free"] + extra
        app.launch()
        return app
    }
    private func el(_ app: XCUIApplication, _ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }

    func testSessionsAndSwitch() {
        let app = launch()
        XCTAssertTrue(el(app, "free.switch.sessions").waitForExistence(timeout: 10))
        XCTAssertTrue(el(app, "free.log").exists)
        XCTAssertTrue(el(app, "free.row.free_1").exists)
        el(app, "free.switch.bests").tap()
        XCTAssertTrue(el(app, "free.bests.every").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "free.bests.competition").exists)
    }

    func testEditorOpensWithOneDiveRow() {
        let app = launch(["-show:logFree"])
        XCTAssertTrue(el(app, "free.editor.addDive").waitForExistence(timeout: 10))
        XCTAssertTrue(el(app, "free.editor.dive.1").exists)
    }
}
