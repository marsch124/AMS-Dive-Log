import Foundation

// 0.10 "Pages": rules for photos/maps with a look, bookmarks, the same look for all pages, find-in-book lines,
// map scale (metres) and the "Clean scan" look. All of it is kept on `FileRef`; the scan itself never changes.

public extension PageLook {
    /// The "Clean scan" look: white paper, dark pencil. Turn and cut stay as they are.
    func cleanScan() -> PageLook { PageLook(turn: turn, crop: crop, bright: 0, contrast: 2.3) }

    /// A point of the UNTURNED page (fractions, top-left origin) as it lies on the shown picture (cut, then turned).
    /// `nil` when the point lies outside the cut.
    func shownPoint(x: Double, y: Double) -> (x: Double, y: Double)? {
        let p = mapped(x: x, y: y)
        let slack = 0.0005
        guard p.u >= -slack, p.u <= 1 + slack, p.v >= -slack, p.v <= 1 + slack else { return nil }
        return turnPoint(p.u, p.v)
    }
    /// A point of the shown picture back on the unturned page (what is stored: pins, scale lines).
    func originalPoint(shownX x: Double, shownY y: Double) -> (x: Double, y: Double) {
        let r = PageLook.turnRect([x, y, 0, 0], by: (360 - turn) % 360)
        let c = crop.count == 4 ? crop : [0, 0, 1, 1]
        return (c[0] + r[0] * c[2], c[1] + r[1] * c[3])
    }
    /// The same as a matrix [a, b, c, d, tx, ty] taking unturned-page fractions to shown-picture fractions
    /// (x' = a·x + c·y + tx, y' = b·x + d·y + ty) — used to carry pencil notes along with a turn or cut.
    func originalToShown() -> [Double] {
        func at(_ x: Double, _ y: Double) -> (x: Double, y: Double) { let m = mapped(x: x, y: y); return turnPoint(m.u, m.v) }
        let o = at(0, 0), px = at(1, 0), py = at(0, 1)
        return [px.x - o.x, px.y - o.y, py.x - o.x, py.y - o.y, o.x, o.y]
    }
    private func mapped(x: Double, y: Double) -> (u: Double, v: Double) {
        let c = crop.count == 4 ? crop : [0, 0, 1, 1]
        return ((x - c[0]) / c[2], (y - c[1]) / c[3])
    }
    private func turnPoint(_ u: Double, _ v: Double) -> (x: Double, y: Double) {
        let r = PageLook.turnRect([u, v, 0, 0], by: turn)
        return (r[0], r[1])
    }
}

public extension FileRef {
    // MARK: Same look for every page
    /// Gives all pages 1 … `count` this look (a plain look takes their entries away). Returns the looks that were there,
    /// so the change can be undone.
    @discardableResult
    mutating func applyLookToAll(_ look: PageLook, pageCount count: Int) -> [String: PageLook] {
        let before = pageLooks
        guard count > 0 else { return before }
        for n in 1...count { setPageLook(look, page: n) }
        return before
    }

    // MARK: Bookmarks
    /// Bookmarks in page order: page and its name ("" = unnamed).
    var bookmarkList: [(page: Int, name: String)] {
        bookmarks.compactMap { k, v in Int(k).map { ($0, v) } }.sorted { $0.0 < $1.0 }.map { (page: $0.0, name: $0.1) }
    }
    func isBookmarked(_ page: Int) -> Bool { bookmarks[String(page)] != nil }
    mutating func setBookmark(page: Int, name: String) {
        guard page >= 1 else { return }
        bookmarks[String(page)] = name.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    mutating func removeBookmark(page: Int) { bookmarks[String(page)] = nil }

    // MARK: Map scale and pencil notes
    /// Metres across the full width of the unturned page, nil until set.
    func mapScale(_ page: Int) -> Double? { mapScales[String(page)].flatMap { $0 > 0 ? $0 : nil } }
    mutating func setMapScale(_ metres: Double?, page: Int) {
        if let metres, metres.isFinite, metres > 0 { mapScales[String(page)] = metres } else { mapScales[String(page)] = nil }
    }
    func notesFileID(_ page: Int) -> String? { pageNotes[String(page)].flatMap { $0.isEmpty ? nil : $0 } }
}

/// Measuring on a map. Lengths are in "page widths" (1 = the full width of the unturned page), so a turn or cut never changes them.
public enum MapScale {
    /// The length of a line between two points of the unturned page; `aspect` = page height / page width.
    public static func widthUnits(from a: (x: Double, y: Double), to b: (x: Double, y: Double), aspect: Double) -> Double {
        let dx = b.x - a.x, dy = (b.y - a.y) * aspect
        return (dx * dx + dy * dy).squareRoot()
    }
    /// The scale from a line along the map's scale bar: metres across the full width. Nil for a line that is too short or no length.
    public static func scale(metres: Double, lineWidthUnits: Double) -> Double? {
        guard metres.isFinite, metres > 0, lineWidthUnits > 0.002 else { return nil }
        return metres / lineWidthUnits
    }
    public static func metres(lineWidthUnits: Double, scale: Double) -> Double { lineWidthUnits * scale }
    /// "42 m", "1 250 m", "8.5 m".
    public static func text(_ metres: Double) -> String {
        metres >= 100 ? "\(Num.grouped(Int(metres.rounded()))) m" : "\(Num.text((metres * 10).rounded() / 10)) m"
    }
    /// A typed length ("120", "12,5 m") as a number; nil when it is not one.
    public static func parse(_ typed: String) -> Double? {
        let t = typed.lowercased().replacingOccurrences(of: "metres", with: "").replacingOccurrences(of: "m", with: "")
            .replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
        guard let v = Double(t), v > 0, v.isFinite else { return nil }
        return v
    }
}

/// "Find a word in a book": how a hit reads.
public enum BookFind {
    /// The words around a hit on one line: line breaks and runs of spaces become one space.
    public static func snippet(_ raw: String) -> String {
        raw.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).joined(separator: " ")
    }
    /// "Page 41 · …words around it…"
    public static func line(page: Int, snippet s: String) -> String { "Page \(page) · …\(snippet(s))…" }
}
