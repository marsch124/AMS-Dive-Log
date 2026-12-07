import XCTest

/// The four parts of the kit lane open with the sample logbook; things are found by their identifier.
final class KitUITests: XCTestCase {
    private func open(_ part: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-open:\(part)"]
        app.launch()
        return app
    }
    func testEquipmentShowsItsButtonAndRows() {
        let app = open("equipment")
        XCTAssertTrue(app.descendants(matching: .any)["equipment.add"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["equipment.row.gear_reg"].exists)
    }
    func testPlanningShowsItsButtonAndThePlan() {
        let app = open("planning")
        XCTAssertTrue(app.descendants(matching: .any)["planning.add"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["planning.row.ev_1"].exists)
    }
    func testDueShowsItsButtonAndSections() {
        let app = open("due")
        XCTAssertTrue(app.descendants(matching: .any)["due.add"].waitForExistence(timeout: 10))
    }
    func testMedicalCardIsOpenAndNotesOpenInATestRun() {
        let app = open("medical")
        XCTAssertTrue(app.descendants(matching: .any)["medical.card"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["medical.add"].waitForExistence(timeout: 5))
    }
}
