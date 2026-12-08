import Foundation

// 0.10 (42, 43): while an old logbook is typed, the scan follows the dive being typed, and the date and depth
// handwritten there are offered as suggestions. The text recognition runs on the device (in the app); these are the rules.

/// One line of text found on a scanned page; the box is in fractions of the page, from its TOP-left corner.
public struct ScanLine: Equatable {
    public var text: String
    public var x: Double, y: Double, w: Double, h: Double
    public init(text: String, x: Double, y: Double, w: Double, h: Double) { self.text = text; self.x = x; self.y = y; self.w = w; self.h = h }
}

public enum BookScanRules {
    /// The line that holds the dive number `number` as a word of its own ("412", "No 412", "412."), the leftmost first —
    /// logbooks print the number at the start of an entry. Nil when the number is not readable on the page.
    public static func line(withNumber number: String, in lines: [ScanLine]) -> ScanLine? {
        let n = number.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty, Int(n) != nil else { return nil }
        let hits = lines.filter { l in
            l.text.components(separatedBy: CharacterSet.decimalDigits.inverted).contains(n)
        }
        return hits.min { ($0.x, $0.y) < ($1.x, $1.y) }
    }

    /// The part of the page that belongs to dive `number`: from its number down to where the next number starts
    /// (or a fifth of the page when the next is not found), across the whole width. x, y, width, height as fractions.
    public static func band(forNumber number: String, in lines: [ScanLine]) -> [Double]? {
        guard let start = line(withNumber: number, in: lines) else { return nil }
        let next = Int(number.trimmingCharacters(in: .whitespaces)).flatMap { line(withNumber: String($0 + 1), in: lines) }
        let top = max(0, start.y - 0.02)
        var bottom = next.map { $0.y - 0.005 } ?? (start.y + 0.2)
        if bottom <= start.y + start.h { bottom = start.y + 0.2 }
        bottom = min(1, bottom)
        return [0, top, 1, max(0.05, bottom - top)]
    }

    /// The lines inside a band (by their middle).
    public static func lines(in band: [Double], of lines: [ScanLine]) -> [ScanLine] {
        guard band.count == 4 else { return lines }
        return lines.filter { let mid = $0.y + $0.h / 2; return mid >= band[1] && mid <= band[1] + band[3] }
    }

    /// Date and max depth read from the lines of one dive (best guesses; he confirms them). The year of the book's
    /// first dive helps a day written without a year.
    public static func suggest(from lines: [ScanLine], bookYear: Int?) -> (day: String, depth: Double?, minutes: Double?) {
        let f = WetNotesRules.find(in: lines.map(\.text), year: bookYear ?? Calendar.current.component(.year, from: Date()))
        return (f.day, f.maxDepth, f.minutes)
    }
}
