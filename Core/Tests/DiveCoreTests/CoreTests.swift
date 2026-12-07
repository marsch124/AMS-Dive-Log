import XCTest
@testable import DiveCore

final class CoreTests: XCTestCase {
    func testFileRoundTripKeepsEverything() throws {
        let a = Sample.data
        let bytes = try JSONEncoder.app.encode(a)
        let back = try JSONDecoder.app.decode(AppData.self, from: bytes)
        XCTAssertEqual(back, a)
        XCTAssertEqual(back.counts, a.counts)
    }
    func testMissingKeysReadAsDefaults() throws {
        let json = #"{"dives":[{"id":"d1","day":"2020-01-02"}],"format":1}"#
        let d = try JSONDecoder.app.decode(AppData.self, from: Data(json.utf8))
        XCTAssertEqual(d.dives.count, 1)
        XCTAssertEqual(d.dives[0].day, "2020-01-02")
        XCTAssertEqual(d.dives[0].parts, [])
    }
    func testUnreadableRecordIsKeptAsItIs() throws {
        let json = #"{"dives":[{"id":"d1","day":12},{"id":"d2","day":"2020"}]}"#
        let d = try JSONDecoder.app.decode(AppData.self, from: Data(json.utf8))
        XCTAssertEqual(d.dives.map(\.id), ["d2"])
        XCTAssertEqual(d.unreadableCount, 1)
        let again = try JSONDecoder.app.decode(AppData.self, from: JSONEncoder.app.encode(d))
        XCTAssertEqual(again.unreadableCount, 1)
    }
    func testMergeNewestWinsAndNothingIsDropped() {
        var a = AppData(), b = AppData()
        var x = Dive(); x.id = "x"; x.meta = Meta(now: Date(timeIntervalSince1970: 100)); x.notes = "old"
        var y = x; y.meta.modifiedAt = Date(timeIntervalSince1970: 200); y.notes = "new"
        var z = Dive(); z.id = "z"
        a.dives = [x]; b.dives = [y, z]
        XCTAssertEqual(AppData.merged(a, b).dives.map(\.notes), ["new", ""])
        XCTAssertEqual(AppData.merged(b, a).dives.first { $0.id == "x" }?.notes, "new")
    }
    func testCountByDateAndWrittenNumberAreSeparate() {
        let d = Sample.data
        let count = d.countByDate(of: Sample.erik)
        XCTAssertEqual(count["dive_first"], 1)
        XCTAssertEqual(count["dive_2380"], 9)
        XCTAssertEqual(d.part(d.dive("dive_2380")!, Sample.erik)?.number, "2380")
        XCTAssertEqual(d.divesTogether(Sample.erik, Sample.maria).count, 5)
    }
    func testCompleteness() {
        let d = Sample.data
        XCTAssertEqual(Completeness.of(d.dive("dive_first")!, place: d.placeName(d.dive("dive_first")!)), .skeleton)
        XCTAssertEqual(Completeness.of(d.dive("dive_1998")!, place: "Harbour wall"), .basic)
        XCTAssertEqual(Completeness.of(d.dive("dive_2380")!, place: "Coral wall"), .full)
    }
    func testAirUseIsWorkedOut() {
        var p = DiverPart(); p.minutes = 40; p.avgDepth = 10
        var g = GasUse(); g.litres = 12; g.startBar = 200; g.endBar = 100; p.gases = [g]
        XCTAssertEqual(Calc.sac(p)!, 15, accuracy: 0.01)
        p.sacTyped = 14
        XCTAssertEqual(Calc.sacShown(p)?.calculated, false)
        XCTAssertEqual(Calc.mixName(o2: 18, he: 45), "Tx 18/45")
        XCTAssertEqual(Calc.mod(o2: 32), 33)
    }
    func testPanelsFollowTheTicksAndNeverHideData() {
        var d = Dive(); d.water = "tropical"
        XCTAssertFalse(Panel.shown(for: d).contains(.deco))
        d.ticks = ["deco"]
        XCTAssertTrue(Panel.shown(for: d).contains(.deco))
        d.ticks = []; d.wreckName = "M/S Example"
        XCTAssertTrue(Panel.shown(for: d).contains(.wreck))
    }
    func testStars() {
        XCTAssertTrue(Milestones.isRound(2500)); XCTAssertFalse(Milestones.isRound(2380)); XCTAssertTrue(Milestones.isRound(250))
        let stars = Milestones.stars(in: Sample.data, diverID: Sample.erik).map(\.text)
        XCTAssertTrue(stars.contains("Erik's first dive"))
        XCTAssertTrue(stars.contains("Erik's first tropical dive"))
    }
    func testPersonalBestsAndPoints() {
        var d = Sample.data
        XCTAssertEqual(PersonalBests.everyDive(d, diverID: Sample.erik).first { $0.discipline == "CWT" }?.value, 27)
        XCTAssertEqual(PersonalBests.cleanTraining(d, diverID: Sample.erik).first { $0.discipline == "CWT" }?.value, 24)
        XCTAssertEqual(PersonalBests.competition(d, diverID: Sample.erik).map(\.discipline), ["STA"])
        d.sessions[2].dives[2].event = "blackout"
        XCTAssertEqual(PersonalBests.everyDive(d, diverID: Sample.erik).first { $0.discipline == "STA" }?.value, 250)
        XCTAssertEqual(AidaPoints.raw(discipline: "STA", reached: 296), 59.2)
        XCTAssertEqual(AidaPoints.final(d.competitions[0].starts[1]), 44)
        XCTAssertEqual(FreeFormat.time(312), "5:12")
    }
    func testDueAndTombstones() {
        let d = Sample.data
        XCTAssertTrue(DueRules.all(d).contains { $0.title == "Service: Regulator set 1" && $0.day == "2027-01-15" })
        var gone = d
        gone.dives[0].meta.deletedAt = Date(timeIntervalSince1970: 0)
        let b = DataGuard.blankOldTombstones(gone)
        XCTAssertTrue(b.changed)
        XCTAssertEqual(b.data.dives[0].notes, "")
        XCTAssertEqual(b.data.dives[0].id, d.dives[0].id)
        XCTAssertEqual(Num.grouped(2380), "2 380")
    }
    func testRestoreHoldsOnEveryDevice() {
        let copy = Sample.data
        var current = copy
        var extra = Dive(); extra.id = "later"; extra.meta = Meta(now: Date())
        current.dives.append(extra)
        let r = DataGuard.restored(copy: copy, current: current, by: "Erik")
        XCTAssertEqual(r.removed, 1)
        XCTAssertNotNil(r.data.dives.first { $0.id == "later" }?.meta.deletedAt)
    }

