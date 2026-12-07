import XCTest
@testable import DiveCore

final class ImportTests: XCTestCase {
    // MARK: record files

    private func fileData(_ build: (inout AppData) -> Void) throws -> AppData {
        var a = AppData(); build(&a)
        return try XCTUnwrap(ImportPlanner.read(try JSONEncoder.app.encode(a)))
    }
    private func dive(_ id: String, note: String, at: TimeInterval) -> Dive {
        var d = Dive(); d.id = id; d.day = "2025-08-12"; d.notes = note; d.meta = Meta(now: Date(timeIntervalSince1970: at)); return d
    }

    func testNewAndAlreadyHereAreCountedAndWordsAreSaid() throws {
        let file = try fileData { $0.dives = [dive("a", note: "x", at: 100), dive("b", note: "y", at: 100)]; var s = Site(); s.id = "s1"; s.name = "Wreck"; $0.sites = [s] }
        var here = AppData(); here.dives = [dive("a", note: "x", at: 100)]
        let plan = ImportPlanner.plan(file: file, here: here, fileName: "old.json", mark: "import-1")
        XCTAssertEqual(plan.inside, "2 dives, 1 dive site")
        XCTAssertEqual(plan.total.new, 2); XCTAssertEqual(plan.total.same, 1)
        XCTAssertEqual(plan.toWrite.dives.map(\.id), ["b"])
        XCTAssertEqual(plan.toWrite.dives[0].meta.origin, "old.json")
        XCTAssertTrue(plan.toWrite.dives[0].meta.importMark.hasPrefix("import-1|"))
    }

    func testRecordChangedHereAfterTheFilesVersionIsNeverOverwritten() throws {
        let file = try fileData { $0.dives = [dive("a", note: "from file", at: 100)] }
        var here = AppData(); here.dives = [dive("a", note: "typed here later", at: 500)]
        let plan = ImportPlanner.plan(file: file, here: here, fileName: "f.json", mark: "m")
        XCTAssertEqual(plan.total.kept, 1); XCTAssertEqual(plan.writes, 0)
        XCTAssertEqual(ImportPlanner.preview(plan.total), "0 new · 0 already here · 1 kept as they are here")
        XCTAssertTrue(ImportPlanner.summary(plan.total).contains("1 kept as they are here"))
    }

    func testImportedThenEditedIsKeptAndImportedThenUntouchedMayBeUpdated() throws {
        let v1 = try fileData { $0.dives = [dive("a", note: "v1", at: 100)] }
        var here = AppData()
        here.dives = ImportPlanner.plan(file: v1, here: here, fileName: "f.json", mark: "m1").toWrite.dives
        // A newer export of the same dive, and nobody changed it here: updated.
        let v2 = try fileData { $0.dives = [dive("a", note: "v2", at: 900)] }
        XCTAssertEqual(ImportPlanner.plan(file: v2, here: here, fileName: "f.json", mark: "m2").total.updated, 1)
        // Edited here: kept (even though its bookkeeping date is old).
        here.dives[0].notes = "my words"
        XCTAssertEqual(ImportPlanner.plan(file: v2, here: here, fileName: "f.json", mark: "m2").total.kept, 1)
        // The same file again: nothing twice.
        var again = AppData(); again.dives = ImportPlanner.plan(file: v1, here: again, fileName: "f.json", mark: "m1").toWrite.dives
        XCTAssertEqual(ImportPlanner.plan(file: v1, here: again, fileName: "f.json", mark: "m3").total.same, 1)
    }

