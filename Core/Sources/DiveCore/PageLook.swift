import Foundation

/// How one page of a PDF (a book, a cave map) is shown: turned, cut to a part, brighter or with more contrast.
/// Kept on the file (`FileRef.pageLooks`, key = page number "1", "2" …), so every device shows the page the same way.
/// The original file is never changed.
public struct PageLook: Codable, Equatable, Fallback {
    /// Quarter turns to the right: 0, 90, 180 or 270 degrees.
    public var turn: Int = 0
    /// The part kept, as fractions of the UNTURNED page, measured from its top-left corner: x, y, width, height.
    /// Empty = the whole page.
    public var crop: [Double] = []
    /// -0.5 (darker) … 0 … +0.5 (brighter).
    public var bright: Double = 0
    /// 0.5 (flatter) … 1 … 2.5 (pencil lines stand out).
    public var contrast: Double = 1
    public init(turn: Int = 0, crop: [Double] = [], bright: Double = 0, contrast: Double = 1) {
        self.turn = turn; self.crop = crop; self.bright = bright; self.contrast = contrast
    }
    public static var fallback: PageLook { PageLook() }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: AnyKey.self)
        turn = PageLook.cleanTurn(try c.get(AnyKey("turn"), 0))
        crop = PageLook.cleanCrop(try c.get(AnyKey("crop"), [Double]()))
        bright = min(0.5, max(-0.5, try c.get(AnyKey("bright"), 0.0)))
        contrast = min(2.5, max(0.5, try c.get(AnyKey("contrast"), 1.0)))
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: AnyKey.self)
        if turn != 0 { try c.encode(turn, forKey: AnyKey("turn")) }
        if !crop.isEmpty { try c.encode(crop, forKey: AnyKey("crop")) }
        if bright != 0 { try c.encode(bright, forKey: AnyKey("bright")) }
        if contrast != 1 { try c.encode(contrast, forKey: AnyKey("contrast")) }
    }

    /// Nothing changed: the page as it was scanned.
    public var isPlain: Bool { self == PageLook() }
    /// The page lies on its side (90 or 270): width and height swap.
    public var sideways: Bool { turn == 90 || turn == 270 }

    /// Turned a quarter further: +90 = to the right, -90 = to the left. The cut stays on the same part of the page.
    public func turned(_ by: Int) -> PageLook { var l = self; l.turn = PageLook.cleanTurn(turn + by); return l }

    /// The cut as the reader sees it (on the TURNED page), x, y, width, height as fractions; whole page when none.
    public var shownCrop: [Double] { PageLook.turnRect(crop.isEmpty ? [0, 0, 1, 1] : crop, by: turn) }
    /// Sets the cut from a rectangle drawn on the TURNED page. A cut of (nearly) the whole page is no cut.
    public func cut(shown r: [Double]) -> PageLook {
        var l = self
        let back = PageLook.turnRect(PageLook.cleanCrop(r).isEmpty ? [0, 0, 1, 1] : PageLook.cleanCrop(r), by: (360 - turn) % 360)
        l.crop = PageLook.cleanCrop(back)
        return l
    }

    /// A rectangle (fractions, top-left origin) of a page, as it lies after the page turns `by` degrees to the right.
    public static func turnRect(_ r: [Double], by: Int) -> [Double] {
        guard r.count == 4 else { return [0, 0, 1, 1] }
        let (x, y, w, h) = (r[0], r[1], r[2], r[3])
        switch cleanTurn(by) {
        case 90: return [1 - y - h, x, h, w]
        case 180: return [1 - x - w, 1 - y - h, w, h]
        case 270: return [y, 1 - x - w, h, w]
        default: return [x, y, w, h]
        }
    }
    public static func cleanTurn(_ t: Int) -> Int { ((t % 360) + 360) % 360 / 90 * 90 }
    /// Kept inside the page, at least 5 % wide and high; the whole page (or a broken list) becomes "no cut".
    public static func cleanCrop(_ r: [Double]) -> [Double] {
        guard r.count == 4, r.allSatisfy({ $0.isFinite }) else { return [] }
        let x = min(0.95, max(0, r[0])), y = min(0.95, max(0, r[1]))
        let w = min(1 - x, max(0.05, r[2])), h = min(1 - y, max(0.05, r[3]))
        if x < 0.005 && y < 0.005 && w > 0.99 && h > 0.99 { return [] }
        return [x, y, w, h].map { ($0 * 10000).rounded() / 10000 }
    }
}

public extension FileRef {
    /// How page `n` (1 = first) is shown; plain when nothing was set.
    func pageLook(_ n: Int) -> PageLook { pageLooks[String(n)] ?? PageLook() }
    /// Keeps the look for page `n`; a plain look takes the entry away.
    mutating func setPageLook(_ look: PageLook, page n: Int) {
        if look.isPlain { pageLooks[String(n)] = nil } else { pageLooks[String(n)] = look }
    }
}
