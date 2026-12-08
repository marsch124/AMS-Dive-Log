import XCTest
@testable import DiveCore

final class Pages010Tests: XCTestCase {
    func testPinStaysOnTheSpotAfterTurnAndCut() {
        let look = PageLook().turned(90).cut(shown: [0.1, 0.2, 0.5, 0.5])
        // A point inside the cut goes to the shown picture and comes back to the same stored fractions.
        let c = look.crop
        let inside = (x: c[0] + c[2] * 0.3, y: c[1] + c[3] * 0.6)
        let s = look.shownPoint(x: inside.x, y: inside.y)!
        let back = look.originalPoint(shownX: s.x, shownY: s.y)
        XCTAssertEqual(back.x, inside.x, accuracy: 1e-9); XCTAssertEqual(back.y, inside.y, accuracy: 1e-9)
        // A quarter turn right: the top-left of the page goes to the top-right.
        let t = PageLook().turned(90).shownPoint(x: 0, y: 0)!
        XCTAssertEqual(t.x, 1, accuracy: 1e-9); XCTAssertEqual(t.y, 0, accuracy: 1e-9)
        // Outside the cut: no pin shown. The matrix agrees with the point rule.
        XCTAssertNil(PageLook(crop: [0.5, 0.5, 0.4, 0.4]).shownPoint(x: 0.1, y: 0.1))
        let m = look.originalToShown()
        XCTAssertEqual(m[0] * inside.x + m[2] * inside.y + m[4], s.x, accuracy: 1e-9)
        XCTAssertEqual(m[1] * inside.x + m[3] * inside.y + m[5], s.y, accuracy: 1e-9)
    }
    func testScaleToMetres() {
        // A scale bar of 50 m drawn 0.25 page widths long: the page is 200 m wide; a line of 0.1 is 20 m.
        let bar = MapScale.widthUnits(from: (0.1, 0.1), to: (0.35, 0.1), aspect: 1.4)
        let s = MapScale.scale(metres: 50, lineWidthUnits: bar)!
        XCTAssertEqual(s, 200, accuracy: 1e-9)
        XCTAssertEqual(MapScale.metres(lineWidthUnits: 0.1, scale: s), 20, accuracy: 1e-9)
        // Height counts by the page's shape.
        XCTAssertEqual(MapScale.widthUnits(from: (0, 0), to: (0, 0.5), aspect: 2), 1, accuracy: 1e-9)
        XCTAssertNil(MapScale.scale(metres: 0, lineWidthUnits: 0.3))
        XCTAssertEqual(MapScale.parse("12,5 m"), 12.5)
        XCTAssertEqual(MapScale.text(1250), "1 250 m")
    }
    func testBookmarksSetAndRemove() {
        var f = FileRef()
        f.setBookmark(page: 41, name: " Cave entrance "); f.setBookmark(page: 7, name: "")
        XCTAssertEqual(f.bookmarkList.map(\.page), [7, 41])
        XCTAssertEqual(f.bookmarkList.last?.name, "Cave entrance")
        f.removeBookmark(page: 7)
        XCTAssertFalse(f.isBookmarked(7)); XCTAssertTrue(f.isBookmarked(41))
    }
    func testSameLookForAllPagesAndUndo() {
        var f = FileRef(); f.setPageLook(PageLook(turn: 90), page: 2)
        let look = PageLook(bright: 0.1, contrast: 1.5)
        let before = f.applyLookToAll(look, pageCount: 282)
        XCTAssertEqual(f.pageLooks.count, 282); XCTAssertEqual(f.pageLook(282), look)
        XCTAssertEqual(before["2"]?.turn, 90)
        f.pageLooks = before
        XCTAssertEqual(f.pageLooks.count, 1)
    }
    func testCleanScanKeepsTurnAndCut() {
        let l = PageLook(turn: 180, crop: [0.1, 0.1, 0.5, 0.5]).cleanScan()
        XCTAssertEqual(l.turn, 180); XCTAssertEqual(l.crop, [0.1, 0.1, 0.5, 0.5]); XCTAssertGreaterThan(l.contrast, 2)
    }
    func testFindLineAndMapScaleKept() {
        XCTAssertEqual(BookFind.line(page: 41, snippet: "the  tunnel\nturns left"), "Page 41 · …the tunnel turns left…")
        var f = FileRef(); f.setMapScale(180, page: 1)
        XCTAssertEqual(f.mapScale(1), 180); f.setMapScale(nil, page: 1); XCTAssertNil(f.mapScale(1))
    }
}
