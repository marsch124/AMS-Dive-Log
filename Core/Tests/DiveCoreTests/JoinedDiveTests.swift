import XCTest
@testable import DiveCore

final class JoinedDiveTests: XCTestCase {
    private func scan(_ b: String, _ p: Int) -> ScanRef { var s = ScanRef(); s.bookID = b; s.page = p; return s }
    func testBothLogbookPagesOfAJoinedDiveAreShownOnce() {
        var d = Dive(); d.scan = scan("ms", 81)
        var a = DiverPart(diverID: "erik"); a.scan = scan("as", 13)
        var b = DiverPart(diverID: "lena"); b.scan = scan("ms", 81)          // same page as the dive: not twice
        d.parts = [DiverPart(diverID: "x"), a, b]
        let pages = JoinedDiveRules.pages(d)
        XCTAssertEqual(pages.map(\.scan.page), [81, 13])
        XCTAssertEqual(pages.map(\.diverID), ["", "erik"])
        XCTAssertEqual(Panel.shown(for: { var e = Dive(); e.parts = [a]; return e }()).contains(.scan), true)
    }
    func testWrittenBuddiesGoToTeam() {
        var d = Dive(); d.details = ["Buddy": "Lena", "Buddy (Erik)": "Sam, Jo", "Buddy count": "", "Place": "Reef"]
        let w = JoinedDiveRules.writtenBuddies(d)
        XCTAssertEqual(w.map(\.label), ["Buddy as written", "Buddy as written (Erik)"])
        XCTAssertEqual(w.map(\.names), ["Lena", "Sam, Jo"])
        XCTAssertFalse(JoinedDiveRules.isWrittenBuddy("Place"))
    }
    func testTwoDiversOnOneDiveDivedTogether() {
        var d = Dive(); d.parts = [DiverPart(diverID: "erik"), DiverPart(diverID: "lena"), DiverPart(diverID: "erik")]
        XCTAssertEqual(JoinedDiveRules.divedTogether(d), ["erik", "lena"])
        d.parts = [DiverPart(diverID: "erik"), DiverPart(diverID: "")]
        XCTAssertEqual(JoinedDiveRules.divedTogether(d), [])
    }

    /// 0.5.2: each name in "Dived together" leads to that diver's own column, one place per diver.
    func testDivedTogetherNamesLeadToEachDiversSide() {
        var d = Dive()
        d.parts = [DiverPart(diverID: "erik"), DiverPart(diverID: "lena")]
        let keys = JoinedDiveRules.divedTogether(d).map(JoinedDiveRules.sideKey)
        XCTAssertEqual(keys, ["side-erik", "side-lena"])
    }

    /// 0.5.2: a part's How it works button opens the guide at that part; Settings has no button.
    func testHowItWorksButtonOpensTheRightPart() {
        XCTAssertEqual(GuideKeys.forPart("scuba"), "scubalist")
        XCTAssertEqual(GuideKeys.forPart("oldBooks"), "books")
        XCTAssertEqual(GuideKeys.forPart("medical"), "medical")
        XCTAssertNil(GuideKeys.forPart("settings"))
        let guideKeys: Set = ["scubalist", "books", "free", "highlights", "sites", "life", "people", "trips", "certificates",
                              "career", "equipment", "planning", "due", "numbers", "medical"]
        let parts = ["scuba", "free", "oldBooks", "highlights", "sites", "life", "people", "trips", "certificates", "career",
                     "equipment", "planning", "due", "numbers", "medical"]
        for p in parts { XCTAssertTrue(guideKeys.contains(GuideKeys.forPart(p) ?? ""), p) }
    }
}