    func testFileSaysGoneRemovesOnlyAnUntouchedImportedRecord() throws {
        let v1 = try fileData { $0.dives = [dive("a", note: "two dives that are one", at: 100), dive("b", note: "stays", at: 100)] }
        var here = AppData()
        here.dives = ImportPlanner.plan(file: v1, here: here, fileName: "f.json", mark: "m1").toWrite.dives
        var gone = dive("a", note: "two dives that are one", at: 900); gone.meta.deletedAt = Date(timeIntervalSince1970: 900)
        let v2 = try fileData { $0.dives = [gone] }
        let plan = ImportPlanner.plan(file: v2, here: here, fileName: "g.json", mark: "m2")
        XCTAssertEqual(plan.total.removed, 1); XCTAssertEqual(plan.writes, 1)
        XCTAssertTrue(plan.toWrite.dives[0].isRemoved)
        XCTAssertTrue(ImportPlanner.preview(plan.total).contains("1 to remove"))
        XCTAssertTrue(ImportPlanner.summary(plan.total).contains("1 removed"))
        // Changed here since the import: never removed by a file.
        here.dives[0].notes = "my words"
        XCTAssertEqual(ImportPlanner.plan(file: v2, here: here, fileName: "g.json", mark: "m3").total.removed, 0)
        // Typed here (never imported): never removed by a file.
        var typed = AppData(); typed.dives = [dive("a", note: "two dives that are one", at: 100)]
        XCTAssertEqual(ImportPlanner.plan(file: v2, here: typed, fileName: "g.json", mark: "m4").writes, 0)
    }

    func testUnreadableEntryIsSkippedAndCountedNotFatal() throws {
        let json = #"{"dives":[{"id":"ok","day":"2025-01-02"},{"id":"bad","day":7}]}"#
        let file = try XCTUnwrap(ImportPlanner.read(Data(json.utf8)))
        let plan = ImportPlanner.plan(file: file, here: AppData(), fileName: "x.json", mark: "m")
        XCTAssertEqual(plan.total.new, 1); XCTAssertEqual(plan.total.skipped, 1)
        XCTAssertNil(ImportPlanner.read(Data("not json".utf8)))
        XCTAssertNil(ImportPlanner.read(Data("[1,2]".utf8)))
    }

    func testHistoryRemembersByNameSizeOrContents() {
        let e = ImportHistoryEntry(name: "a.json", size: 10, sha: "abc", at: Date(timeIntervalSince1970: 5), kind: "file", mark: "m", added: 3, kept: 0, skipped: 0, summary: "")
        XCTAssertNotNil(ImportHistory.lastImport(of: "a.json", size: 10, sha: "zzz", kind: "file", in: [e]))
        XCTAssertNotNil(ImportHistory.lastImport(of: "renamed.json", size: 99, sha: "abc", kind: "file", in: [e]))
        XCTAssertNil(ImportHistory.lastImport(of: "b.json", size: 11, sha: "q", kind: "file", in: [e]))
    }

    // MARK: computer files

    static let uddf = """
    <?xml version="1.0" encoding="UTF-8"?>
    <uddf version="3.2.0" xmlns="http://www.streit.cc/uddf/3.2/"><generator><name>Invented</name></generator>
    <profiledata><repetitiongroup id="rg1">
      <dive id="d1"><informationbeforedive><datetime>2025-08-12T09:14:00</datetime><divenumber>7</divenumber><unknowntag>x</unknowntag></informationbeforedive>
        <samples>
          <waypoint><depth>0.0</depth><divetime>0</divetime><temperature>289.15</temperature></waypoint>
          <waypoint><depth>20.0</depth><divetime>300</divetime><temperature>283.15</temperature></waypoint>
          <waypoint><depth>40.0</depth><divetime>840</divetime><temperature>281.15</temperature></waypoint>
          <waypoint><depth>0.0</depth><divetime>4080</divetime></waypoint>
        </samples>
        <informationafterdive><greatestdepth>42.1</greatestdepth><diveduration>4080</diveduration></informationafterdive></dive>
      <dive id="d2"><informationbeforedive><datetime>2025-08-12T13:00:00</datetime></informationbeforedive>
        <samples><waypoint><depth>0</depth><divetime>0</divetime></waypoint><waypoint><depth>10</depth><divetime>600</divetime></waypoint><waypoint><depth>0</depth><divetime>1200</divetime></waypoint></samples></dive>
    </repetitiongroup></profiledata></uddf>
    """

