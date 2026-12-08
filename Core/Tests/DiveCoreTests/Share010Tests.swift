import XCTest
@testable import DiveCore

final class Share010Tests: XCTestCase {
    func make() -> (AppData, Diver, Diver, Dive) {
        var data = AppData()
        var erik = Diver(); erik.name = "Erik Testsson"; erik.isOwner = true
        var maria = Diver(); maria.name = "Maria Testsson"
        data.divers = [erik, maria]
        var d = Dive(); d.day = "2026-08-14"
        var a = DiverPart(); a.diverID = erik.id; a.maxDepth = 20
        var b = DiverPart(); b.diverID = maria.id; b.maxDepth = 19
        d.parts = [a, b]
        data.dives = [d, Dive()]   // the second has no part of Maria: never shared
        return (data, erik, maria, d)
    }

    func testExportHoldsOnlyDivesWithTheGuest() {
        let (data, erik, maria, d) = make()
        let f = ShareRules.export(data, writerID: erik.id, guestID: maria.id)
        XCTAssertEqual(f.dives.map(\.id), [d.id])
        XCTAssertEqual(ShareRules.fileName(writerID: erik.id), "from-\(erik.id).json")
    }

    func testHostTakesOnlyHerPartAndHerNewDives() {
        let (data, erik, maria, d) = make()
        var theirs = d
        theirs.meta.modifiedAt = Date()
        theirs.day = "1999-01-01"                       // she may not change the dive's day on his side
        theirs.parts[1].maxDepth = 21.5                 // her own depth: taken
        theirs.parts[0].maxDepth = 99                   // his depth: never taken
        var hers = Dive(); var p = DiverPart(); p.diverID = maria.id; hers.parts = [p]
        var f = ShareFile(); f.writerID = maria.id; f.guestID = maria.id; f.dives = [theirs, hers]
        let m = ShareRules.merge(f, into: data, amGuest: false)
        XCTAssertEqual(m.changed, 1); XCTAssertEqual(m.added, 1)
        let changed = m.dives.first { $0.id == d.id }!
        XCTAssertEqual(changed.day, "2026-08-14")
        XCTAssertEqual(changed.parts.first { $0.diverID == maria.id }?.maxDepth, 21.5)
        XCTAssertEqual(changed.parts.first { $0.diverID == erik.id }?.maxDepth, 20)
        // Reading the same again changes nothing: no ping-pong.
        var after = data; after.dives = m.dives + [data.dives[1]]
        XCTAssertTrue(ShareRules.merge(f, into: after, amGuest: false).isEmpty)
        // An OLDER copy of her file never undoes a later edit of his.
        var edited = data; edited.dives[0].meta.modifiedAt = theirs.meta.modifiedAt.addingTimeInterval(60)
        XCTAssertEqual(ShareRules.merge(f, into: edited, amGuest: false).changed, 0)
    }

    func testGuestKeepsHerPartAndJoinsAsOwner() {
        let (data, erik, maria, d) = make()
        var f = ShareRules.export(data, writerID: erik.id, guestID: maria.id)
        f.dives[0].meta.modifiedAt = Date()
        var hers = AppData(); var mine = d; mine.parts[1].maxDepth = 18; mine.notes = "old"; hers.dives = [mine]
        let m = ShareRules.merge(f, into: hers, amGuest: true)
        XCTAssertEqual(m.dives.first?.parts.first { $0.diverID == maria.id }?.maxDepth, 18)
        XCTAssertEqual(m.dives.first?.notes, "")
        let divers = ShareRules.joiningDivers(f)
        XCTAssertEqual(divers.first { $0.isOwner }?.id, maria.id)
        XCTAssertFalse(divers.first { $0.id == erik.id }!.isOwner)
    }
}
