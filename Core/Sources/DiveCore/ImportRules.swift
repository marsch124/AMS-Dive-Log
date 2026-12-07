import Foundation

// Everything that comes in from outside, as rules (no screens): reading an import file in the app's own record format,
// deciding per record what is new / already here / changed here since, and remembering what was imported.
// 🚨 Invented data only in tests.

/// How many records of one list ended up in each group.
public struct ImportCounts: Equatable {
    /// Not here yet: will be added.
    public var new = 0
    /// Here already, and the file holds a newer version of a record nobody changed here: will be replaced.
    public var updated = 0
    /// Here already, the same: nothing to do.
    public var same = 0
    /// Here already and changed in the app after the file's version: never overwritten.
    public var kept = 0
    /// Entries of the file that could not be read: left out, never fatal.
    public var skipped = 0
    /// The file says the record is gone, and it came here from an import and was never changed here: removed (with a tombstone).
    public var removed = 0
    public init() {}
    public var alreadyHere: Int { same + updated + kept }
    public static func + (a: ImportCounts, b: ImportCounts) -> ImportCounts {
        var c = ImportCounts(); c.new = a.new + b.new; c.updated = a.updated + b.updated; c.same = a.same + b.same; c.kept = a.kept + b.kept; c.skipped = a.skipped + b.skipped; c.removed = a.removed + b.removed; return c
    }
}

public struct ImportListResult: Equatable, Identifiable {
    public var id: String { name }
    /// The list's name in the file ("dives", "sites" …).
    public var name: String
    /// Readable, live records of this list in the file.
    public var inFile: Int
    public var counts: ImportCounts
}

public struct ImportPlan {
    /// Some file entries were left out after planning (their bytes were missing): counted out again, so the summary stays true.
    public mutating func dropFiles(_ n: Int) {
        guard n > 0, let i = lists.firstIndex(where: { $0.name == "files" }) else { return }
        var left = n
        let fromNew = min(left, lists[i].counts.new); lists[i].counts.new -= fromNew; left -= fromNew
        let fromUpd = min(left, lists[i].counts.updated); lists[i].counts.updated -= fromUpd; left -= fromUpd
        lists[i].counts.skipped += n - left
    }
    /// Only the records to write (new ones and updated ones), stamped; hand each list to `Store.putAll`.
    public var toWrite: AppData
    public var lists: [ImportListResult]
    public var total: ImportCounts { lists.reduce(ImportCounts()) { $0 + $1.counts } }
    public var inFile: Int { lists.reduce(0) { $0 + $1.inFile } }
    /// "214 dives, 96 dive sites, 3 checklists" — what is inside, in words.
    public var inside: String { ImportWords.list(lists.map { ($0.name, $0.inFile) }) }
    public var writes: Int { total.new + total.updated + total.removed }
}

/// Names of the lists in plain words.
public enum ImportWords {
    private static let nouns: [String: (String, String)] = [
        "divers": ("diver", "divers"), "dives": ("dive", "dives"), "sessions": ("freediving session", "freediving sessions"),
        "competitions": ("competition", "competitions"), "plans": ("training plan", "training plans"), "certificates": ("certificate", "certificates"),
        "courses": ("course", "courses"), "career": ("career entry", "career entries"), "highlights": ("highlight", "highlights"),
        "sites": ("dive site", "dive sites"), "contacts": ("person", "people"), "trips": ("trip", "trips"),
        "species": ("sea life entry", "sea life entries"), "gear": ("piece of equipment", "pieces of equipment"), "reminders": ("reminder", "reminders"),
        "events": ("planning event", "planning events"), "templates": ("checklist", "checklists"), "medical": ("medical note", "medical notes"),
        "books": ("old logbook", "old logbooks"), "files": ("file", "files"),
    ]
    public static func noun(_ list: String, _ n: Int) -> String {
        let (one, many) = nouns[list] ?? (list, list)
        return n == 1 ? one : many
    }
    /// "214 dives, 96 dive sites, 3 checklists"; zero counts are left out.
    public static func list(_ items: [(String, Int)]) -> String {
        let parts = items.filter { $0.1 > 0 }.map { "\(Num.grouped($0.1)) \(noun($0.0, $0.1))" }
        return parts.isEmpty ? "nothing it can read" : parts.joined(separator: ", ")
    }
}