    func testCountWithNoun() {
        XCTAssertEqual(Num.count(1, "dive", "dives"), "1 dive")
        XCTAssertEqual(Num.count(0, "dive", "dives"), "0 dives")
        XCTAssertEqual(Num.count(2380, "dive", "dives"), "2 380 dives")
    }

    func testLocalDayBoundsUseTheGivenZone() {
        let tz = TimeZone(identifier: "America/Los_Angeles")!
        let b = Day.localBounds("2026-08-14", in: tz)!
        XCTAssertEqual(b.end.timeIntervalSince(b.start), 86400)
        XCTAssertEqual(Day.local(b.start.addingTimeInterval(60)).count, 10)
        XCTAssertEqual(b.start, ISO8601DateFormatter().date(from: "2026-08-14T07:00:00Z"))
    }

    func testPrintedPagesCarryNothingPrivate() {
        var a = Sample.data
        let secrets = ["SECRET-NEAR", "SECRET-SYMPTOM", "SECRET-ACTION", "SECRET-EVENT"]
        a.dives[0].parts[0].nearMiss.what = secrets[0]; a.dives[0].parts[0].nearMiss.learned = secrets[0]
        a.dives[0].parts[0].symptoms.what = secrets[1]; a.dives[0].parts[0].symptoms.action = secrets[2]
        if !a.sessions.isEmpty { a.sessions[0].dives.append({ var f = FreeDive(); f.eventNotes = secrets[3]; return f }()) }
        var docs = [PrintPlan.dive(a, id: a.dives[0].id), PrintPlan.logbook(a, diverID: Sample.erik), PrintPlan.certificates(a, diverID: Sample.erik), PrintPlan.career(a, diverID: Sample.erik)]
        docs += a.highlights.map { PrintPlan.highlight(a, id: $0.id) } + a.sites.map { PrintPlan.site(a, id: $0.id) }
        for doc in docs {
            let text = doc.pages.flatMap(\.blocks).flatMap { b in [b.heading, b.text] + b.rows.flatMap { [$0.label, $0.value] } + b.entries.flatMap { [$0.title, $0.subtitle, $0.text] + $0.rows.flatMap { [$0.label, $0.value] } } }.joined(separator: "\n")
            for secret in secrets { XCTAssertFalse(text.contains(secret), "\(doc.title) printed a private thing") }
        }
    }

