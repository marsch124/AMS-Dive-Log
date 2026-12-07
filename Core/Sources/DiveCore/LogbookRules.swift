import Foundation

// The rules of the scuba logbook screen and the dive editor (the "logbook" lane). No screens here, so they are tested in seconds.

/// Whose dives the list shows. "Both" = every dive in the logbook, whoever was on it.
public enum LogbookWho: String, CaseIterable, Identifiable {
    case owner, partner, both
    public var id: String { rawValue }
}

/// What the list is narrowed to. An empty set means "no narrowing".
public struct LogbookFilter: Equatable {
    public var who: LogbookWho = .both
    /// A dive passes when its water is ANY of these.
    public var waters: Set<String> = []
    /// A dive passes when it carries EVERY one of these ticks.
    public var ticks: Set<String> = []
    public var query = ""
    public init() {}
    public var isNarrowed: Bool { !waters.isEmpty || !ticks.isEmpty || !query.trimmingCharacters(in: .whitespaces).isEmpty }
}

/// Everything the list needs, worked out ONCE per change of the data, so typing in the search box and scrolling
/// 3 000 dives stays fast: the order, every count by date, the places, the stars and a lower-case text to search in.
public struct LogbookIndex {
    public let newest: [Dive]
    public let countByDate: [String: [String: Int]]
    public let place: [String: String]
    public let stars: Set<String>
    public let haystack: [String: String]

    public init(_ data: AppData) {
        newest = data.divesNewestFirst
        var counts: [String: [String: Int]] = [:]
        for diver in data.liveDivers { counts[diver.id] = data.countByDate(of: diver.id) }
        countByDate = counts
        var places: [String: String] = [:]
        var hay: [String: String] = [:]
        for d in newest {
            places[d.id] = data.placeName(d)
            hay[d.id] = LogbookRules.searchText(d, data: data)
        }
        place = places
        haystack = hay
        stars = Milestones.starredDiveIDs(in: data)
    }

    /// The dives that pass the filter, newest first.
    public func rows(_ filter: LogbookFilter, ownerID: String, partnerID: String) -> [Dive] {
        let words = LogbookRules.words(filter.query)
        return newest.filter { d in
            LogbookRules.passes(d, filter: filter, ownerID: ownerID, partnerID: partnerID)
                && (words.isEmpty || words.allSatisfy { (haystack[d.id] ?? "").contains($0) })
        }
    }
}

public enum LogbookRules {
    // MARK: Search and filters

    public static func words(_ query: String) -> [String] {
        query.lowercased().split(whereSeparator: { $0 == " " || $0 == "," }).map(String.init).filter { !$0.isEmpty }
    }

    /// Everything a search looks in, lower case: place, buddies, guide, centre, boat, notes (all of them, both divers'), numbers.
    public static func searchText(_ d: Dive, data: AppData) -> String {
        var parts: [String] = [data.placeName(d), data.site(d.siteID)?.country ?? "", d.boat, d.wreckName, d.notes, d.notesPlanned, d.notesPerformed]
        for id in d.buddyIDs + [d.guideID, d.centreID] { if let c = data.contact(id) { parts.append(c.name) } }
        for p in d.parts { parts.append(p.notes); parts.append(p.number); parts.append(p.suit) }
        return parts.filter { !$0.isEmpty }.joined(separator: " ").lowercased()
    }

    public static func matches(_ d: Dive, query: String, data: AppData) -> Bool {
        let w = words(query)
        guard !w.isEmpty else { return true }
        let text = searchText(d, data: data)
        return w.allSatisfy { text.contains($0) }
    }

    /// The switch, the water filter and the tick filter (the words are matched separately, through the index).
    public static func passes(_ d: Dive, filter: LogbookFilter, ownerID: String, partnerID: String) -> Bool {
        switch filter.who {
        case .owner: if !d.parts.contains(where: { $0.diverID == ownerID }) { return false }
        case .partner: if partnerID.isEmpty || !d.parts.contains(where: { $0.diverID == partnerID }) { return false }
        case .both: break
        }
        if !filter.waters.isEmpty && !filter.waters.contains(d.water) { return false }
        if !filter.ticks.isEmpty && !filter.ticks.isSubset(of: Set(d.ticks)) { return false }
        return true
    }