public enum ImportFingerprint {
    /// What a record holds, without its bookkeeping — the same record always gives the same text.
    public static func of<T: Record>(_ r: T) -> String {
        var c = r; c.meta = Meta()
        guard let bytes = try? JSONEncoder.line.encode(c) else { return r.id }
        var h: UInt64 = 0xcbf29ce484222325
        for b in bytes { h ^= UInt64(b); h = h &* 0x100000001b3 }
        return String(h, radix: 16)
    }
    /// `meta.importMark` is "<run mark>|<fingerprint as written>".
    public static func written(in mark: String) -> String? {
        guard let i = mark.firstIndex(of: "|") else { return nil }
        return String(mark[mark.index(after: i)...])
    }
    public static func run(in mark: String) -> String { mark.split(separator: "|").first.map(String.init) ?? mark }
}

public enum ImportPlanner {
    /// One mark per import run: "import-20261207-101500".
    public static func runMark(_ now: Date = Date()) -> String {
        let f = DateFormatter(); f.dateFormat = "yyyyMMdd-HHmmss"; f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: "UTC")
        return "import-" + f.string(from: now)
    }

    /// Reads the bytes of an import file in the app's own format. Unreadable entries are counted, not fatal;
    /// nil only when the whole file is not a record file at all.
    public static func read(_ bytes: Data) -> AppData? {
        guard let obj = try? JSONSerialization.jsonObject(with: bytes), obj is [String: Any] else { return nil }
        return try? JSONDecoder.app.decode(AppData.self, from: bytes)
    }

    /// Decides every record of the file against what is here. Never overwrites a record changed here after the file's version.
    /// `withFiles`: a folder "<file name> files" lies beside the file and holds the bytes of its file entries
    /// (scans, certificate pictures), so its file entries come in too.
    public static func plan(file: AppData, here: AppData, fileName: String, mark: String, withFiles: Bool = false) -> ImportPlan {
        let file = withOwnDivers(file, here: here)
        var v = Planner(file: file, here: here, origin: fileName, mark: mark, withFiles: withFiles)
        AppData.visit(&v)
        return ImportPlan(toWrite: v.out, lists: v.lists)
    }

    /// A file made outside the app (from Notion) cannot know this logbook's divers: it says "diver_owner" and
    /// "diver_partner". They become the owner and the partner of THIS logbook. Without a partner here, her parts are left out.
    public static let ownerMark = "diver_owner", partnerMark = "diver_partner"
    static func withOwnDivers(_ file: AppData, here: AppData) -> AppData {
        guard let me = here.owner?.id else { return file }
        let partner = here.liveDivers.first { $0.id != me }?.id
        var out = file
        for i in out.dives.indices {
            if partner == nil { out.dives[i].parts.removeAll { $0.diverID == partnerMark } }
            for j in out.dives[i].parts.indices {
                if out.dives[i].parts[j].diverID == ownerMark { out.dives[i].parts[j].diverID = me }
                else if out.dives[i].parts[j].diverID == partnerMark, let partner { out.dives[i].parts[j].diverID = partner }
            }
        }
        // Every other record that names a diver: owner and partner become this logbook's two divers.
        func map(_ id: inout String) {
            if id == ownerMark { id = me } else if id == partnerMark, let partner { id = partner }
        }
        if partner == nil {
            // No second diver here: the partner's own records are left out, never written under a raw mark.
            let theirs = { (id: String) in id == partnerMark }
            out.sessions.removeAll { theirs($0.diverID) }
            for i in out.competitions.indices { out.competitions[i].starts.removeAll { theirs($0.diverID) } }
            out.plans.removeAll { theirs($0.diverID) }
            out.certificates.removeAll { theirs($0.diverID) }
            out.courses.removeAll { theirs($0.diverID) }
            out.career.removeAll { theirs($0.diverID) }
            out.reminders.removeAll { theirs($0.diverID) }
            out.medical.removeAll { theirs($0.diverID) }
            out.books.removeAll { theirs($0.diverID) }
            for i in out.events.indices { out.events[i].diverIDs.removeAll(where: theirs) }
        }
        for i in out.sessions.indices { map(&out.sessions[i].diverID) }
        for i in out.competitions.indices { for j in out.competitions[i].starts.indices { map(&out.competitions[i].starts[j].diverID) } }
        for i in out.plans.indices { map(&out.plans[i].diverID) }
        for i in out.certificates.indices { map(&out.certificates[i].diverID) }
        for i in out.courses.indices { map(&out.courses[i].diverID) }
        for i in out.career.indices { map(&out.career[i].diverID) }
        for i in out.reminders.indices { map(&out.reminders[i].diverID) }
        for i in out.medical.indices { map(&out.medical[i].diverID) }
        for i in out.books.indices { map(&out.books[i].diverID) }
        for i in out.events.indices { for j in out.events[i].diverIDs.indices { map(&out.events[i].diverIDs[j]) } }
        return out
    }

    private struct Planner: CollectionVisitor {
        let file: AppData, here: AppData, origin: String, mark: String, withFiles: Bool
        var out = AppData()
        var lists: [ImportListResult] = []
        mutating func visit<T: Record>(_ name: String, _ path: WritableKeyPath<AppData, [T]>) {
            // Files are bytes beside the records; a record file alone brings no bytes, so it brings no file entries —
            // unless its "<name> files" folder came with it.
            guard name != "files" || withFiles else { return }
            var counts = ImportCounts()
            counts.skipped = file.unreadable[name]?.count ?? 0
            var mine: [String: T] = [:]
            for r in here[keyPath: path] { mine[r.id] = r }
            var write: [T] = []
            var inFile = 0
            for var f in file[keyPath: path] {
                if f.isRemoved {
                    // Gone in the file: removed here only when it came from an import and nobody changed it here since.
                    guard let h = mine[f.id], !h.isRemoved, let wrote = ImportFingerprint.written(in: h.meta.importMark),
                          wrote == ImportFingerprint.of(h) else { continue }
                    counts.removed += 1
                    f.meta.origin = origin
                    f.meta.importMark = mark + "|" + ImportFingerprint.of(f)
                    write.append(f)
                    continue
                }
                inFile += 1
                let fp = ImportFingerprint.of(f)
                var take = false
                if let h = mine[f.id] {
                    if h.isRemoved { counts.kept += 1 }
                    else {
                        let hp = ImportFingerprint.of(h)
                        if hp == fp { counts.same += 1 }
                        else if let wrote = ImportFingerprint.written(in: h.meta.importMark) {
                            if wrote == hp { counts.updated += 1; take = true }   // untouched since an import: the file's newer version may replace it
                            else { counts.kept += 1 }                              // edited here since
                        } else if f.meta.modifiedAt > h.meta.modifiedAt { counts.updated += 1; take = true }
                        else { counts.kept += 1 }
                    }
                } else { counts.new += 1; take = true }
                if take {
                    f.meta.origin = origin
                    f.meta.importMark = mark + "|" + fp
                    write.append(f)
                }
            }
            out[keyPath: path] = write
            lists.append(ImportListResult(name: name, inFile: inFile, counts: counts))
        }
    }

    /// The plain summary after an import: "Added 190 new. 24 were already here. 3 kept as they are here. 1 could not be read and was left out."
    public static func summary(_ c: ImportCounts) -> String {
        var parts: [String] = []
        let added = c.new
        parts.append(added == 0 ? "Nothing new was added." : "Added \(Num.grouped(added)) new.")
        if c.updated > 0 { parts.append("\(Num.grouped(c.updated)) updated from the file.") }
        if c.same > 0 { parts.append("\(Num.grouped(c.same)) were already here.") }
        if c.kept > 0 { parts.append("\(Num.grouped(c.kept)) kept as they are here.") }
        if c.removed > 0 { parts.append("\(Num.grouped(c.removed)) removed, as the file says (a safety copy brings them back).") }
        if c.skipped > 0 { parts.append("\(Num.grouped(c.skipped)) could not be read and \(c.skipped == 1 ? "was" : "were") left out.") }
        return parts.joined(separator: " ")
    }
    /// The one line shown under a file before it is imported: "190 new · 24 already here · 3 kept as they are here".
    public static func preview(_ c: ImportCounts) -> String {
        var parts = ["\(Num.grouped(c.new)) new", "\(Num.grouped(c.alreadyHere - c.kept)) already here"]
        if c.kept > 0 { parts.append("\(Num.grouped(c.kept)) kept as they are here") }
        if c.removed > 0 { parts.append("\(Num.grouped(c.removed)) to remove") }
        if c.skipped > 0 { parts.append("\(Num.grouped(c.skipped)) cannot be read") }
        return parts.joined(separator: " · ")
    }
}