    func testUddfIsReadWithKelvinAndSecondsAndUnknownTagsSkipped() {
        let dives = ComputerFile.parse(Data(Self.uddf.utf8))
        XCTAssertEqual(dives.count, 2)
        XCTAssertEqual(dives[0].day, "2025-08-12"); XCTAssertEqual(dives[0].time, "09:14")
        XCTAssertEqual(dives[0].maxDepth, 42.1); XCTAssertEqual(dives[0].minutes, 68)
        XCTAssertEqual(dives[0].temperature!, 8.0, accuracy: 0.01)
        XCTAssertEqual(dives[0].diveNumber, "7")
        // Without the after-dive block, depth and length come from the samples.
        XCTAssertEqual(dives[1].maxDepth, 10); XCTAssertEqual(dives[1].minutes, 20); XCTAssertEqual(dives[1].avgDepth, 5, accuracy: 0.01)
        XCTAssertEqual(dives[1].index, 1)
    }

    func testBrokenUddfKeepsWhatWasRead() {
        let cut = String(Self.uddf.prefix(Self.uddf.count - 300))
        XCTAssertEqual(ComputerFile.parse(Data(cut.utf8)).first?.maxDepth, 42.1)
        XCTAssertEqual(ComputerFile.parse(Data("hello".utf8)), [])
    }

    func testShearwaterCsvSamplesWithPreambleAndUnknownColumns() {
        let csv = """
        Dive Start,2025-08-13 08:05:00
        Time (sec),Depth,First Stop Depth,Average PPO2,Water Temp,Mystery
        0,0.0,0,0.21,18,1
        60,12.5,0,0.4,16,1
        120,30.2,0,0.6,12,x
        1800,0.0,0,0.21,15,1
        """
        let d = ComputerFile.parse(Data(csv.utf8), fileName: "dive.csv")
        XCTAssertEqual(d.count, 1)
        XCTAssertEqual(d[0].day, "2025-08-13"); XCTAssertEqual(d[0].time, "08:05")
        XCTAssertEqual(d[0].maxDepth, 30.2); XCTAssertEqual(d[0].minutes, 30)
        XCTAssertEqual(d[0].temperature!, 12, accuracy: 0.01)
    }

    func testShearwaterCsvInFeetAndListCsv() {
        let ft = "Time (sec),Depth (ft),Water Temp (F)\n0,0,70\n600,100,50\n1200,0,60\n"
        let d = ComputerFile.parse(Data(ft.utf8), fileName: "Shearwater_2024-05-01_10-30.csv")
        XCTAssertEqual(d[0].maxDepth, 30.5, accuracy: 0.05); XCTAssertEqual(d[0].day, "2024-05-01")
        let list = "#,StartTime,Duration (min),MaxDepth (m),AvgDepth (m)\n1,2025-06-01 10:00,45,28.4,15.2\n2,2025-06-01 14:00,50,18,9.5\n"
        let l = ComputerFile.parse(Data(list.utf8))
        XCTAssertEqual(l.count, 2); XCTAssertEqual(l[1].maxDepth, 18); XCTAssertEqual(l[0].time, "10:00"); XCTAssertEqual(l[1].index, 1)
    }

    private func logbook() -> AppData {
        var a = AppData()
        func d(_ id: String, _ time: String, _ depth: Double, _ min: Double) -> Dive {
            var x = Dive(); x.id = id; x.day = "2025-08-12"; x.timeIn = time
            var p = DiverPart(diverID: "erik"); p.maxDepth = depth; p.minutes = min; x.parts = [p]; return x
        }
        a.dives = [d("morning", "09:00", 0, 0), d("noon", "12:20", 0, 0), d("n1", "", 30, 45), d("n2", "", 18, 50)]
        return a
    }

    func testJoinByTimeWithinThirtyMinutes() {
        var c = ComputerDive(); c.day = "2025-08-12"; c.time = "09:14"; c.maxDepth = 42; c.minutes = 68
        XCTAssertEqual(DiveJoin.propose(c, diverID: "erik", in: logbook()), .match("morning"))
        XCTAssertEqual(DiveJoin.propose(c, diverID: "maria", in: logbook()), .none)
        c.time = "10:00"   // 60 minutes from the morning dive, no untimed dive near in depth and time
        XCTAssertEqual(DiveJoin.propose(c, diverID: "erik", in: logbook()), .none)
    }

