import XCTest
@testable import DiveCore

final class Numbers010Tests: XCTestCase {
    // Invented little logbook: two divers' worth of what the rules need.
    private func dive(_ id: String, _ day: String, _ time: String = "", site: String = "", depth: Double = 0, minutes: Double = 0, number: String = "", temp: Double? = nil, gas: GasUse? = nil) -> Dive {
        var d = Dive(); d.id = id; d.day = day; d.timeIn = time; d.siteID = site; d.waterTemp = temp
        var p = DiverPart(diverID: "me"); p.maxDepth = depth; p.minutes = minutes; p.number = number
        if let gas { p.gases = [gas] }
        d.parts = [p]
        return d
    }
    private func data(_ dives: [Dive]) -> AppData {
        var a = AppData()
        var me = Diver(); me.id = "me"; me.isOwner = true; me.name = "Erik Testsson"
        a.divers = [me]; a.dives = dives
        return a
    }

    func testDrawnProfileShape() {
        let deep = DrawnProfile.points(maxDepth: 30, minutes: 40)!
        XCTAssertEqual(deep.first, DrawnPoint(0, 0))
        XCTAssertEqual(deep.last, DrawnPoint(40, 0))
        XCTAssertEqual(deep.map(\.depth).max(), 30)
        let stop = deep.filter { $0.depth == 5 }
        XCTAssertEqual(stop.count, 2)
        XCTAssertEqual(stop[1].minute - stop[0].minute, 3, accuracy: 0.001)
        XCTAssertNil(DrawnProfile.points(maxDepth: 8, minutes: 30)!.first { $0.depth == 5 })   // no stop at 10 m or less
        XCTAssertNil(DrawnProfile.points(maxDepth: 0, minutes: 30))
        let squeezed = DrawnProfile.points(maxDepth: 40, minutes: 10)!                          // too short for the full shape
        XCTAssertEqual(squeezed.last?.minute ?? 0, 10, accuracy: 0.001)
        XCTAssertEqual(zip(squeezed, squeezed.dropFirst()).allSatisfy { $0.minute <= $1.minute }, true)
    }

    func testSurfaceInterval() {
        let a = data([dive("a", "2020-05-01", "09:00", minutes: 40, number: "1203"), dive("b", "2020-05-01", "10:52"),
                      dive("c", "2020-05-02", "08:00", minutes: 30), dive("d", "2020-05-02"), dive("e", "2020-05-03", "09:00", minutes: 60), dive("f", "2020-05-03", "09:30")])
        let s = SurfaceIntervalRules.all(a, diverID: "me")
        XCTAssertEqual(s["b"]?.minutes, 72)
        XCTAssertEqual(s["b"]?.sentence, "Surface interval 1 h 12 min after dive 1 203")
        XCTAssertNil(s["d"])        // no time in
        XCTAssertNil(s["f"])        // negative: typed wrong, never shown
        XCTAssertNil(s["a"])
        XCTAssertTrue(SurfaceIntervalRules.all(data([dive("x", "2020-05", "09:00", minutes: 30), dive("y", "2020-05", "11:00")]), diverID: "me").isEmpty)  // partial day
    }

    func testSameAsLast() {
        var g = GasUse(); g.o2 = 32; g.litres = 12; g.startBar = 200; g.endBar = 50
        var last = dive("last", "2020-06-01", "10:00", site: "s1", depth: 20, minutes: 40, number: "7", gas: g)
        last.tripID = "t1"; last.water = "tropical"; last.buddyIDs = ["b1"]; last.parts[0].suit = "5 mm"; last.parts[0].weightKg = 6
        let older = dive("older", "2019-01-01", site: "s0", depth: 10, minutes: 20)
        let new = Dive()
        let out = SameAsLast.applied(to: new, in: data([older, last]), diverID: "me")!
        XCTAssertEqual(out.siteID, "s1"); XCTAssertEqual(out.tripID, "t1"); XCTAssertEqual(out.water, "tropical"); XCTAssertEqual(out.buddyIDs, ["b1"])
        XCTAssertEqual(out.parts[0].gases.first?.o2, 32); XCTAssertEqual(out.parts[0].gases.first?.endBar, 0)
        XCTAssertEqual(out.parts[0].suit, "5 mm"); XCTAssertEqual(out.parts[0].weightKg, 6)
        XCTAssertEqual(out.parts[0].maxDepth, 0); XCTAssertEqual(out.parts[0].number, "")
        XCTAssertNil(SameAsLast.applied(to: new, in: data([]), diverID: "me"))
    }

    func testOnThisDayLine() {
        XCTAssertEqual(OnThisDayRules.line([dive("a", "2003-03-04"), dive("b", "1994-03-04"), dive("c", "2003-03-04")]), "3 dives · 1994, 2003")
        XCTAssertEqual(OnThisDayRules.line([dive("a", "1994-03-04")]), "1 dive · 1994")
        // Only full dates count: a month-only dive is never "on this day".
        XCTAssertTrue(Numbers.onThisDay(data([dive("m", "1999-03")]), today: "2026-03-04").isEmpty)
    }