// MARK: - What was imported before

/// One finished import run, remembered by name and size/fingerprint (the file itself is never removed).
public struct ImportHistoryEntry: Codable, Equatable, Identifiable {
    public var id: String
    public var name: String
    public var size: Int
    public var sha: String
    public var at: Date
    /// "file", "computer", "apnea".
    public var kind: String
    public var mark: String
    public var added: Int
    public var kept: Int
    public var skipped: Int
    public var summary: String
    public init(name: String, size: Int, sha: String, at: Date, kind: String, mark: String, added: Int, kept: Int, skipped: Int, summary: String) {
        self.id = mark + "|" + sha; self.name = name; self.size = size; self.sha = sha; self.at = at; self.kind = kind; self.mark = mark
        self.added = added; self.kept = kept; self.skipped = skipped; self.summary = summary
    }
}

/// The list of files on the Import page: one row per file, however often the folder is read.
public enum ImportList {
    /// Puts a freshly read file into the list: an earlier row for the same file is replaced in its place, never shown twice.
    public static func put<T: Identifiable>(_ item: T, into list: [T]) -> [T] {
        var out = list.filter { $0.id != item.id }
        if let i = list.firstIndex(where: { $0.id == item.id }) { out.insert(item, at: min(i, out.count)) } else { out.append(item) }
        return out
    }
}

public enum ImportHistory {
    /// Has this very file (same name and size, or the same contents) been imported already?
    public static func lastImport(of name: String, size: Int, sha: String, kind: String, in list: [ImportHistoryEntry]) -> ImportHistoryEntry? {
        list.filter { $0.kind == kind && ($0.sha == sha || ($0.name == name && $0.size == size)) }.max { $0.at < $1.at }
    }
    /// Newest first.
    public static func newestFirst(_ list: [ImportHistoryEntry]) -> [ImportHistoryEntry] { list.sorted { $0.at > $1.at } }
    /// Two devices each wrote the history: both are kept.
    public static func merged(_ a: [ImportHistoryEntry], _ b: [ImportHistoryEntry]) -> [ImportHistoryEntry] {
        var seen = Set<String>(), out: [ImportHistoryEntry] = []
        for e in a + b where seen.insert(e.id).inserted { out.append(e) }
        return out
    }
    public static func fingerprint(_ bytes: Data) -> String {
        var h: UInt64 = 0xcbf29ce484222325
        for b in bytes { h ^= UInt64(b); h = h &* 0x100000001b3 }
        return String(h, radix: 16) + "-" + String(bytes.count)
    }
}
