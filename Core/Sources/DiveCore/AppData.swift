import Foundation

/// Everything in the file. The lists are named in ONE place (`visit`); merging, counting, safety copies and the
/// tombstone rules all walk that one list, so a new kind of record cannot be forgotten in one of them.
public struct AppData: Equatable {
    /// 🚨 Raise by one whenever a stored field is added anywhere in Model.swift.
    public static let currentFormat = 3   // 3 = 0.10: checklist, fetched, survey, team, trip emergency, bookmarks, page notes, map scales, photo sea life
    public var format = AppData.currentFormat
    public var savedAt = Date.distantPast
    public var settings = AppSettings()

    public var divers: [Diver] = []
    public var dives: [Dive] = []
    public var sessions: [FreeSession] = []
    public var competitions: [Competition] = []
    public var plans: [TrainingPlan] = []
    public var certificates: [Certificate] = []
    public var courses: [CourseTaken] = []
    public var career: [CareerEntry] = []
    public var highlights: [Highlight] = []
    public var sites: [Site] = []
    public var contacts: [Contact] = []
    public var trips: [Trip] = []
    public var species: [Species] = []
    public var gear: [Gear] = []
    public var reminders: [Reminder] = []
    public var events: [PlanEvent] = []
    public var templates: [ChecklistTemplate] = []
    public var medical: [MedicalNote] = []
    public var books: [ScanBook] = []
    public var files: [FileRef] = []

    /// Entries this version could not read, per list name, kept exactly as they were in the file.
    public var unreadable: [String: [JSONValue]] = [:]

    public init() {}

    /// The one list of lists. A new kind of record is added here and nowhere else.
    public static func visit<V: CollectionVisitor>(_ v: inout V) {
        v.visit("divers", \.divers); v.visit("dives", \.dives); v.visit("sessions", \.sessions)
        v.visit("competitions", \.competitions); v.visit("plans", \.plans); v.visit("certificates", \.certificates)
        v.visit("courses", \.courses); v.visit("career", \.career); v.visit("highlights", \.highlights)
        v.visit("sites", \.sites); v.visit("contacts", \.contacts); v.visit("trips", \.trips)
        v.visit("species", \.species); v.visit("gear", \.gear); v.visit("reminders", \.reminders)
        v.visit("events", \.events); v.visit("templates", \.templates); v.visit("medical", \.medical)
        v.visit("books", \.books); v.visit("files", \.files)
    }
}

public protocol CollectionVisitor {
    mutating func visit<T: Record>(_ name: String, _ path: WritableKeyPath<AppData, [T]>)
}

// MARK: - Reading and writing the file

extension AppData: Codable {
    private struct Reader: CollectionVisitor {
        let c: KeyedDecodingContainer<AnyKey>
        var data: AppData
        var failure: Error?
        mutating func visit<T: Record>(_ name: String, _ path: WritableKeyPath<AppData, [T]>) {
            do {
                let r: (items: [T], unreadable: [JSONValue]) = try c.lossy(AnyKey(name))
                data[keyPath: path] = r.items
                if !r.unreadable.isEmpty { data.unreadable[name] = r.unreadable }
            } catch { failure = failure ?? error }
        }
    }
    private struct Writer: CollectionVisitor {
        var c: KeyedEncodingContainer<AnyKey>
        let data: AppData
        var failure: Error?
        mutating func visit<T: Record>(_ name: String, _ path: WritableKeyPath<AppData, [T]>) {
            do {
                var list = c.nestedUnkeyedContainer(forKey: AnyKey(name))
                for r in data[keyPath: path] { try list.encode(r) }
                // What could not be read goes back into the file exactly as it was.
                for raw in data.unreadable[name] ?? [] { try list.encode(raw) }
            } catch { failure = failure ?? error }
        }
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: AnyKey.self)
        var r = Reader(c: c, data: AppData())
        r.data.format = try c.get(AnyKey("format"), 1)
        r.data.savedAt = try c.get(AnyKey("savedAt"), .distantPast)
        r.data.settings = try c.get(AnyKey("settings"), AppSettings())
        AppData.visit(&r)
        if let f = r.failure { throw f }
        self = r.data
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: AnyKey.self)
        try c.encode(format, forKey: AnyKey("format"))
        try c.encode(savedAt, forKey: AnyKey("savedAt"))
        try c.encode(settings, forKey: AnyKey("settings"))
        var w = Writer(c: c, data: self)
        AppData.visit(&w)
        if let f = w.failure { throw f }
    }
}