    /// Dives grouped by year, in the order given, each with its count ("2026" with 5 dives).
    public static func yearGroups(_ dives: [Dive]) -> [(year: String, dives: [Dive])] {
        var out: [(year: String, dives: [Dive])] = []
        for d in dives {
            let y = Day.year(d.day)
            if let last = out.last, last.year == y { out[out.count - 1].dives.append(d) } else { out.append((y, [d])) }
        }
        return out
    }

    // MARK: Numbers

    /// "412" when the number written and the count by date agree (or one is missing); "412 (410 by date)" when they differ.
    public static func numberWords(written: String, byDate: Int?) -> String {
        let w = written.trimmingCharacters(in: .whitespaces)
        guard let byDate else { return w.isEmpty ? "No number written" : w }
        if w.isEmpty { return "\(byDate) by date" }
        return Int(w) == byDate ? w : "\(w) (\(byDate) by date)"
    }

    /// The next dive number for a diver: one more than `after` (the number just typed, when the person goes on
    /// through a book), else one more than the highest number the diver has written, else the count by date + 1.
    public static func nextNumber(in data: AppData, diverID: String, after: String? = nil) -> String {
        if let after, let n = Int(after.trimmingCharacters(in: .whitespaces)) { return String(n + 1) }
        let mine = data.dives(of: diverID)
        let highest = mine.compactMap { d in data.part(d, diverID).flatMap { Int($0.number.trimmingCharacters(in: .whitespaces)) } }.max()
        return String((highest ?? mine.count) + 1)
    }

    // MARK: A new dive starts from the last dive of that kind

    /// The newest dive of this diver in this water ("" = any water).
    public static func lastDive(in data: AppData, diverID: String, water: String) -> Dive? {
        data.dives(of: diverID).last { water.isEmpty || $0.water == water }
    }

    /// A new dive for a diver: place, water, ticks, buddies, centre, boat — and the diver's own gases (empty again at the end
    /// of the dive), suit, weights and equipment — copied from the last dive of the same water. Depth, time, notes and
    /// numbers always start empty; the number is the next one.
    public static func newDive(in data: AppData, diverID: String, water: String, day: String, numberAfter: String? = nil) -> Dive {
        var d = Dive()
        d.day = day
        d.water = water
        var part = DiverPart(diverID: diverID)
        part.number = nextNumber(in: data, diverID: diverID, after: numberAfter)
        if let last = lastDive(in: data, diverID: diverID, water: water) {
            d.water = last.water
            d.siteID = last.siteID; d.siteName = last.siteName
            d.ticks = last.ticks
            d.buddyIDs = last.buddyIDs; d.guideID = last.guideID; d.centreID = last.centreID; d.boat = last.boat
            if let lp = data.part(last, diverID) {
                part.gases = lp.gases.map { fresh($0, keepRole: true) }
                part.suit = lp.suit; part.weightKg = lp.weightKg; part.equipmentIDs = lp.equipmentIDs
            }
        }
        d.parts = [part]
        return d
    }

    /// The next dive on the same page of a logbook: the dive just saved is the pattern (day, place, gases, buddies), the number goes on.
    public static func nextDive(after saved: Dive, in data: AppData, diverID: String) -> Dive {
        var d = Dive()
        d.day = saved.day; d.water = saved.water; d.siteID = saved.siteID; d.siteName = saved.siteName; d.tripID = saved.tripID
        d.ticks = saved.ticks; d.buddyIDs = saved.buddyIDs; d.guideID = saved.guideID; d.centreID = saved.centreID; d.boat = saved.boat
        d.scan = saved.scan
        d.meta.origin = saved.meta.origin
        let sp = saved.parts.first { $0.diverID == diverID }
        var p = DiverPart(diverID: diverID)
        p.number = nextNumber(in: data, diverID: diverID, after: sp?.number)
        if let sp { p.gases = sp.gases.map { fresh($0, keepRole: true) }; p.suit = sp.suit; p.weightKg = sp.weightKg; p.equipmentIDs = sp.equipmentIDs }
        d.parts = [p]
        return d
    }

