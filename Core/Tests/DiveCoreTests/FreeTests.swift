import XCTest
@testable import DiveCore

final class FreeTests: XCTestCase {
    private func fd(_ d: Discipline, depth: Double = 0, distance: Double = 0, seconds: Double = 0, event: String = "") -> FreeDive {
        var f = FreeDive(); f.discipline = d.rawValue; f.depth = depth; f.distance = distance; f.seconds = seconds; f.event = event; return f
    }

    func testBestDiveAndRowLine() {
        var s = FreeSession(); s.kind = "depth"
        s.dives = [fd(.FIM, depth: 18, seconds: 70), fd(.CWT, depth: 27, seconds: 95), fd(.CWT, depth: 40, event: "lmc")]
        XCTAssertEqual(FreeRules.bestText(of: s), "CWT 27 m")   // the shaky dive never counts
        XCTAssertEqual(FreeRules.rowLine(s), "Best CWT 27 m · 3 dives")
        var st = FreeSession(); st.kind = "static"; st.dives = [fd(.STA, seconds: 250), fd(.STA, seconds: 312)]
        XCTAssertEqual(FreeRules.bestText(of: st), "STA 5:12")
        XCTAssertEqual(FreeRules.rowLine(FreeSession()), "No dives yet")
        var dry = FreeSession(); dry.kind = "dry"; var f = FreeDive(); f.seconds = 2700; dry.dives = [f]
        XCTAssertEqual(FreeRules.rowLine(dry), "45 min · 1 dive")
    }

    func testYearGroupsNewestFirstAndFilters() {
        let d = Sample.data
        let all = FreeRules.sessions(d, meID: Sample.erik, partnerID: Sample.maria)
        XCTAssertEqual(all.first?.id, "free_1")
        XCTAssertEqual(FreeRules.sessions(d, kind: "pool", meID: Sample.erik, partnerID: Sample.maria).count, 1)
        XCTAssertEqual(FreeRules.sessions(d, who: .partner, meID: Sample.erik, partnerID: Sample.maria).count, 0)
        let g = FreeRules.byYear(all)
        XCTAssertEqual(g.count, 1)
        XCTAssertEqual(FreeRules.yearHeading(g[0]), "2026 · 4 sessions")
    }

    func testNextDiveStartsFromTheLast() {
        var last = fd(.CWT, depth: 30, seconds: 90); last.mind = 4; last.unclean = true; last.event = "lmc"; last.contractionsAt = 20
        let n = FreeRules.nextDive(after: last, kind: .depth)
        XCTAssertEqual(n.discipline, "CWT"); XCTAssertEqual(n.depth, 30)
        XCTAssertEqual(n.seconds, 0); XCTAssertEqual(n.mind, 0); XCTAssertFalse(n.unclean); XCTAssertEqual(n.event, "")
        XCTAssertEqual(FreeRules.nextDive(after: nil, kind: .staticHold).discipline, "STA")
        XCTAssertTrue(FreeRules.isBlank(FreeRules.nextDive(after: nil, kind: .depth))); XCTAssertFalse(FreeRules.isBlank(last))
    }

    func testPlanProgressAndDays() {
        let plan = Sample.data.plans[0]
        XCTAssertEqual(FreeRules.progress(plan), FreeRules.Progress(done: 2, total: 5))
        XCTAssertEqual(FreeRules.progress(plan).text, "2 of 5 done")
        XCTAssertEqual(FreeRules.day(of: plan.weeks[1].sessions[1], weekIndex: 1, plan: plan), "2026-03-11")
        XCTAssertEqual(FreeRules.kind(of: "Pool: 3 × static"), .pool)
        XCTAssertEqual(FreeRules.kind(of: "CO2 table, dry"), .dry)
        let s = FreeRules.session(from: plan.weeks[0].sessions[1], weekIndex: 0, plan: plan, diverID: Sample.erik, last: nil)
        XCTAssertEqual(s.day, "2026-03-04"); XCTAssertEqual(s.planID, plan.weeks[0].sessions[1].id)
        let done = FreeRules.markDone(plannedID: plan.weeks[1].sessions[0].id, in: [plan])
        XCTAssertEqual(done.map(FreeRules.progress)?.done, 3)
    }

    func testPointsCalculatedOrChanged() {
        var s = CompStart(); s.discipline = "STA"; s.reached = 296; s.card = "white"; s.points = 59.2
        XCTAssertTrue(FreeRules.pointsAreCalculated(s))
        s.points = 60
        XCTAssertFalse(FreeRules.pointsAreCalculated(s))
        XCTAssertEqual(FreeRules.reminderID(for: "free_1"), "rem_free_1")
    }

    func testDraftsAreNeverCountedAndOldEmptyOnesAreFound() {
        var a = AppData()
        var draft = FreeSession(); draft.meta.origin = "plan-draft"; draft.meta.createdAt = Date().addingTimeInterval(-3 * 86400)
        var kept = FreeSession(); kept.meta.createdAt = Date()
        a.sessions = [draft, kept]
        XCTAssertEqual(a.liveSessions.map(\.id), [kept.id])
        XCTAssertEqual(FreeRules.staleDrafts(a), [draft.id])
    }
}