    func testHighlightAndSitePrintNameTheirLinks() {
        let a = Sample.data
        let h = PrintPlan.highlight(a, id: "hl_cave")
        let rows = h.pages.flatMap(\.blocks).flatMap(\.rows)
        XCTAssertTrue(rows.contains { $0.label == "People" && $0.value == "Olle Exempel" })
        XCTAssertTrue(rows.contains { $0.label == "Sites" })
    }
}

final class ReviewFixTests: XCTestCase {
    /// Dives of one day without a time stand in the order of their numbers as written, not of their random ids.
    func testSameDayOrderFollowsTheWrittenNumber() {
        func dive(_ id: String, _ number: String) -> Dive {
            var d = Dive(); d.id = id; d.day = "1998-07-04"
            var p = DiverPart(); p.diverID = "e"; p.number = number; d.parts = [p]; return d
        }
        let keys = [dive("zz", "41"), dive("aa", "43"), dive("mm", "42")].sorted { DiveOrder.key($0) < DiveOrder.key($1) }
        XCTAssertEqual(keys.map(\.id), ["zz", "mm", "aa"])
    }
    /// The readable change lines never carry a medical note's words or what is inside a diver's part.
    func testChangeLinesKeepPrivateWordsOut() {
        var d1 = Dive(); d1.id = "d1"; var d2 = d1
        var p = DiverPart(); p.diverID = "e"; p.notes = "SECRETWORD"; d2.parts = [p]
        let line = ChangeLog.line(before: d1, after: d2, by: "Erik", device: "Mac")
        XCTAssertEqual(line?.changes.contains { $0.contains("SECRETWORD") }, false)
        XCTAssertEqual(line?.changes.contains("parts: changed"), true)
        XCTAssertEqual(Num.text(.infinity), "–")
        XCTAssertEqual(Num.minutes(.nan), "–")
    }
}

final class SparseFileTests: XCTestCase {
    /// A file from outside names "diver_owner": on import its dives belong to this logbook's owner.
    func testImportGivesOutsideDivesToTheOwner() {
        var file = AppData(); var d = Dive(); d.id = "dive_n_1"; d.day = "2020-05-01"
        var p = DiverPart(); p.diverID = ImportPlanner.ownerMark; p.number = "1383a"; d.parts = [p]; file.dives = [d]
        let plan = ImportPlanner.plan(file: file, here: Sample.data, fileName: "notion", mark: "m")
        XCTAssertEqual(plan.toWrite.dives.first?.parts.first?.diverID, Sample.erik)
    }

    /// A gas row carried over from the last dive, without pressures, does not make a dive "Full".
    func testCopiedGasRowIsNotFull() {
        var d = Dive(); d.day = "2026-08-14"
        var p = DiverPart(); p.maxDepth = 31; p.minutes = 47
        var g = GasUse(); g.litres = 12; p.gases = [g]; d.parts = [p]
        XCTAssertEqual(Completeness.of(d, place: "Coral wall"), .basic)
        d.parts[0].gases[0].startBar = 200
        XCTAssertEqual(Completeness.of(d, place: "Coral wall"), .full)
    }

    /// An empty field is not written; reading the file back gives exactly the same logbook.
    func testEmptyFieldsAreNotWrittenAndComeBackTheSame() throws {
        var d = Dive(); d.id = "dive_sparse"; d.day = "2026-08-14"
        let text = String(decoding: try JSONEncoder.line.encode(d), as: UTF8.self)
        XCTAssertTrue(text.contains("\"day\":\"2026-08-14\""))
        XCTAssertFalse(text.contains("\"notes\""), "an empty note must not be in the file")
        XCTAssertEqual(try JSONDecoder.app.decode(Dive.self, from: Data(text.utf8)), d)
        let whole = Sample.data
        XCTAssertEqual(try JSONDecoder.app.decode(AppData.self, from: try JSONEncoder.app.encode(whole)), whole)
    }
}

