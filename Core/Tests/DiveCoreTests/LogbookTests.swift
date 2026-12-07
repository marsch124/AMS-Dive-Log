import XCTest
@testable import DiveCore

final class LogbookTests: XCTestCase {
    let data = Sample.data

    func testNextNumberIsOneMoreThanTheHighestWritten() {
        XCTAssertEqual(LogbookRules.nextNumber(in: data, diverID: Sample.erik), "2381")
        XCTAssertEqual(LogbookRules.nextNumber(in: data, diverID: Sample.maria), "613")
        // Going on through an old book: one more than the number just typed.
        XCTAssertEqual(LogbookRules.nextNumber(in: data, diverID: Sample.erik, after: "1412"), "1413")
    }

    func testNewDiveStartsFromLastDiveOfTheSameWater() {
        let d = LogbookRules.newDive(in: data, diverID: Sample.erik, water: Water.home.rawValue, day: "2026-09-01")
        XCTAssertEqual(d.siteID, "site_harbour")           // the last home-water dive of Erik is the harbour dive of 2 June
        XCTAssertEqual(d.ticks, ["drysuit"])
        XCTAssertEqual(d.parts.count, 1)
        XCTAssertEqual(d.parts[0].number, "2381")
        XCTAssertEqual(d.parts[0].gases.first?.o2, 21)
        XCTAssertEqual(d.parts[0].gases.first?.endBar, 0)   // the end pressure is never copied
        XCTAssertEqual(d.parts[0].maxDepth, 0)
        XCTAssertEqual(d.day, "2026-09-01")
        // No water chosen yet: it follows the very last dive.
        XCTAssertEqual(LogbookRules.newDive(in: data, diverID: Sample.erik, water: "", day: "2026-09-01").water, Water.tropical.rawValue)
    }

    func testPartnerPartCopiesWhatIsSharedByNature() {
        var main = DiverPart(diverID: Sample.erik); main.maxDepth = 30; main.minutes = 45
        var g = GasUse(); g.o2 = 32; g.endBar = 50; main.gases = [g]
        let p = LogbookRules.partnerPart(copying: main, partnerID: Sample.maria, in: data)
        XCTAssertEqual(p.diverID, Sample.maria)
        XCTAssertEqual(p.maxDepth, 30)
        XCTAssertEqual(p.gases.first?.o2, 32)
        XCTAssertEqual(p.gases.first?.endBar, 0)
        XCTAssertEqual(p.number, "613")
    }

    func testSearchAndFilters() {
        let idx = LogbookIndex(data)
        var f = LogbookFilter()
        f.query = "harbour"
        XCTAssertEqual(idx.rows(f, ownerID: Sample.erik, partnerID: Sample.maria).map(\.id).sorted(), ["dive_1998", "dive_2379"])
        f.query = "kvällsdyk"
        XCTAssertEqual(idx.rows(f, ownerID: Sample.erik, partnerID: Sample.maria).map(\.id), ["dive_2379"])
        f = LogbookFilter(); f.who = .partner
        XCTAssertTrue(idx.rows(f, ownerID: Sample.erik, partnerID: Sample.maria).allSatisfy { $0.parts.contains { $0.diverID == Sample.maria } })
        f = LogbookFilter(); f.waters = [Water.deep.rawValue]; f.ticks = ["cave"]
        XCTAssertEqual(Set(idx.rows(f, ownerID: Sample.erik, partnerID: Sample.maria).map(\.id)), ["dive_2378", "dive_cave"])
    }

    func testYearGroupsAndNumberWords() {
        let g = LogbookRules.yearGroups(data.divesNewestFirst)
        XCTAssertEqual(g.first?.year, "2026")
        XCTAssertEqual(g.first?.dives.count, 5)
        XCTAssertEqual(LogbookRules.numberWords(written: "410", byDate: 410), "410")
        XCTAssertEqual(LogbookRules.numberWords(written: "412", byDate: 410), "412 (410 by date)")
        XCTAssertEqual(LogbookRules.numberWords(written: "", byDate: 7), "7 by date")
    }

    func testOnlyCheckableFieldsCanBeMarked() {
        var m = Meta()
        LogbookRules.addToCheck(&m, ["depth", "depth", "nonsense", "minutes"])
        XCTAssertEqual(m.toCheck, ["depth", "minutes"])
    }

    func testMissingNamesWhatIsLacking() {
        var d = Dive(); d.day = "2026-01-01"
        XCTAssertEqual(LogbookRules.missing(d, place: ""), ["the place", "max depth", "dive time", "gas, conditions or notes"])
        var p = DiverPart(diverID: "x"); p.maxDepth = 10; p.minutes = 30; d.parts = [p]; d.notes = "ok"
        XCTAssertEqual(LogbookRules.missing(d, place: "Pier"), [])
    }
}
