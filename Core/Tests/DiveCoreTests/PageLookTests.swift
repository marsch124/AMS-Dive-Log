import XCTest
@testable import DiveCore

final class PageLookTests: XCTestCase {
    func testTurnCutAndKeep() {
        // Four quarter turns come back; left from 0 is 270.
        XCTAssertEqual(PageLook().turned(-90).turn, 270)
        XCTAssertEqual(PageLook().turned(90).turned(90).turned(90).turned(90).turn, 0)
        // A cut drawn on the turned page lands on the same part of the paper, and reads back the same.
        let l = PageLook().turned(90).cut(shown: [0.1, 0.2, 0.3, 0.4])
        XCTAssertEqual(l.shownCrop.map { ($0 * 1000).rounded() / 1000 }, [0.1, 0.2, 0.3, 0.4])
        XCTAssertEqual(l.crop, [0.2, 0.6, 0.4, 0.3])
        // Turning keeps the cut on the paper.
        XCTAssertEqual(l.turned(90).crop, l.crop)
        // The whole page is no cut; a crazy one is kept inside the page.
        XCTAssertEqual(PageLook().cut(shown: [0, 0, 1, 1]).crop, [])
        XCTAssertEqual(PageLook.cleanCrop([0.9, -1, 5, 0.01]), [0.9, 0, 0.1, 0.05])
        // Kept per page on the file, survives saving, and a plain look takes the entry away.
        var f = FileRef(); f.setPageLook(PageLook(turn: 270, bright: 0.2, contrast: 1.6), page: 3)
        let back = try! JSONDecoder().decode(FileRef.self, from: JSONEncoder().encode(f))
        XCTAssertEqual(back.pageLook(3), PageLook(turn: 270, bright: 0.2, contrast: 1.6))
        XCTAssertTrue(back.pageLook(1).isPlain)
        f.setPageLook(PageLook(), page: 3); XCTAssertTrue(f.pageLooks.isEmpty)
        // Out-of-range values from a file are brought back into range.
        let odd = try! JSONDecoder().decode(PageLook.self, from: Data(#"{"turn":450,"bright":3,"contrast":9}"#.utf8))
        XCTAssertEqual(odd, PageLook(turn: 90, bright: 0.5, contrast: 2.5))
    }
}
