import XCTest
@testable import DiveCore

final class Books010Tests: XCTestCase {
    let page = [
        ScanLine(text: "411  12.06.1994  Gåsö", x: 0.05, y: 0.10, w: 0.6, h: 0.03),
        ScanLine(text: "max 18 m  42 min", x: 0.10, y: 0.15, w: 0.5, h: 0.03),
        ScanLine(text: "412  13.06.1994  Kvarnen", x: 0.05, y: 0.40, w: 0.6, h: 0.03),
        ScanLine(text: "djup 32,5 m", x: 0.10, y: 0.45, w: 0.4, h: 0.03),
        ScanLine(text: "413", x: 0.05, y: 0.70, w: 0.1, h: 0.03),
    ]

    func testBandRunsFromTheNumberToTheNext() {
        let b = BookScanRules.band(forNumber: "412", in: page)!
        XCTAssertEqual(b[1], 0.38, accuracy: 0.001)
        XCTAssertEqual(b[1] + b[3], 0.695, accuracy: 0.001)
        XCTAssertNil(BookScanRules.band(forNumber: "999", in: page))
        XCTAssertNil(BookScanRules.line(withNumber: "41", in: page))   // part of 411 is not 41
    }

    func testSuggestionReadsDayAndDepthOfThatDiveOnly() {
        let b = BookScanRules.band(forNumber: "412", in: page)!
        let s = BookScanRules.suggest(from: BookScanRules.lines(in: b, of: page), bookYear: 1994)
        XCTAssertEqual(s.day, "1994-06-13")
        XCTAssertEqual(s.depth, 32.5)
    }
}
