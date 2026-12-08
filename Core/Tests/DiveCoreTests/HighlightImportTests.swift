import XCTest
@testable import DiveCore

final class HighlightImportTests: XCTestCase {
    func testHighlightWithJournalAndMapAndBookComesInFromAnImportFile() throws {
        var map = FileRef(); map.id = "file_map"; map.kind = "map"; map.ext = "pdf"; map.name = "Cave map"
        var book = FileRef(); book.id = "file_book"; book.kind = "book"; book.ext = "pdf"; book.name = "Cave book"
        var h = Highlight(); h.id = "hl_cave"; h.kind = "exploration"; h.title = "Sample cave map"; h.day = "2013-03"
        h.fileIDs = [map.id, book.id]
        var j1 = JournalEntry(); j1.day = "2013-03-02"; j1.text = "Line laid."
        var j2 = JournalEntry(); j2.day = "2013-03-03"; j2.text = "Second station."
        h.journal = [j1, j2]
        var a = AppData(); a.highlights = [h]; a.files = [map, book]

        let file = try XCTUnwrap(ImportPlanner.read(try JSONEncoder.app.encode(a)))
        XCTAssertEqual(file.highlights.first?.journal.map(\.text), ["Line laid.", "Second station."])
        XCTAssertEqual(file.files.count, 2)
        XCTAssertEqual(file.files.map(StoryRules.fileKind), ["map", "book"])

        let plan = ImportPlanner.plan(file: file, here: AppData(), fileName: "caves.json", mark: "m")
        XCTAssertEqual(plan.toWrite.highlights.map(\.id), ["hl_cave"])
    }
}
