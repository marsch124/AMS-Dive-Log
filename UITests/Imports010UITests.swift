import XCTest

/// Written, not run here: the weather batch card in Settings and the Shearwater help line in Import are found by identifier.
final class Imports010UITests: XCTestCase {
    func testSettingsHasWeatherBatchButton() {
        let app = XCUIApplication(); app.launchArguments = ["-open:settings"]; app.launch()
        XCTAssertTrue(app.buttons["settings.weatherBatch"].waitForExistence(timeout: 10))
    }
    func testImportShowsShearwaterHelp() {
        let app = XCUIApplication(); app.launchArguments = ["-open:settings", "-show:import"]; app.launch()
        XCTAssertTrue(app.staticTexts["import.shearwaterHelp"].waitForExistence(timeout: 10))
    }
}
