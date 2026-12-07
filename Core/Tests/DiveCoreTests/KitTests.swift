import XCTest
@testable import DiveCore

final class KitTests: XCTestCase {
    func testGasNeedIsPlainArithmetic() {
        // 20 L/min, 30 m (4 bar), 20 min at depth = 1 600 L; no stops: up 30 m at 9 m/min at 2.5 bar = 20 × 2.5 × 3.33
        let n = KitRules.gasNeed(maxDepth: 30, bottomMinutes: 20, stops: [], air: 20)
        XCTAssertEqual(n.bottom, 1600, accuracy: 0.01)
        XCTAssertEqual(n.ascent, 20 * 2.5 * (30.0 / 9), accuracy: 0.01)
        XCTAssertEqual(n.stops, 0)
        XCTAssertEqual(n.bar(cylinderLitres: 24)!, n.total / 24, accuracy: 0.001)
        XCTAssertEqual(KitRules.gasNeed(maxDepth: 30, bottomMinutes: 20, stops: [], air: 0).total, 0)
    }
    func testGasNeedWithStops() {
        var s = Stop(); s.depth = 6; s.minutes = 10
        let n = KitRules.gasNeed(maxDepth: 30, bottomMinutes: 10, stops: [s], air: 20)
        XCTAssertEqual(n.stops, 20 * 1.6 * 10, accuracy: 0.01)
        XCTAssertTrue(n.ascent > 0)
    }
    func testChecklistFromTemplateIsACleanCopy() {
        var t = KitRules.startingTemplates()[0]
        t.checklists[0].items[0].done = true
        let copy = KitRules.checklists(from: t)
        XCTAssertEqual(copy.count, t.checklists.count)
        XCTAssertFalse(copy[0].items[0].done)
        XCTAssertNotEqual(copy[0].id, t.checklists[0].id)
        XCTAssertEqual(copy[0].items.map(\.text), t.checklists[0].items.map(\.text))
        XCTAssertEqual(KitRules.daysBefore(of: copy[0]), 7)
    }
    func testChecklistWordsAndOrder() {
        XCTAssertEqual(KitRules.daysWords(7), "7 days before")
        XCTAssertEqual(KitRules.daysWords(1), "The evening before")
        XCTAssertEqual(KitRules.daysWords(0), "At the site")
        var a = Checklist(); a.title = "After the dive"
        var b = Checklist(); b.title = "One week before"
        var c = Checklist(); c.title = "Evening"; c.daysBefore = 1
        XCTAssertEqual(KitRules.ordered([a, c, b]).map(\.title), ["One week before", "Evening", "After the dive"])
    }
    func testGroupingDueThings() {
        func due(_ id: String, _ day: String) -> Due { Due(id: id, title: id, detail: "", day: day, kind: "reminder", linkID: id) }
        let g = KitRules.groupDue([due("c", "2027-06-01"), due("a", "2026-11-30"), due("b", "2027-01-15"), due("t", "2026-12-07")], today: "2026-12-07")
        XCTAssertEqual(g.overdue.map(\.id), ["a"])
        XCTAssertEqual(g.soon.map(\.id), ["t", "b"])
        XCTAssertEqual(g.later.map(\.id), ["c"])
    }
    func testRepeatingReminderMovesToItsNextDay() {
        var r = Reminder(); r.dueDay = "2026-12-01"; r.repeatMonths = 12
        XCTAssertEqual(KitRules.finished(r, today: "2026-12-07").dueDay, "2027-12-01")
        // long overdue: moves on until it lies after today
        r.dueDay = "2024-03-10"; r.repeatMonths = 12
        XCTAssertEqual(KitRules.nextDay(of: r, today: "2026-12-07"), "2027-03-10")
        r.repeatMonths = 0
        XCTAssertEqual(KitRules.finished(r, today: "2026-12-07").doneDay, "2026-12-07")
    }
    func testNotificationDayAndPrivateWords() {
        var r = Reminder(); r.dueDay = "2027-01-15"; r.remind = true; r.remindDays = 14; r.title = "Dive medical"; r.kind = "medical"
        XCTAssertEqual(KitRules.notifyDay(r), "2027-01-01")
        XCTAssertEqual(KitRules.notificationText(r), "A reminder from Dive Log")
        r.kind = "licence"; r.title = "Renew licence"
        XCTAssertEqual(KitRules.notificationText(r), "Renew licence")
        r.remind = false
        XCTAssertEqual(KitRules.notifyDay(r), "")
    }
    func testInWords() {
        XCTAssertEqual(KitRules.inWords("2026-12-19", today: "2026-12-07"), "in 12 days")
        XCTAssertEqual(KitRules.inWords("2026-12-08", today: "2026-12-07"), "tomorrow")
        XCTAssertEqual(KitRules.inWords("2026-12-07", today: "2026-12-07"), "today")
        XCTAssertEqual(KitRules.inWords("2026-12-02", today: "2026-12-07"), "5 days ago")
    }
    func testGearGroupsPutRetiredLast() {
        var a = Gear(); a.name = "Reg"; a.kind = "regulator"
        var b = Gear(); b.name = "Old reg"; b.kind = "regulator"; b.retired = true
        var c = Gear(); c.name = "Twin"; c.kind = "cylinder"
        let g = KitRules.gearGroups([b, c, a])
        XCTAssertEqual(g.map(\.title), ["Regulator", "Cylinder", "Retired"])
        XCTAssertEqual(KitRules.useWords(dives: 214, minutes: 186 * 60), "214 dives · 186 h")
    }
    func testSampleDueAndNextServiceDay() {
        let d = Sample.data
        let twin = d.gearItem("gear_twin")!
        XCTAssertEqual(KitRules.nextGearDay(twin)?.what, "Visual test")
        XCTAssertFalse(KitRules.groupDue(DueRules.all(d), today: "2026-12-07").isEmpty)
    }
    func testNewFieldsReadBackAndOldFilesStillRead() throws {
        var n = ServiceNote(); n.cost = 950; n.fileIDs = ["f1"]
        var g = Gear(); g.service = [n]
        let back = try JSONDecoder.app.decode(Gear.self, from: JSONEncoder.app.encode(g))
        XCTAssertEqual(back.service[0].cost, 950)
        let old = try JSONDecoder.app.decode(Gear.self, from: Data(#"{"id":"g","service":[{"id":"s","day":"2026-01-01"}]}"#.utf8))
        XCTAssertEqual(old.service[0].cost, 0)
    }
}