    func testSacTrendMedianPerYear() {
        func g(_ start: Double, _ end: Double) -> GasUse { var x = GasUse(); x.litres = 10; x.startBar = start; x.endBar = end; return x }
        // 10 l x 100 bar = 1000 l over 50 min at 20 m (3 bar) is about 6.7 l/min; a typed 15 beats a calculation.
        var typed = dive("t", "2001-01-01", depth: 20, minutes: 50, gas: g(200, 100)); typed.parts[0].avgDepth = 20; typed.parts[0].sacTyped = 15
        var calc = dive("c", "2001-02-01", depth: 20, minutes: 50, gas: g(200, 100)); calc.parts[0].avgDepth = 20
        var calc2 = dive("c2", "2001-03-01", depth: 20, minutes: 50, gas: g(200, 100)); calc2.parts[0].avgDepth = 20
        let y = SacTrend.byYear(data([typed, calc, calc2, dive("none", "2002-01-01", depth: 10, minutes: 20)]), diverID: "me")
        XCTAssertEqual(y.count, 1)
        XCTAssertEqual(y[0].dives, 3)
        XCTAssertEqual(y[0].median, 1000.0 / 50 / 3, accuracy: 0.01)
        XCTAssertEqual(SacTrend.median([1, 5, 3, 9]), 4)
    }

    func testHoursPerDecadeKeepScubaAndFreeApart() {
        var s = FreeSession(); s.id = "fs"; s.diverID = "me"; s.day = "1995-05-05"
        var f = FreeDive(); f.discipline = "STA"; f.seconds = 300; s.dives = [f]
        var dry = s; dry.id = "dry"; dry.kind = SessionKind.dry.rawValue
        var a = data([dive("a", "1994-01-01", minutes: 60), dive("b", "2004-01-01", minutes: 30), dive("c", "1999", minutes: 30)])
        a.sessions = [s, dry]
        let r = HoursRules.rows(a, diverID: "me")
        XCTAssertEqual(r.total.scubaMinutes, 120); XCTAssertEqual(r.total.freeSeconds, 300)
        XCTAssertEqual(r.decades.map(\.label), ["1990s", "2000s"])
        XCTAssertEqual(r.decades[0].scubaMinutes, 90); XCTAssertEqual(r.decades[0].freeSeconds, 300)
    }

    func testYearReview() {
        var a = data([dive("a", "2019-05-01", site: "s1", depth: 20, minutes: 30), dive("b", "2020-06-01", site: "s1", depth: 35, minutes: 45), dive("c", "2020-07-01", site: "s2", depth: 10, minutes: 50)])
        var s1 = Site(); s1.id = "s1"; s1.name = "Reef"; s1.country = "Egypt"; var s2 = Site(); s2.id = "s2"; s2.name = "Wall"; s2.country = "Egypt"
        a.sites = [s1, s2]
        a.dives[2].starred = true
        var photo = FileRef(); photo.id = "ph"; a.files = [photo]; a.dives[2].photoFileIDs = ["ph"]
        let r = YearReviewRules.of(a, diverID: "me", year: 2020)
        XCTAssertEqual(r.dives, 2); XCTAssertEqual(r.minutes, 95); XCTAssertEqual(r.deepest, 35); XCTAssertEqual(r.deepestDiveID, "b")
        XCTAssertEqual(r.newSites, ["Wall"])            // Reef was new in 2019
        XCTAssertEqual(r.countries, ["Egypt"]); XCTAssertEqual(r.bestPhotoFileID, "ph")
        XCTAssertEqual(YearReviewRules.years(a, diverID: "me"), [2020, 2019])
        XCTAssertEqual(YearReviewRules.boardYear(today: "2027-01-09"), 2026)
        XCTAssertNil(YearReviewRules.boardYear(today: "2027-02-09"))
    }

    func testWorldMapOnlyPlacedSitesByFirstDecade() {
        var a = data([dive("a", "1994-01-01", site: "s1"), dive("b", "2012-01-01", site: "s1"), dive("c", "2012-01-01", site: "s2"), dive("d", "2012-01-01", site: "s3")])
        var s1 = Site(); s1.id = "s1"; s1.name = "A"; s1.latitude = 10; s1.longitude = 20
        var s2 = Site(); s2.id = "s2"; s2.name = "B"; s2.latitude = 30; s2.longitude = 40
        var s3 = Site(); s3.id = "s3"; s3.name = "C"      // no position
        a.sites = [s1, s2, s3]
        let w = WorldMapRules.sites(a, diverID: "me")
        XCTAssertEqual(w.map(\.id), ["s1", "s2"])
        XCTAssertEqual(w[0].decade, "1990s"); XCTAssertEqual(w[0].dives, 2)
        XCTAssertEqual(WorldMapRules.legend(w).map(\.decade), ["1990s", "2010s"])
    }

