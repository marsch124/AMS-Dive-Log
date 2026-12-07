import XCTest
@testable import DiveCore

final class PapersTests: XCTestCase {
    func testLadderIsInOrderOfLevelInSeparateLanes() {
        let a = Sample.data
        let erik = a.owner!.id
        let l = Papers.ladders(a, diverID: erik)
        XCTAssertEqual(l.map(\.kind), [.diver, .professional, .technical])
        XCTAssertEqual(l[0].steps.map(\.title), ["Open Water Diver", "Advanced Open Water Diver", "Rescue Diver"])
        XCTAssertEqual(l[0].steps.first?.year, "1991")
        XCTAssertEqual(l[1].steps.map(\.title), ["Divemaster", "Open Water Scuba Instructor"])
        // Cave (4) comes before trimix (5) although the stored step says the opposite.
        XCTAssertEqual(l[2].steps.map(\.title), ["Full Cave Diver", "Normoxic Trimix Diver"])
        // The partner has her own ladder.
        XCTAssertEqual(Papers.ladders(a, diverID: a.liveDivers.first { $0.id != erik }!.id)[0].steps.count, 2)
    }
    func testValidityOnADay() {
        var c = Certificate(); c.expiryDay = "2027-08-14"
        XCTAssertEqual(Papers.validity(c, on: "2027-08-14"), .valid(until: "2027-08-14"))
        XCTAssertEqual(Papers.validity(c, on: "2027-08-15"), .expired(on: "2027-08-14"))
        c.expiryDay = "2026"
        XCTAssertEqual(Papers.validity(c, on: "2026-12-31"), .valid(until: "2026"))
        XCTAssertEqual(Papers.validity(c, on: "2027-01-01"), .expired(on: "2026"))
        c.expiryDay = ""
        XCTAssertEqual(Papers.validity(c, on: "2099-01-01"), .noExpiry)
    }
    func testGroupsOfThePaperList() {
        let a = Sample.data
        let g = Papers.grouped(a, diverID: a.owner!.id)
        XCTAssertEqual(g.map(\.group), [.diving, .instructor, .other])
        XCTAssertEqual(g[2].papers.count, 3)
    }
    func testCareerTotalsByLevelAndYear() {
        let a = Sample.data
        let erik = a.owner!.id
        let byLevel = Papers.careerByLevel(a, diverID: erik)
        XCTAssertEqual(byLevel.first, Papers.LevelTotal(level: "Open Water Diver", students: 134, certifications: 121))
        XCTAssertEqual(byLevel.count, 2)
        let byYear = Papers.careerByYear(a, diverID: erik)
        XCTAssertEqual(byYear.map(\.year), ["2001", "2002", "2003"])
        XCTAssertEqual(byYear.map(\.students).reduce(0, +), Numbers.teaching(a, diverID: erik).students)
        XCTAssertEqual(Papers.timeline(a, diverID: erik).first?.year, "2008")
    }
}
