import XCTest

/// The import screen opens and shows its four blocks. Needs the lead's hook: Settings (or the board) opens `ImportScreen`
/// and `-show:import` puts it on the window.
final class ImportUITests: XCTestCase {
    func testImportScreenShowsItsBlocks() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open:settings", "-show:import"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["import.screen"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["import.file.choose"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["import.computer.add"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["import.apnea.choose"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["import.history"].exists)
    }
}
