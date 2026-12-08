import XCTest
import CoreGraphics
import ImageIO
@testable import DiveCore

final class Story010Tests: XCTestCase {
    func station(_ name: String, _ depth: Double, _ dist: Double) -> SurveyStation {
        var s = SurveyStation(); s.name = name; s.depth = depth; s.distance = dist; return s
    }

    func testSurveyTotalsAndMove() {
        let s = [station("S1", 4, 0), station("S2", 12.5, 30), station("S3", 9, 45.5)]
        XCTAssertEqual(Story010.totalPenetration(s), 75.5)
        XCTAssertEqual(Story010.deepest(s), 12.5)
        XCTAssertEqual(Story010.running(s), [0, 30, 75.5])
        XCTAssertEqual(Story010.moving(s, id: s[2].id, onto: s[0].id).map(\.name), ["S3", "S1", "S2"])
        XCTAssertEqual(Story010.moving(s, id: "x", onto: s[0].id).map(\.name), ["S1", "S2", "S3"])
        XCTAssertEqual(Story010.totalPenetration([]), 0)
    }

    func testNearTimeKeepsThreeHours() {
        let zone = TimeZone(identifier: "UTC")!
        let start = Day.localBounds("2026-06-02", in: zone)!.start
        let photos: [(id: String, date: Date)] = [("a", start.addingTimeInterval(8 * 3600)), ("b", start.addingTimeInterval(11 * 3600)), ("c", start.addingTimeInterval(14 * 3600 + 1))]
        let near = Story010.nearTime(photos, day: "2026-06-02", timeIn: "10:00", zone: zone)
        XCTAssertEqual(near.ids, ["a", "b"]); XCTAssertTrue(near.narrowed)
        XCTAssertEqual(Story010.nearTime(photos, day: "2026-06-02", timeIn: "", zone: zone).ids, ["a", "b", "c"])
        XCTAssertEqual(Story010.nearTime(photos, day: "2026-06-02", timeIn: "23:00", zone: zone).narrowed, false)
    }

    func testWallLeavesOutVideosAndRepeats() {
        var data = AppData()
        var p = FileRef(); p.id = "f1"; p.kind = "photo"; p.ext = "jpg"
        var v = FileRef(); v.id = "f2"; v.kind = "video"; v.ext = "mov"
        var q = FileRef(); q.id = "f3"; q.kind = "photo"; q.ext = "jpg"
        data.files = [p, v, q]
        var d = Dive(); d.photoFileIDs = ["f1", "f2"]
        XCTAssertEqual(Story010.wallIDs(dives: [d, d], own: ["f1", "f3"], in: data), ["f1", "f3"])
    }

    func testTaggedPhotosAndTagging() {
        var data = AppData()
        var a = FileRef(); a.id = "a"; a.kind = "photo"; a.day = "2020-01-02"
        var b = FileRef(); b.id = "b"; b.kind = "photo"; b.day = "2019-05-01"
        a = Story010.tagging(a, species: "sp1", on: true); b = Story010.tagging(b, species: "sp1", on: true)
        a = Story010.tagging(a, species: "sp1", on: true)
        XCTAssertEqual(a.speciesIDs, ["sp1"])
        data.files = [a, b]
        XCTAssertEqual(Story010.taggedPhotos(of: "sp1", in: data), ["b", "a"])
        XCTAssertEqual(Story010.tagging(a, species: "sp1", on: false).speciesIDs, [])
        XCTAssertEqual(Story010.taggedMap(data)["sp1"], ["b", "a"])
    }

    func testTimelineOrderPartialDaysFirst() {
        var data = AppData()
        var h = Highlight(); h.kind = "exploration"
        var j1 = JournalEntry(); j1.day = "2013-12-05"; j1.text = "Second"
        var j2 = JournalEntry(); j2.day = "2013-12"; j2.text = "First"
        var j3 = JournalEntry(); j3.day = "2013"; j3.text = "Year only"
        h.journal = [j1, j2, j3]
        var d = Dive(); d.id = "dv"; d.day = "2013-12-05"; d.timeIn = "09:00"
        data.dives = [d]; h.diveIDs = ["dv"]
        var m = FileRef(); m.id = "map1"; m.kind = "map"; m.day = "2013-12-01"
        data.files = [m]; h.fileIDs = ["map1"]
        let t = Story010.timeline(h, in: data)
        XCTAssertEqual(t.map(\.id), [j3.id, j2.id, "map1", j1.id, "dv"])
        XCTAssertTrue(Story010.isProject(h))
    }

    func testPaginateNeverSplitsAWord() {
        let text = String(repeating: "Alpha beta gamma. ", count: 40)
        let pages = Story010.paginate(text, maxChars: 100)
        XCTAssertGreaterThan(pages.count, 3)
        XCTAssertTrue(pages.allSatisfy { $0.count <= 100 })
        XCTAssertEqual(pages.joined(separator: " ").split(separator: " ").count, text.split(separator: " ").count)
        XCTAssertEqual(Story010.paginate("", maxChars: 100), [""])
    }

    func testGPSWrittenAndReadBack() {
        let ctx = CGContext(data: nil, width: 8, height: 8, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        ctx.setFillColor(CGColor(red: 0.1, green: 0.4, blue: 0.9, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        let out = NSMutableData()
        let dest = CGImageDestinationCreateWithData(out, "public.jpeg" as CFString, 1, nil)!
        CGImageDestinationAddImage(dest, ctx.makeImage()!, nil); CGImageDestinationFinalize(dest)
        XCTAssertNil(Story010.coordinate(data: out as Data))
        let tagged = Story010.addingGPS(to: out as Data, latitude: -33.8568, longitude: 151.2153)
        let c = Story010.coordinate(data: tagged)
        XCTAssertEqual(c?.lat ?? 0, -33.8568, accuracy: 0.0001)
        XCTAssertEqual(c?.lon ?? 0, 151.2153, accuracy: 0.0001)
    }
}
