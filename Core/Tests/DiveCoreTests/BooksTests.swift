import XCTest
@testable import DiveCore

final class BooksTests: XCTestCase {
    private func book(pages: Int, done: [Int], last: Int = 1, order: Int = 0, id: String = "b") -> ScanBook {
        var b = ScanBook(); b.id = id; b.pages = pages; b.pagesDone = done; b.lastPage = last; b.order = order; return b
    }
    func testNextPageNotDoneSkipsDoneAndWraps() {
        let b = book(pages: 5, done: [1, 2, 3, 5])
        XCTAssertEqual(BookRules.nextPageNotDone(after: 2, in: b), 4)
        XCTAssertEqual(BookRules.nextPageNotDone(after: 4, in: b), 4)
        XCTAssertNil(BookRules.nextPageNotDone(after: 1, in: book(pages: 3, done: [1, 2, 3])))
        XCTAssertEqual(BookRules.nextPageNotDone(after: 5, in: book(pages: 5, done: [2, 3, 4, 5])), 1)
    }
    func testReopenStaysInsideTheScan() {
        XCTAssertEqual(BookRules.reopenPage(book(pages: 40, done: [], last: 12)), 12)
        XCTAssertEqual(BookRules.reopenPage(book(pages: 40, done: [], last: 99)), 40)
        XCTAssertEqual(BookRules.reopenPage(book(pages: 40, done: [], last: 0)), 1)
    }
    func testFinishedCountAndTotalLine() {
        let a = book(pages: 2, done: [1, 2], id: "a"), c = book(pages: 2, done: [1, 7], id: "c")
        XCTAssertEqual(BookRules.finishedCount([a, c]), 1)
        XCTAssertEqual(BookRules.totalLine([a, c], in: Sample.data), "1 of 2 books finished · 0 dives typed")
    }
    func testDivesOnAPageStandInOrderAndToCheckIsFound() {
        var data = AppData()
        var b = ScanBook(); b.id = "b1"; b.pages = 10
        func dive(_ id: String, _ day: String, page: Int, check: [String] = []) -> Dive {
            var d = Dive(); d.id = id; d.day = day; d.scan.bookID = "b1"; d.scan.page = page; d.meta.toCheck = check; return d
        }
        data.books = [b]
        data.dives = [dive("x", "2013-02-02", page: 3), dive("y", "2013-02-01", page: 3, check: ["depth"]), dive("z", "2013-01-01", page: 2)]
        XCTAssertEqual(BookRules.dives(of: b, page: 3, in: data).map(\.id), ["y", "x"])
        XCTAssertEqual(BookRules.toCheck(of: b, in: data).map(\.id), ["y"])
        XCTAssertEqual(BookRules.divesTyped([b], in: data), 3)
    }
    func testMovedBookGetsNewOrder() {
        let l = [book(pages: 1, done: [], order: 0, id: "a"), book(pages: 1, done: [], order: 1, id: "b"), book(pages: 1, done: [], order: 2, id: "c")]
        var out = l
        for ch in BookRules.moved("c", before: "a", in: l) { out[out.firstIndex { $0.id == ch.id }!] = ch }
        XCTAssertEqual(out.sorted { $0.order < $1.order }.map(\.id), ["c", "a", "b"])
        XCTAssertEqual(BookRules.years({ var b = ScanBook(); b.firstDay = "2012-11-20"; b.lastDay = "2013-04-02"; return b }()), "2012–2013")
    }
}
