import Foundation

// Rules of the "Old logbooks" part: where to go next in a scanned book, what is finished, in which order books stand.

public extension BookRules {
    /// Pages of the book that really count (a stored page number outside the scan is ignored).
    static func doneSet(_ b: ScanBook) -> Set<Int> { Set(b.pagesDone.filter { $0 >= 1 && $0 <= b.pages }) }
    /// A book is finished when it has pages and every one of them is ticked.
    static func isFinished(_ b: ScanBook) -> Bool { b.pages > 0 && doneSet(b).count == b.pages }
    /// How many of the (live) books are finished.
    static func finishedCount(_ books: [ScanBook]) -> Int { books.filter(isFinished).count }
    /// The next page that is not done, looking forward from `page` and then round from the start. Nil when all are done.
    static func nextPageNotDone(after page: Int, in b: ScanBook) -> Int? {
        guard b.pages > 0 else { return nil }
        let done = doneSet(b)
        let p = min(max(page, 1), b.pages)
        for step in 1...b.pages {
            let q = (p - 1 + step) % b.pages + 1
            if !done.contains(q) { return q }
        }
        return nil
    }
    /// The page to open: where he stopped, kept inside the scan (a book never opens on page 0 or beyond its end).
    static func reopenPage(_ b: ScanBook) -> Int { b.pages > 0 ? min(max(b.lastPage, 1), b.pages) : 1 }
    /// The dives typed from one page, in the order they stand on it (by day, then time).
    static func dives(of b: ScanBook, page: Int, in data: AppData) -> [Dive] { dives(of: b, in: data).filter { $0.scan.page == page } }
    /// Dives of the book that hold a best guess to check, in page order.
    static func toCheck(of b: ScanBook, in data: AppData) -> [Dive] { dives(of: b, in: data).filter { !$0.meta.toCheck.isEmpty } }
    /// Dives typed from all the given books.
    static func divesTyped(_ books: [ScanBook], in data: AppData) -> Int {
        let ids = Set(books.map(\.id))
        return data.live(data.dives).filter { ids.contains($0.scan.bookID) }.count
    }
    /// "3 of 27 books finished · 412 dives typed".
    static func totalLine(_ books: [ScanBook], in data: AppData) -> String {
        "\(finishedCount(books)) of \(books.count) books finished · \(Num.grouped(divesTyped(books, in: data))) \(divesTyped(books, in: data) == 1 ? "dive" : "dives") typed"
    }
    /// "2012–2013", "2012" or "" from the first and last day of the book.
    static func years(_ b: ScanBook) -> String {
        let a = String(b.firstDay.prefix(4)), z = String(b.lastDay.prefix(4))
        if a.isEmpty { return z }
        return z.isEmpty || z == a ? a : "\(a)–\(z)"
    }
    /// The books of one diver in the order he picked (ties by title).
    static func ordered(_ books: [ScanBook], diverID: String) -> [ScanBook] {
        books.filter { $0.diverID == diverID }.sorted { ($0.order, $0.title) < ($1.order, $1.title) }
    }
    /// The books with a new place for one of them: `id` is put just before `target` (nil = last). Returns the books whose order changed.
    static func moved(_ id: String, before target: String?, in list: [ScanBook]) -> [ScanBook] {
        guard let item = list.first(where: { $0.id == id }), id != target else { return [] }
        var rest = list.filter { $0.id != id }
        let at = target.flatMap { t in rest.firstIndex { $0.id == t } } ?? rest.count
        rest.insert(item, at: at)
        var changed: [ScanBook] = []
        for (i, var b) in rest.enumerated() where b.order != i { b.order = i; changed.append(b) }
        return changed
    }
    /// The order number for a book added last in its diver's list.
    static func nextOrder(_ books: [ScanBook], diverID: String) -> Int { (books.filter { $0.diverID == diverID }.map(\.order).max() ?? -1) + 1 }
}