    func testSiteMonths() {
        let a = data([dive("a", "2010-07-01", site: "s", temp: 18), dive("b", "2012-07-09", site: "s", temp: 24), dive("c", "2013", site: "s", temp: 5), dive("d", "2013-01", site: "s")])
        let m = SiteMonthsRules.months(siteID: "s", in: a)
        XCTAssertEqual(m.count, 12)
        XCTAssertEqual(m[6].dives, 2); XCTAssertEqual(m[6].tempText, "18–24 °C")
        XCTAssertEqual(m[0].dives, 1); XCTAssertEqual(m.map(\.dives).reduce(0, +), 3)   // the year-only dive is left out
    }

    func testBestCurveSteps() {
        func session(_ id: String, _ day: String, _ depth: Double, unclean: Bool = false) -> FreeSession {
            var s = FreeSession(); s.id = id; s.diverID = "me"; s.day = day
            var f = FreeDive(); f.discipline = "CWT"; f.depth = depth; f.unclean = unclean; s.dives = [f]
            return s
        }
        var a = data([])
        a.sessions = [session("1", "2019-01-01", 20), session("2", "2019-06-01", 15), session("3", "2020-01-01", 30, unclean: true), session("4", "2020-02-01", 25), session("5", "2020", 40)]
        let s = BestCurve.steps(a, diverID: "me", discipline: "CWT")
        XCTAssertEqual(s.map(\.value), [20, 25])
        XCTAssertEqual(BestCurve.disciplines(a, diverID: "me"), ["CWT"])
    }

    func testCheckWalkQueue() {
        var a = dive("a", "2000-01-01"); a.meta.toCheck = ["depth"]
        var b = dive("b", "1990-01-01"); b.meta.toCheck = ["day"]
        var c = dive("c", "1980-01-01"); c.meta.toCheck = ["day"]; c.scan.bookID = "bk"; c.scan.page = 2
        let ok = dive("ok", "1970-01-01")
        XCTAssertEqual(CheckWalk.queue(data([a, b, c, ok])), ["c", "b", "a"])
        XCTAssertEqual(CheckWalk.counter(index: 11, of: 327), "12 of 327")
    }

    func testSearchFindsGroupsAndIsFastWith3000Dives() {
        var dives: [Dive] = []
        for i in 0..<3000 { var d = dive("d\(i)", "20\(10 + i % 15)-0\(1 + i % 9)-1\(i % 9)", site: "s\(i % 40)", depth: 20, minutes: 40, number: String(i + 1)); d.notes = i == 2500 ? "saw a manta over the wall" : "ok"; dives.append(d) }
        var a = data(dives)
        var site = Site(); site.id = "s5"; site.name = "Manta Point"; a.sites = [site]
        var sp = Species(); sp.id = "sp"; sp.name = "Manta ray"; a.species = [sp]
        let built = Date()
        let index = SearchIndex(a)
        print("INDEX BUILD", Date().timeIntervalSince(built))
        let start = Date()
        let groups = index.search("manta")
        XCTAssertLessThan(Date().timeIntervalSince(start), 0.5)
        XCTAssertEqual(groups.map(\.kind), [.dive, .site, .life])
        XCTAssertEqual(groups[0].total, 76)                       // the one with the note, and the 75 at the site called Manta Point
        XCTAssertEqual(index.search("manta wall").first?.total, 1)  // every word must be there
        XCTAssertEqual(index.search("2501").first?.kind, .dive)     // a dive is found by its number
    }

    func testClassicLogPage() {
        var a = data([dive("a", "2020-05-01", "09:00", site: "s", depth: 30, minutes: 40, number: "12")])
        var site = Site(); site.id = "s"; site.name = "Reef"; site.country = "Egypt"; a.sites = [site]
        var buddy = Contact(); buddy.id = "bd"; buddy.name = "Maria Testsson"; a.contacts = [buddy]
        var sig = FileRef(); sig.id = "sg"; sig.caption = "Buddy signature"; a.files = [sig]
        a.dives[0].buddyIDs = ["bd"]; a.dives[0].signatureFileIDs = ["sg"]; a.dives[0].notes = "Calm"
        let p = ClassicLogRules.page(a, diveID: "a")!
        XCTAssertEqual(p.number, "12"); XCTAssertEqual(p.place, "Reef, Egypt"); XCTAssertEqual(p.buddy, "Maria Testsson")
        XCTAssertEqual(p.signatureFileID, "sg"); XCTAssertEqual(p.rows.first { $0.label == "Max depth" }?.value, "30 m")
        XCTAssertNil(ClassicLogRules.page(a, diveID: "nope"))
        let doc = ClassicLogRules.document(a, diveID: "a")
        XCTAssertEqual(doc.pages.count, 1)
        XCTAssertEqual(doc.pages[0].blocks.first?.heading, "Dive No. 12")
        XCTAssertEqual(doc.pages[0].blocks.last?.heading, "Signature")
        XCTAssertEqual(doc.pages[0].blocks.last?.fileIDs, ["sg"])
    }
}