    func testJoinWithoutLogbookTimeUsesDepthAndLengthAndAsksWhenEqual() {
        var c = ComputerDive(); c.day = "2025-08-12"; c.time = "15:00"; c.maxDepth = 29.5; c.minutes = 46
        XCTAssertEqual(DiveJoin.propose(c, diverID: "erik", in: logbook()), .match("n1"))
        var far = c; far.maxDepth = 60
        XCTAssertEqual(DiveJoin.propose(far, diverID: "erik", in: logbook()), .none)
        var twin = logbook(); twin.dives[3].parts[0].maxDepth = 30; twin.dives[3].parts[0].minutes = 45
        var e = c; e.maxDepth = 30; e.minutes = 45
        XCTAssertEqual(DiveJoin.propose(e, diverID: "erik", in: twin), .ambiguous(["n1", "n2"]))
        XCTAssertEqual(DiveJoin.propose(e, diverID: "erik", in: twin, taken: ["n1"]), .match("n2"))
    }

    func testTwoEquallyCloseTimesAsk() {
        var a = AppData()
        for (id, t) in [("x", "09:00"), ("y", "09:20")] { var d = Dive(); d.id = id; d.day = "2025-08-12"; d.timeIn = t; d.parts = [DiverPart(diverID: "erik")]; a.dives.append(d) }
        var c = ComputerDive(); c.day = "2025-08-12"; c.time = "09:10"
        XCTAssertEqual(DiveJoin.propose(c, diverID: "erik", in: a), .ambiguous(["x", "y"]))
    }

    func testFillOnlyEmptyFieldsAndFileReferences() {
        var c = ComputerDive(); c.day = "2025-08-12"; c.time = "09:14"; c.maxDepth = 42.1; c.minutes = 68; c.avgDepth = 21; c.temperature = 8
        var d = Dive(); var p = DiverPart(diverID: "erik"); p.maxDepth = 40; d.parts = [p]
        XCTAssertTrue(ComputerFill.apply(c, to: &d, diverID: "erik", fileRef: "file_1#1"))
        XCTAssertEqual(d.parts[0].maxDepth, 40)            // typed value stays
        XCTAssertEqual(d.parts[0].minutes, 68); XCTAssertEqual(d.parts[0].avgDepth, 21)
        XCTAssertEqual(d.timeIn, "09:14"); XCTAssertEqual(d.waterTemp, 8)
        XCTAssertFalse(ComputerFill.apply(c, to: &d, diverID: "erik", fileRef: "file_1#1"))   // nothing twice
        XCTAssertEqual(d.parts[0].computerFileIDs, ["file_1#1"])
        XCTAssertEqual(ImportFileRef.fileID(of: "file_1#1"), "file_1"); XCTAssertEqual(ImportFileRef.index(of: "file_1#1"), 1)
        XCTAssertEqual(ImportFileRef.index(of: "file_1"), 0)
        let n = ComputerFill.newDive(from: c, diverID: "erik", fileRef: "f", origin: "uddf", now: Date(timeIntervalSince1970: 9))
        XCTAssertFalse(n.meta.toCheck.isEmpty); XCTAssertEqual(n.parts[0].maxDepth, 42.1)
        XCTAssertEqual(ComputerFill.line(c), "12 Aug 2025 09:14 · 42.1 m · 1 h 8 min")
    }

    func testProfileSummaryAndSecondDiveOfAFile() throws {
        let p = try XCTUnwrap(ProfileReader.profile(Data(Self.uddf.utf8), ref: "file_1#0"))
        XCTAssertEqual(p.summary, "Max 42.1 m at minute 14, 68 minutes")   // 40 m sample at 14 min is the deepest sample; the summary uses the samples
    }

    // MARK: AMS Apnea

