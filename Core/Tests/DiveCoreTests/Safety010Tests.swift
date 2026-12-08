import XCTest
@testable import DiveCore

final class Safety010Tests: XCTestCase {
    func testModOfNitrox() {
        XCTAssertEqual(GasMath.modShown(o2: 32), 33)          // 1.4 / 0.32 = 4.375 bar → 33.75 m
        XCTAssertEqual(GasMath.modShown(o2: 21, ppO2: 1.4), 56)
        XCTAssertEqual(GasMath.name(o2: 18, he: 45), "Trimix 18/45")
    }

    func testNoStopTimeOnAirIsInTheUsualRange() {
        let p30 = Buhlmann.plan(depth: 30, bottomMinutes: 10, gfLow: 1, gfHigh: 1)
        XCTAssertTrue((12...25).contains(p30.noStopMinutes), "30 m air no-stop \(p30.noStopMinutes)")
        let p18 = Buhlmann.plan(depth: 18, bottomMinutes: 10, gfLow: 1, gfHigh: 1)
        XCTAssertGreaterThan(p18.noStopMinutes, p30.noStopMinutes)
        XCTAssertFalse(p30.needsStops)
    }

    func testLongDeepDiveGetsStopsEndingAtThreeMetres() {
        let p = Buhlmann.plan(depth: 40, bottomMinutes: 30)
        XCTAssertTrue(p.needsStops)
        XCTAssertEqual(p.stops.last?.depth, 3)
        XCTAssertTrue(p.stops.allSatisfy { Int($0.depth) % 3 == 0 })
        XCTAssertGreaterThan(p.ascentMinutes, 40.0 / 9)
    }

    func testBreathTables() {
        let co2 = BreathTables.co2(best: 240)
        XCTAssertEqual(co2.map(\.hold), Array(repeating: 120, count: 8))
        XCTAssertEqual(co2.map(\.rest), [120, 105, 90, 75, 60, 45, 30, 15])
        let o2 = BreathTables.o2(best: 240)
        XCTAssertEqual(o2.first?.hold, 95); XCTAssertEqual(o2.last?.hold, 190)
        XCTAssertEqual(BreathTables.clock(125), "2:05")
    }

    func testEmergencyCardOnlyDuringTheTrip() {
        var t = Trip(); t.startDay = "2026-12-01"; t.endDay = "2026-12-10"; t.emergency.danPhone = "+00 000"
        XCTAssertEqual(EmergencyRules.current([t], today: "2026-12-05")?.id, t.id)
        XCTAssertNil(EmergencyRules.current([t], today: "2026-12-11"))
        var empty = t; empty.emergency = TripEmergency()
        XCTAssertNil(EmergencyRules.current([empty], today: "2026-12-05"))
        XCTAssertEqual(EmergencyRules.lines(t.emergency).first?.what, "DAN")
    }

    func testPreDiveListAndCopyReminder() {
        XCTAssertEqual(PreDiveRules.items(from: []).count, 5)
        let now = Date()
        XCTAssertTrue(CopyReminder.due(last: nil, now: now))
        XCTAssertFalse(CopyReminder.due(last: now.addingTimeInterval(-5 * 86_400), now: now))
        XCTAssertTrue(CopyReminder.due(last: now.addingTimeInterval(-40 * 86_400), now: now))
    }
}
