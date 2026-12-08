import XCTest
@testable import DiveCore

final class MapSpotsTests: XCTestCase {
    private func dive(_ id: String, _ day: String) -> Dive {
        var d = Dive(); d.id = id; d.day = day; return d
    }

    func testSetSpotAndClamp() {
        var d = dive("a", "2013-03-02")
        XCTAssertNil(MapSpots.spot(d))
        MapSpots.set(&d, x: 0.25, y: 0.75, place: "Blue Hall")
        XCTAssertEqual(MapSpots.spot(d)?.x ?? -1, 0.25, accuracy: 0.0001)
        XCTAssertEqual(MapSpots.spot(d)?.y ?? -1, 0.75, accuracy: 0.0001)
        XCTAssertEqual(d.details[MapSpots.placeKey], "Blue Hall")
        MapSpots.set(&d, x: 1.7, y: -0.3)
        XCTAssertEqual(MapSpots.spot(d)?.x ?? -1, 1, accuracy: 0.0001)
        XCTAssertEqual(MapSpots.spot(d)?.y ?? -1, 0, accuracy: 0.0001)
        XCTAssertNil(d.details[MapSpots.placeKey], "a new spot without a name drops the old name")
    }

    func testClear() {
        var d = dive("a", "2013-03-02")
        MapSpots.set(&d, x: 0.5, y: 0.5, place: "Blue Hall")
        MapSpots.clear(&d)
        XCTAssertNil(MapSpots.spot(d))
        XCTAssertNil(d.details[MapSpots.placeKey])
    }

    func testPinsShareASpotAndNumberByFirstDive() {
        var late = dive("late", "2013-03-09"), early = dive("early", "2013-03-02"), near = dive("near", "2013-03-05"), far = dive("far", "2013-03-03")
        MapSpots.set(&late, x: 0.20, y: 0.20, place: "Blue Hall")
        MapSpots.set(&early, x: 0.60, y: 0.40, place: "Station 14")
        MapSpots.set(&near, x: 0.604, y: 0.404)           // within 0.01 of "early": same pin
        MapSpots.set(&far, x: 0.62, y: 0.40)              // 0.02 away: its own pin
        let pins = MapSpots.pins([late, early, near, far, dive("loose", "2013-03-01")])
        XCTAssertEqual(pins.map(\.number), [1, 2, 3])
        XCTAssertEqual(pins[0].diveIDs, ["early", "near"])
        XCTAssertEqual(pins[0].place, "Station 14")
        XCTAssertEqual(pins[1].diveIDs, ["far"])
        XCTAssertEqual(pins[2].diveIDs, ["late"])
    }

    func testKeepsPlaceOnlyForASmallNudge() {
        var d = dive("a", "2013-03-02")
        XCTAssertFalse(MapSpots.keepsPlace(d, x: 0.5, y: 0.5), "no spot yet")
        MapSpots.set(&d, x: 0.50, y: 0.50, place: "Blue Hall")
        XCTAssertTrue(MapSpots.keepsPlace(d, x: 0.53, y: 0.52))
        XCTAssertFalse(MapSpots.keepsPlace(d, x: 0.70, y: 0.50))
    }

    func testBadTextGivesNoSpot() {
        var d = dive("a", "2013-03-02")
        for bad in ["", "0.5", "left, right", "0.5, 0.5, 0.5", "1.5, 0.2", "-0.1, 0.2"] {
            d.details[MapSpots.spotKey] = bad
            XCTAssertNil(MapSpots.spot(d), bad)
        }
        d.details[MapSpots.spotKey] = " 0.2 , 0.8 "
        XCTAssertEqual(MapSpots.spot(d)?.y ?? -1, 0.8, accuracy: 0.0001)
    }
}

final class MapSpotsSummaryTests: XCTestCase {
    func testSummaryCountsProjectDivesOnceAndOnlyLiveOnes() {
        var data = AppData()
        var a = Dive(); a.id = "a"; MapSpots.set(&a, x: 0.2, y: 0.3)
        var b = Dive(); b.id = "b"
        data.dives = [a, b]
        var p1 = Highlight(); p1.kind = HighlightKind.exploration.rawValue; p1.diveIDs = ["a", "b", "gone"]
        var p2 = Highlight(); p2.kind = HighlightKind.exploration.rawValue; p2.diveIDs = ["a"]
        var story = Highlight(); story.kind = HighlightKind.record.rawValue; story.diveIDs = ["b"]
        data.highlights = [p1, p2, story]
        XCTAssertEqual(MapSpots.summary(data), .init(projects: 2, dives: 2, onMap: 1))
    }
}

final class MapSpots08Tests: XCTestCase {
    private func dive(_ id: String, _ day: String) -> Dive { var d = Dive(); d.id = id; d.day = day; return d }

    func testSummaryNamesTheProjectDivedLast() {
        var data = AppData()
        let a = dive("a", "2014-05-01"), b = dive("b", "2016-02-10"), c = dive("c", "")
        data.dives = [a, b, c]
        var p1 = Highlight(); p1.kind = HighlightKind.exploration.rawValue; p1.title = "Mol Balam"; p1.diveIDs = ["a", "c"]
        var p2 = Highlight(); p2.kind = HighlightKind.exploration.rawValue; p2.title = "Box Ek"; p2.diveIDs = ["b"]
        var p3 = Highlight(); p3.kind = HighlightKind.exploration.rawValue; p3.title = "Bil's Tigre"
        data.highlights = [p1, p2, p3]
        let s = MapSpots.summary(data)
        XCTAssertEqual(s.lastProject, "Box Ek")
        XCTAssertEqual(s.lastYear, "2016")
        data.highlights = [p3]
        XCTAssertNil(MapSpots.summary(data).lastProject, "no dated dive, no last project")
    }

    func testDivesAtPlaceGroupsByNameAcrossPins() {
        var x = dive("x", "2013-03-05"), y = dive("y", "2013-03-02"), z = dive("z", "2013-03-03"), w = dive("w", "2013-03-04")
        MapSpots.set(&x, x: 0.2, y: 0.2, place: "Blue Hall")
        MapSpots.set(&y, x: 0.7, y: 0.7, place: " blue hall ")   // another pin, same name
        MapSpots.set(&z, x: 0.2, y: 0.2, place: "Station 14")
        w.details[MapSpots.placeKey] = "Blue Hall"               // a name but no spot: not on the map
        let at = MapSpots.divesAt(place: "Blue Hall", in: [x, y, z, w])
        XCTAssertEqual(at.map(\.id), ["y", "x"])
        XCTAssertTrue(MapSpots.divesAt(place: "  ", in: [x, y]).isEmpty)
    }

    func testPhotoCountOnlyWhenThereAreSeveral() {
        XCTAssertEqual(MapSpots.photoCount(0, of: 3), "1 of 3")
        XCTAssertEqual(MapSpots.photoCount(5, of: 3), "3 of 3")
        XCTAssertEqual(MapSpots.photoCount(0, of: 1), "")
        XCTAssertEqual(MapSpots.photoCount(0, of: 0), "")
    }
}