final class SpeedTests: XCTestCase {
    /// 3 000 dives: how long one save's work takes (read the file, merge, write it out twice).
    func testThreeThousandDivesSaveWork() throws {
        var data = Sample.data
        let base = data.dives[0]
        for i in 0..<3000 { var d = base; d.id = "speed_\(i)"; d.day = String(format: "20%02d-%02d-%02d", i % 25, i % 12 + 1, i % 28 + 1); d.notes = String(repeating: "Good dive with fine visibility. ", count: 6); data.dives.append(d) }
        let t0 = Date()
        let bytes = try JSONEncoder.app.encode(data)
        let t1 = Date()
        let back = try JSONDecoder.app.decode(AppData.self, from: bytes)
        let t2 = Date()
        let merged = AppData.merged(back, data)
        let t3 = Date()
        print(String(format: "SPEED bytes=%d encode=%.0f ms decode=%.0f ms merge=%.0f ms", bytes.count, t1.timeIntervalSince(t0) * 1000, t2.timeIntervalSince(t1) * 1000, t3.timeIntervalSince(t2) * 1000))
        XCTAssertEqual(merged.dives.count, data.dives.count)
        let t4 = Date(); _ = Milestones.starredDiveIDs(in: data); let t5 = Date(); _ = data.dives(of: Sample.erik); let t6 = Date()
        print(String(format: "SPEED stars=%.0f ms sortedDives=%.0f ms", t5.timeIntervalSince(t4) * 1000, t6.timeIntervalSince(t5) * 1000))
    }

    func testNoEndPressureMeansNoAirUse() {
        var g = GasUse(); g.o2 = 32; g.litres = 12; g.startBar = 200; g.endBar = 0
        var p = DiverPart(); p.minutes = 47; p.maxDepth = 31; p.gases = [g]
        XCTAssertNil(Calc.sac(p))
        XCTAssertEqual(Calc.pressureText(g), "from 200 bar")
        g.endBar = 50
        XCTAssertEqual(Calc.pressureText(g), "200 to 50 bar")
    }

    func testImportBringsFileEntriesOnlyWithTheirFolder() {
        var file = AppData(); var f = FileRef(); f.id = "file_x"; f.ext = "pdf"; f.kind = "scan"; file.files = [f]
        var b = ScanBook(); b.id = "book_x"; b.fileID = "file_x"; file.books = [b]
        XCTAssertEqual(ImportPlanner.plan(file: file, here: AppData(), fileName: "a.json", mark: "m").toWrite.files.count, 0)
        let p = ImportPlanner.plan(file: file, here: AppData(), fileName: "a.json", mark: "m", withFiles: true)
        XCTAssertEqual(p.toWrite.files.count, 1); XCTAssertEqual(p.toWrite.books.count, 1)
    }

    func testImportMapsOwnerAndPartnerOnPapersAndBooks() {
        var here = AppData(); var me = Diver(); me.id = "d_me"; me.isOwner = true; var her = Diver(); her.id = "d_her"; here.divers = [me, her]
        var file = AppData(); var c = Certificate(); c.diverID = ImportPlanner.partnerMark; file.certificates = [c]
        var b = ScanBook(); b.diverID = ImportPlanner.ownerMark; file.books = [b]
        let p = ImportPlanner.plan(file: file, here: here, fileName: "a.json", mark: "m")
        XCTAssertEqual(p.toWrite.certificates.first?.diverID, "d_her")
        XCTAssertEqual(p.toWrite.books.first?.diverID, "d_me")
    }

    func testImportLeavesOutPartnerPapersWithoutPartner() {
        var here = AppData(); var me = Diver(); me.id = "d_me"; me.isOwner = true; here.divers = [me]
        var file = AppData(); var c = Certificate(); c.diverID = ImportPlanner.partnerMark; file.certificates = [c]
        let p = ImportPlanner.plan(file: file, here: here, fileName: "a.json", mark: "m")
        XCTAssertTrue(p.toWrite.certificates.isEmpty)
    }
}
