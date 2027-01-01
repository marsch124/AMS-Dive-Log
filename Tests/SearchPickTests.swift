import XCTest
@testable import AMSDiveLog

/// 0.10.4: the search in long lists, and what the app hands to it.
final class SearchPickTests: XCTestCase {
    func testSearchPickFindsAndOrders() {
        let names = ["Zürich note", "Alpha", "Beta", "Alpine tent", "Crème", "Øre", "New Alpha"] + (1...60).map { "Thing \($0)" }
        let sample = [PickItem(id: -1, name: "None", pinned: true)] + names.enumerated().map { i, n in PickItem(id: i, name: n, detail: i == 2 ? "garden" : "", section: i < 7 ? "First" : "Many", symbol: "tag") }
        let n = { (t: String) in PickSearch.hits(t, in: sample).map(\.name) }
        XCTAssertEqual(n("alp"), ["Alpha", "Alpine tent", "New Alpha"])
        XCTAssertEqual(n("creme"), ["Crème"]); XCTAssertEqual(n("ore"), ["Øre"]); XCTAssertEqual(n("GARDEN"), ["Beta"])
        XCTAssertEqual(n("tent alp"), ["Alpine tent"]); XCTAssertEqual(n("  ").first, "None"); XCTAssertEqual(n("qqq"), [])
        XCTAssertNil(PickSearch.newName("alpha ", in: sample)); XCTAssertEqual(PickSearch.newName(" Gamma ", in: sample), "Gamma")
    }

    func testChoicesKeepNoneOnTopAndTellTwinsApart() {
        let items = DivePicks.choices([("b", "Reef"), ("a", "Quarry")], none: "Not one of my places", details: ["b": "Sweden"])
        XCTAssertEqual(items.map(\.id), ["", "b", "a"])
        XCTAssertEqual(items.map(\.pinned), [true, false, false])
        XCTAssertEqual(items[1].detail, "Sweden")
        XCTAssertEqual(DivePicks.choices([("a", "Quarry")], none: nil).map(\.id), ["a"])
        let places = [("1", "Reef", "Sweden"), ("2", "reef", "Spain"), ("3", "Mine", "Sweden")]
        XCTAssertEqual(DivePicks.twins(places, id: { $0.0 }, name: { $0.1 }, detail: { $0.2 }), ["1": "Sweden", "2": "Spain"])
        XCTAssertFalse(DivePicks.isLong(10)); XCTAssertTrue(DivePicks.isLong(11))
    }
}
