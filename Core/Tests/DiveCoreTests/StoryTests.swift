import XCTest
@testable import DiveCore

final class StoryTests: XCTestCase {
    let data = Sample.data

    func testDivesTogetherWithAContact() {
        // Olle was the buddy on the mine dive and the cave dive; the dive centre was on the Examplia dive.
        XCTAssertEqual(StoryRules.divesTogether(contactID: "person_olle", in: data).map(\.id), ["dive_2378", "dive_cave"])
        XCTAssertEqual(StoryRules.togetherFacts(contactID: "person_olle", in: data).first, "2013-03-02")
        XCTAssertEqual(StoryRules.divesTogether(contactID: "person_centre", in: data).map(\.id), ["dive_2380"])
        XCTAssertTrue(StoryRules.divesTogether(contactID: "", in: data).isEmpty)
        XCTAssertEqual(StoryRules.togetherCounts(data)["person_olle"], 2)
        XCTAssertEqual(StoryRules.diveWord(1), "1 dive")
        XCTAssertEqual(StoryRules.diveWord(1021), "1 021 dives")
    }

    func testDivesAtASite() {
        let f = StoryRules.siteFacts("site_harbour", in: data)
        XCTAssertEqual(f.count, 2)
        XCTAssertEqual(f.first, "1998-07-11")
        XCTAssertEqual(f.last, "2026-06-02")
        XCTAssertEqual(f.deepest, 18)
        XCTAssertEqual(StoryRules.diveCounts(bySite: data)["site_coral"], 1)
        let groups = StoryRules.sitesByCountry(data.live(data.sites))
        XCTAssertEqual(groups.map(\.country), ["Examplia", "Sweden"])
    }

    func testTripTotals() {
        var a = data
        // The Examplia trip holds the dive of 14 Aug; the sea dive of 7 Dec 2012 is outside its days.
        a.dives[0].tripID = "trip_examplia"
        let t = StoryRules.tripTotals("trip_examplia", diverID: Sample.erik, in: a)
        XCTAssertEqual(t.dives, 1)
        XCTAssertEqual(t.deepest, 22)
        XCTAssertEqual(t.minutes, 54)
        let between = StoryRules.divesBetween("2026-08-10", "2026-08-20", notOn: "trip_examplia", in: a)
        XCTAssertTrue(between.isEmpty)
        XCTAssertEqual(StoryRules.divesBetween("2026-06-01", "2026-08-20", notOn: "trip_examplia", in: a).map(\.id), ["dive_2379"])
    }

    func testHighlightListHasStoriesFirstThenStars() {
        let list = StoryRules.highlightList(data)
        let stories = list.prefix { if case .story = $0 { true } else { false } }
        XCTAssertEqual(stories.count, 3)
        // The first dive of Erik carries a star by rule and joins by itself.
        let stars: [StarReason] = list.compactMap { if case .star(let r, _) = $0 { r } else { nil } }
        XCTAssertTrue(stars.contains { $0.diveID == "dive_first" })
        // Newest star first.
        let days = list.compactMap { e -> String? in if case .star(_, let d) = e { d.day } else { nil } }
        XCTAssertEqual(days, days.sorted(by: >))
    }

    func testLifeListFirstSightingAndSort() {
        let byFirst = StoryRules.lifeList(data)
        XCTAssertEqual(byFirst.first?.species.id, "sp_cod")
        let turtle = byFirst.first { $0.species.id == "sp_turtle" }
        XCTAssertEqual(turtle?.first?.id, "dive_2380")
        XCTAssertEqual(turtle?.seenOn, 1)
        XCTAssertEqual(StoryRules.lifeList(data, sort: .name).map(\.species.name), ["Cod", "Eagle ray", "Green turtle"])
        XCTAssertEqual(StoryRules.lifeList(data, search: "gadus").map(\.species.id), ["sp_cod"])
    }

    func testPeopleByRoleAndJournalSurvivesTheFile() throws {
        let groups = StoryRules.peopleByRole(data.live(data.contacts))
        XCTAssertEqual(groups.first?.title, "Buddies")
        var a = data
        var j = JournalEntry(); j.day = "2012-12"; j.text = "Linje lagd.\nTre stationer."
        a.highlights[0].journal = [j]
        let back = try JSONDecoder.app.decode(AppData.self, from: JSONEncoder.app.encode(a))
        XCTAssertEqual(back.highlights[0].journal.first?.text, "Linje lagd.\nTre stationer.")
    }
}
