import Foundation

// Every change is kept: who, when, what it was before and what it is now. The log is a plain text file per
// device and month in the app's iCloud folder ("Log/<device> 2026-11.jsonl", one JSON line per change), so two
// devices never write the same file and nothing — a changed dive, say — is silently lost between them.

public struct ChangeLine: Codable, Equatable, Identifiable {
    public var id: String
    public var at: Date
    /// The diver at the keyboard ("Erik").
    public var by: String
    public var device: String
    /// The kind word ("Dive").
    public var kind: String
    public var recordID: String
    /// "new", "changed", "removed", "put back", "imported".
    public var action: String
    /// The fields that changed, in plain words ("day: 2022-06-30 → 2022-07-01").
    public var changes: [String]
    /// The whole record before and after, as JSON text — this is the saved version.
    public var before: String?
    public var after: String?
    public init(id: String = newID("chg"), at: Date = Date(), by: String, device: String, kind: String, recordID: String, action: String,
                changes: [String] = [], before: String? = nil, after: String? = nil) {
        self.id = id; self.at = at; self.by = by; self.device = device; self.kind = kind; self.recordID = recordID
        self.action = action; self.changes = changes; self.before = before; self.after = after
    }
    enum CodingKeys: String, CodingKey { case id, at, by, device, kind, recordID, action, changes, before, after }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.get(.id, newID("chg")); at = try c.get(.at, .distantPast); by = try c.get(.by, ""); device = try c.get(.device, ""); kind = try c.get(.kind, "")
        recordID = try c.get(.recordID, ""); action = try c.get(.action, ""); changes = try c.get(.changes, [])
        before = try c.opt(.before); after = try c.opt(.after)
    }
}

public enum ChangeLog {
    /// The log line for one change, or nil when nothing a person would call a change happened.
    public static func line<T: Record>(before: T?, after: T?, action: String? = nil, by: String, device: String, now: Date = Date()) -> ChangeLine? {
        guard before != nil || after != nil else { return nil }
        let b = before.flatMap { json($0) }, a = after.flatMap { json($0) }
        // Medical notes and a diver's emergency card: the readable lines name the field only, never its words.
        let fields = diff(b, a, namesOnly: T.self == MedicalNote.self || T.self == Diver.self)
        let removed = after?.isRemoved == true && before?.isRemoved != true
        let act = action ?? (before == nil ? "new" : (after == nil || removed) ? "removed" : "changed")
        if act == "changed" && fields.isEmpty { return nil }
        let rec = after ?? before!
        return ChangeLine(at: now, by: by, device: device, kind: T.kindName, recordID: rec.id, action: act,
                          changes: act == "new" ? [] : fields, before: b, after: a)
    }

    static func json<T: Encodable>(_ v: T) -> String? { (try? JSONEncoder.line.encode(v)).flatMap { String(data: $0, encoding: .utf8) } }

    /// "field: before → after" for every top-level field that differs. Bookkeeping fields are left out.
    /// A field that holds a list of things or a thing inside (a diver's part of a dive, the dives of a session, a near miss)
    /// reads "changed": its words — some of them private — stay out of the readable lines.
    public static func diff(_ before: String?, _ after: String?, namesOnly: Bool = false) -> [String] {
        func dict(_ s: String?) -> [String: Any] {
            guard let s, let d = s.data(using: .utf8), let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return [:] }
            return o
        }
        func flat(_ d: [String: Any]) -> [String: String] {
            var out: [String: String] = [:]
            for (k, v) in d {
                if k == "meta", let m = v as? [String: Any] {
                    for (mk, mv) in m where ["origin", "toCheck"].contains(mk) { out["meta." + mk] = show(mv) }
                } else { out[k] = show(v) }
            }
            return out
        }
        let b = flat(dict(before)), a = flat(dict(after))
        return Set(b.keys).union(a.keys).sorted().compactMap { k in
            let x = b[k] ?? "", y = a[k] ?? ""
            if x == y { return nil }
            if namesOnly || x.hasPrefix(nested) || y.hasPrefix(nested) { return "\(k): changed" }
            return "\(k): \(x.isEmpty ? "–" : x) → \(y.isEmpty ? "–" : y)"
        }
    }
    /// Marks the text of a field that holds things inside; never shown.
    private static let nested = "\u{1}nested "
    private static func show(_ v: Any) -> String {
        if let s = v as? String { return s }
        if let n = v as? NSNumber { return CFGetTypeID(n) == CFBooleanGetTypeID() ? (n.boolValue ? "yes" : "no") : n.stringValue }
        if let a = v as? [Any] {
            if a.contains(where: { $0 is [Any] || $0 is [String: Any] }) { return nested + ((try? JSONSerialization.data(withJSONObject: a, options: [.sortedKeys])).flatMap { String(data: $0, encoding: .utf8) } ?? "") }
            return a.map(show).joined(separator: ", ")
        }
        if v is [String: Any] { return nested + ((try? JSONSerialization.data(withJSONObject: v, options: [.sortedKeys])).flatMap { String(data: $0, encoding: .utf8) } ?? "") }
        if v is NSNull { return "" }
        if let d = try? JSONSerialization.data(withJSONObject: v, options: [.sortedKeys]), let s = String(data: d, encoding: .utf8) { return s }
        return "\(v)"
    }

    /// The version of a record as it was after a given log line — for "put this version back".
    public static func restore<T: Record>(_ type: T.Type, from line: ChangeLine, useBefore: Bool = false) -> T? {
        guard let text = useBefore ? line.before : line.after, let d = text.data(using: .utf8) else { return nil }
        return try? JSONDecoder.app.decode(T.self, from: d)
    }

    /// The file name for a device and a moment: "Erik's iPhone 2026-11.jsonl".
    public static func fileName(device: String, at: Date = Date()) -> String {
        let safe = device.map { $0.isLetter || $0.isNumber || $0 == " " || $0 == "-" ? $0 : "-" }
        return String(safe).trimmingCharacters(in: .whitespaces) + " " + String(Day.text(at).prefix(7)) + ".jsonl"
    }
}