// MARK: - Two copies become one

extension AppData {
    private struct Merger: CollectionVisitor {
        let a: AppData, b: AppData
        var out: AppData
        mutating func visit<T: Record>(_ name: String, _ path: WritableKeyPath<AppData, [T]>) {
            out[keyPath: path] = mergeRecords(a[keyPath: path], b[keyPath: path])
            let raws = (a.unreadable[name] ?? []) + (b.unreadable[name] ?? []).filter { !(a.unreadable[name] ?? []).contains($0) }
            out.unreadable[name] = raws.isEmpty ? nil : raws
        }
    }

    /// Newest change per record wins; nothing either side holds is dropped. The same on every device.
    public static func merged(_ a: AppData, _ b: AppData) -> AppData {
        var m = Merger(a: a, b: b, out: a)
        visit(&m)
        var out = m.out
        out.format = max(a.format, b.format)
        out.savedAt = max(a.savedAt, b.savedAt)
        out.settings = b.settings.modifiedAt > a.settings.modifiedAt ? b.settings : a.settings
        return out
    }

    private struct Counter: CollectionVisitor {
        let data: AppData
        var live: [String: Int] = [:]
        var all = 0
        mutating func visit<T: Record>(_ name: String, _ path: WritableKeyPath<AppData, [T]>) {
            live[name] = data[keyPath: path].filter { !$0.isRemoved }.count
            all += data[keyPath: path].count
        }
    }
    /// How many live records of every kind — what a safety copy must match when it is read back.
    public var counts: [String: Int] { var c = Counter(data: self); AppData.visit(&c); return c.live }
    /// Not a single record, live or removed, and nothing unreadable: a file like this is never written.
    public var holdsNothing: Bool { var c = Counter(data: self); AppData.visit(&c); return c.all == 0 && unreadable.isEmpty }
    public var isEmpty: Bool { counts.values.allSatisfy { $0 == 0 } }
    public var unreadableCount: Int { unreadable.values.reduce(0) { $0 + $1.count } }

    // MARK: Looking things up (live records only)

    public func live<T: Record>(_ list: [T]) -> [T] { list.filter { !$0.isRemoved } }
    public var liveDivers: [Diver] { live(divers).sorted { ($0.order, $0.name) < ($1.order, $1.name) } }
    public var owner: Diver? { liveDivers.first { $0.isOwner } ?? liveDivers.first }
    public func diver(_ id: String) -> Diver? { divers.first { $0.id == id && !$0.isRemoved } }
    public func dive(_ id: String) -> Dive? { dives.first { $0.id == id && !$0.isRemoved } }
    public func session(_ id: String) -> FreeSession? { sessions.first { $0.id == id && !$0.isRemoved } }
    public func site(_ id: String) -> Site? { id.isEmpty ? nil : sites.first { $0.id == id && !$0.isRemoved } }
    public func contact(_ id: String) -> Contact? { id.isEmpty ? nil : contacts.first { $0.id == id && !$0.isRemoved } }
    public func trip(_ id: String) -> Trip? { id.isEmpty ? nil : trips.first { $0.id == id && !$0.isRemoved } }
    public func file(_ id: String) -> FileRef? { id.isEmpty ? nil : files.first { $0.id == id && !$0.isRemoved } }
    public func gearItem(_ id: String) -> Gear? { id.isEmpty ? nil : gear.first { $0.id == id && !$0.isRemoved } }
    public func book(_ id: String) -> ScanBook? { id.isEmpty ? nil : books.first { $0.id == id && !$0.isRemoved } }
    public func speciesItem(_ id: String) -> Species? { id.isEmpty ? nil : species.first { $0.id == id && !$0.isRemoved } }
    /// The place of a dive in words: the linked site's name, else what was written.
    public func placeName(_ d: Dive) -> String { site(d.siteID)?.name ?? d.siteName }
    public func placeName(_ s: FreeSession) -> String { site(s.siteID)?.name ?? s.siteName }
}