    /// "Maria dived too": her part starts from what is shared by nature (depth, time, stops, the mix and size of the
    /// cylinder) and from her own last dive for her suit and weights. Every value can be changed afterwards.
    public static func partnerPart(copying main: DiverPart, partnerID: String, in data: AppData) -> DiverPart {
        var p = DiverPart(diverID: partnerID)
        p.number = nextNumber(in: data, diverID: partnerID)
        p.maxDepth = main.maxDepth; p.avgDepth = main.avgDepth; p.minutes = main.minutes
        p.stops = main.stops.map { var s = Stop(); s.depth = $0.depth; s.minutes = $0.minutes; s.gas = $0.gas; return s }
        p.gases = main.gases.map { var g = fresh($0, keepRole: true); g.startBar = $0.startBar; return g }
        if let last = data.dives(of: partnerID).last, let lp = data.part(last, partnerID) {
            p.suit = lp.suit; p.weightKg = lp.weightKg; p.equipmentIDs = lp.equipmentIDs
        }
        return p
    }

    private static func fresh(_ g: GasUse, keepRole: Bool) -> GasUse {
        var n = GasUse()
        n.role = keepRole ? g.role : ""
        n.o2 = g.o2; n.he = g.he; n.litres = g.litres; n.startBar = g.startBar; n.endBar = 0
        return n
    }

    // MARK: What can be marked "to check"

    /// The field names a best guess can be marked with (they are what `meta.toCheck` holds and what the dive page shows).
    public static let checkable: [String] = ["day", "time", "place", "depth", "average depth", "minutes", "gas", "pressure", "weights", "suit", "water temperature", "visibility", "notes", "number"]

    public static func canCheck(_ name: String) -> Bool { checkable.contains(name) }

    /// Adds names to the "to check" list: only ones that can be checked, each once, in the order they came.
    public static func addToCheck(_ meta: inout Meta, _ names: [String]) {
        for n in names where canCheck(n) && !meta.toCheck.contains(n) { meta.toCheck.append(n) }
    }

    // MARK: What is still missing on a dive

    /// What a dive still lacks to be "Full", in plain words (empty when it is full).
    public static func missing(_ d: Dive, place: String) -> [String] {
        var out: [String] = []
        if !Day.isValid(d.day) { out.append("the day") }
        if place.isEmpty { out.append("the place") }
        if !d.parts.contains(where: { $0.maxDepth > 0 }) { out.append("max depth") }
        if !d.parts.contains(where: { $0.minutes > 0 }) { out.append("dive time") }
        let more = d.parts.contains { !$0.gases.isEmpty } || d.waterTemp != nil || d.visibility != nil || !d.notes.isEmpty || !d.notesPerformed.isEmpty
        if !more { out.append("gas, conditions or notes") }
        return out
    }

    // MARK: Small helpers for the editor

    /// Suits used so far, the most used first, so a suit is picked and not typed.
    public static func suits(in data: AppData) -> [String] {
        var count: [String: Int] = [:]
        for d in data.live(data.dives) { for p in d.parts where !p.suit.isEmpty { count[p.suit, default: 0] += 1 } }
        return count.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.map(\.key)
    }

    /// The quick buttons of a near miss.
    public static let nearMissKinds: [(value: String, title: String)] = [
        ("gas", "Gas"), ("equipment", "Equipment"), ("buddy", "Buddy"), ("navigation", "Navigation"), ("ascent", "Ascent"), ("entanglement", "Entanglement"), ("other", "Other"),
    ]

    /// Common mixes for a quick pick: name, oxygen, helium.
    public static let mixes: [(name: String, o2: Int, he: Int)] = [
        ("Air", 21, 0), ("EAN32", 32, 0), ("EAN36", 36, 0), ("EAN40", 40, 0), ("EAN50", 50, 0), ("Oxygen", 100, 0), ("Tx 21/35", 21, 35), ("Tx 18/45", 18, 45), ("Tx 10/70", 10, 70),
    ]
}
