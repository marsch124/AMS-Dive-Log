import XCTest
@testable import DiveCore

final class NumbersTests: XCTestCase {
    func testYearsHaveNoGaps() {
        let y = NumbersRules.yearCounts(["2019": 3, "2022": 1])
        XCTAssertEqual(y.map(\.year), [2019, 2020, 2021, 2022])
        XCTAssertEqual(y.map(\.count), [3, 0, 0, 1])
    }
    func testDepthBandsEdges() {
        XCTAssertEqual(NumbersRules.band(of: 30), "30–40 m")
        XCTAssertEqual(NumbersRules.band(of: 9.9), "0–10 m")
        XCTAssertEqual(NumbersRules.band(of: 75), "60 m and deeper")
        XCTAssertNil(NumbersRules.band(of: 0))
    }
    func testScubaNumbersFromSample() {
        let d = Sample.data
        let n = NumbersRules.scuba(d, diverID: Sample.erik, otherID: Sample.maria)
        XCTAssertEqual(n.dives, d.dives(of: Sample.erik).count)
        XCTAssertEqual(n.perYear.map(\.count).reduce(0, +), n.dives)
        XCTAssertEqual(n.depthBands.map(\.count).reduce(0, +), d.dives(of: Sample.erik).filter { d.part($0, Sample.erik)!.maxDepth > 0 }.count)
        XCTAssertEqual(n.records.first?.title, "Deepest")
        XCTAssertEqual(n.records.first?.value, "46 m")
        XCTAssertEqual(n.together, d.divesTogether(Sample.erik, Sample.maria).count)
        XCTAssertTrue(n.byWater.allSatisfy { !$0.label.isEmpty })
    }
    func testPrintedDivePageLines() {
        let d = Sample.data
        let page = PrintPlan.dive(d, id: "dive_2378").pages[0]
        XCTAssertEqual(page.blocks.first?.kind, .title)
        XCTAssertTrue(page.blocks.contains { $0.heading == "Plan and what happened" })
        XCTAssertTrue(page.blocks.contains { $0.kind == .signatures })
        let erik = page.blocks.first { $0.heading == "Erik Testsson" }
        XCTAssertEqual(erik?.rows.first { $0.label == "Max depth" }?.value, "46 m")
    }
    func testYearBookChapters() {
        let doc = PrintPlan.year(Sample.data, year: 2026, diverID: Sample.erik)
        XCTAssertEqual(doc.chapters.first?.title, "Cover")
        XCTAssertEqual(doc.chapters[1].title, "The year in numbers")
        XCTAssertTrue(doc.chapters.contains { $0.title == "August 2026" })
    }
    func testChunking() {
        XCTAssertEqual(PrintPlan.chunk(Array(1...5), size: 2).count, 3)
        XCTAssertEqual(PrintPlan.chunk("a\nb\nc", maxChars: 3).count, 2)
    }
}
