import XCTest

/// 0.10.4: a long list opens with search, a typed name is picked and shows on the row.
final class SearchPickUITests: XCTestCase {
    func testAgencyIsFoundByTypingAndPicked() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-show:editCert"]
        app.launch()
        let any = { (id: String) in app.descendants(matching: .any)[id].firstMatch }
        let row = any("choice-Agency")
        XCTAssertTrue(row.waitForExistence(timeout: 15))
        for _ in 0..<4 where !row.isHittable { app.swipeUp() }
        row.tap()
        let box = any("choice-Agency-search")
        XCTAssertTrue(box.waitForExistence(timeout: 5))
        box.typeText("gu")
        let picture = XCTAttachment(screenshot: app.screenshot()); picture.name = "agency list typed"; picture.lifetime = .keepAlways; add(picture)
        any("choice-Agency-row-GUE").tap()
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("GUE"), row.label)
        let after = XCTAttachment(screenshot: app.screenshot()); after.name = "agency picked"; after.lifetime = .keepAlways; add(after)
    }
}