    static let apnea = #"""
    {"format":"ams-apnea-backup","db":{"current":"p1","people":[
      {"id":"p1","name":"Erik Testsson","sessions":[
        {"t":1786526400000,"type":"pb","hold":212,"marks":[95,130],"complete":true,"note":"calm"},
        {"t":1786612800000,"type":"co2","holds":[{"planned":60,"secs":62,"marks":[40],"done":true},{"planned":60,"secs":70,"marks":[],"done":true}],"feel":4},
        {"t":1786699200000,"type":"o2","holds":[]},
        {"type":"pb","hold":10},
        "garbage"]}]}}
    """#

    func testApneaBackupBecomesStaticSessionsWithStableIds() throws {
        let b = try XCTUnwrap(ApneaBackup.read(Data(Self.apnea.utf8)))
        XCTAssertEqual(b.people.map(\.name), ["Erik Testsson"])
        let r = b.sessions(of: "p1", for: "diver_erik")
        XCTAssertEqual(r.sessions.count, 2); XCTAssertEqual(r.skipped, 3)
        let s = r.sessions[0]
        XCTAssertEqual(s.kind, "static"); XCTAssertEqual(s.meta.origin, "AMS Apnea")
        XCTAssertEqual(s.dives.map(\.seconds), [212]); XCTAssertEqual(s.dives[0].contractionsAt, 95); XCTAssertEqual(s.dives[0].discipline, "STA")
        XCTAssertEqual(r.sessions[1].dives.map(\.seconds), [62, 70])
        // The same backup again: same ids, so nothing is added twice.
        var here = AppData(); here.sessions = ImportPlanner.plan(file: sessionsFile(r.sessions), here: here, fileName: "AMS Apnea", mark: "m").toWrite.sessions
        let again = b.sessions(of: "p1", for: "diver_erik").sessions
        XCTAssertEqual(again.map(\.id), r.sessions.map(\.id))
        let p2 = ImportPlanner.plan(file: sessionsFile(again), here: here, fileName: "AMS Apnea", mark: "m2")
        XCTAssertEqual(p2.total.new, 0); XCTAssertEqual(p2.total.same, 2)
        XCTAssertNil(ApneaBackup.read(Data(#"{"hello":1}"#.utf8)))
    }
    private func sessionsFile(_ s: [FreeSession]) -> AppData { var a = AppData(); a.sessions = s; return a }

    // MARK: wet notes

    func testWetNotesFindsTheNumbersThroughNoise() {
        let lines = ["Dive 2 381", "12.08.2025", "Ekenäs wreck", "in 09:40", "Max depth 32,4m", "Dive time 48 min", "200 → 60 bar", "12°C", "vis 5m"]
        let f = WetNotesRules.find(in: lines)
        XCTAssertEqual(f.day, "2025-08-12"); XCTAssertEqual(f.timeIn, "09:40")
        XCTAssertEqual(f.maxDepth, 32.4); XCTAssertEqual(f.minutes, 48)
        XCTAssertEqual(f.startBar, 200); XCTAssertEqual(f.endBar, 60); XCTAssertEqual(f.temperature, 12)
    }

    func testWetNotesOtherWritings() {
        let f = WetNotesRules.find(in: ["14 Aug 2026", "9.05", "18m", "55 min", "210-50", "14 C"], year: 2026)
        XCTAssertEqual(f.day, "2026-08-14"); XCTAssertEqual(f.timeIn, "09:05"); XCTAssertEqual(f.maxDepth, 18)
        XCTAssertEqual(f.minutes, 55); XCTAssertEqual(f.startBar, 210); XCTAssertEqual(f.endBar, 50); XCTAssertEqual(f.temperature, 14)
        XCTAssertEqual(WetNotesRules.find(in: ["nothing useful here"]), WetNotesFields())
    }

    func testImportListShowsEachFileOnce() {
        struct Row: Identifiable, Equatable { let id: String; let v: Int }
        var list: [Row] = []
        list = ImportList.put(Row(id: "a", v: 1), into: list)
        list = ImportList.put(Row(id: "b", v: 1), into: list)
        list = ImportList.put(Row(id: "a", v: 2), into: list)   // the same file read again
        XCTAssertEqual(list, [Row(id: "a", v: 2), Row(id: "b", v: 1)])
    }
}
