import Foundation

// The rules of the logbook, worked out from the records and never stored: the count by date, how complete a
// dive is, air use, stars, personal bests, what is due. Every figure the app works out is shown with the
// word "calculated" and can be typed over.

// MARK: - Order and numbers

public enum DiveOrder {
    /// A text that sorts dives by day and time; a dive with only a year sorts first in that year.
    /// Same day and no time (most dives typed from old logbooks): the number as written decides, then when it was typed.
    public static func key(_ d: Dive) -> String {
        let n = d.parts.compactMap { Int($0.number.filter(\.isNumber)) }.min().map { String(format: "%09d", min($0, 999_999_999)) } ?? "999999999"
        let made = String(format: "%015.3f", max(0, d.meta.createdAt.timeIntervalSince1970))
        return pad(d.day) + " " + (d.timeIn.isEmpty ? "99:99" : d.timeIn) + " " + n + " " + made + " " + d.id
    }
    public static func key(_ s: FreeSession) -> String { pad(s.day) + " " + (s.timeStart.isEmpty ? "99:99" : s.timeStart) + " " + s.id }
    static func pad(_ day: String) -> String {
        switch day.count { case 4: day + "-00-00"; case 7: day + "-00"; case 10: day; default: "0000-00-00" }
    }
}

public extension AppData {
    /// How many dives a diver has — counted, not sorted (the board and the search field ask this often).
    func diveCount(of diverID: String) -> Int { dives.reduce(0) { $0 + (!$1.isRemoved && $1.parts.contains { $0.diverID == diverID } ? 1 : 0) } }
    /// A diver's own facts of a dive, if the diver was on it.
    func part(_ d: Dive, _ diverID: String) -> DiverPart? { d.parts.first { $0.diverID == diverID } }
    /// The live dives a diver was on, oldest first.
    func dives(of diverID: String) -> [Dive] {
        live(dives).filter { d in d.parts.contains { $0.diverID == diverID } }.sorted(byKey: { DiveOrder.key($0) })
    }
    /// All live dives, newest first.
    var divesNewestFirst: [Dive] { live(dives).sorted(byKey: { DiveOrder.key($0) }, descending: true) }
    /// Live freediving sessions the person has saved. A draft made by "Log this session" from a plan (origin "plan-draft")
    /// is never one of them: it is not counted, listed or printed until he saves it.
    var liveSessions: [FreeSession] { live(sessions).filter { $0.meta.origin != "plan-draft" } }
    var sessionsNewestFirst: [FreeSession] { liveSessions.sorted(byKey: { DiveOrder.key($0) }, descending: true) }
    /// Dives both the owner and the other diver were on.
    func divesTogether(_ a: String, _ b: String) -> [Dive] {
        live(dives).filter { d in d.parts.contains { $0.diverID == a } && d.parts.contains { $0.diverID == b } }
    }
    /// The count by date for every dive of a diver: 1 for the oldest dive in the app.
    func countByDate(of diverID: String) -> [String: Int] {
        var out: [String: Int] = [:]
        for (i, d) in dives(of: diverID).enumerated() { out[d.id] = i + 1 }
        return out
    }
}

/// How much of a dive is filled in. Thin old dives count as dives; each shows how complete it is.
public enum Completeness: String, CaseIterable {
    case skeleton, basic, full
    public var title: String { switch self { case .skeleton: "Skeleton"; case .basic: "Basic"; case .full: "Full" } }
    public var meaning: String {
        switch self {
        case .skeleton: "Only a number or a date"
        case .basic: "Date, place, depth and time"
        case .full: "Basic, plus gas pressures, conditions or notes"
        }
    }
    public var symbol: String { switch self { case .skeleton: "battery.25percent"; case .basic: "battery.50percent"; case .full: "battery.100percent" } }

    public static func of(_ d: Dive, place: String) -> Completeness {
        let hasDepthTime = d.parts.contains { $0.maxDepth > 0 && $0.minutes > 0 }
        guard Day.isValid(d.day), !place.isEmpty, hasDepthTime else { return .skeleton }
        // A gas row copied from the last dive (mix and cylinder, no pressures) is not yet something he filled in.
        let more = d.parts.contains { $0.gases.contains { $0.startBar > 0 || $0.endBar > 0 } } || d.waterTemp != nil || d.visibility != nil || !d.notes.isEmpty || !d.notesPerformed.isEmpty
        return more ? .full : .basic
    }
}

// MARK: - Calculated figures (for the log only — never for planning a dive)

public enum Calc {
    /// Pressure in bar at a depth in metres of sea water.
    public static func bar(atDepth m: Double) -> Double { m / 10 + 1 }
    /// Litres of gas breathed from one cylinder. Needs both pressures: an empty end pressure (0) means "not said",
    /// never "breathed empty".
    public static func litres(_ g: GasUse) -> Double {
        guard g.startBar > 0, g.endBar > 0 else { return 0 }
        return max(0, g.startBar - g.endBar) * g.litres
    }
    /// The pressures as words: "200 to 50 bar", "from 200 bar", "down to 50 bar"; nil when neither is said.
    public static func pressureText(_ g: GasUse, arrow: Bool = false) -> String? {
        switch (g.startBar > 0, g.endBar > 0) {
        case (true, true): return "\(Num.text(g.startBar))\(arrow ? " → " : " to ")\(Num.text(g.endBar)) bar"
        case (true, false): return "from \(Num.text(g.startBar)) bar"
        case (false, true): return "down to \(Num.text(g.endBar)) bar"
        default: return nil
        }
    }
    /// Air use at the surface in litres per minute, from the back gas and the average depth
    /// (or two thirds of the deepest point when no average is known). Nil when a figure is missing.
    public static func sac(_ p: DiverPart) -> Double? {
        guard p.minutes > 0 else { return nil }
        let used = p.gases.filter { $0.role.lowercased() != "deco" && $0.role.lowercased() != "stage" }.map(litres).reduce(0, +)
        let depth = p.avgDepth > 0 ? p.avgDepth : p.maxDepth * 2 / 3
        guard used > 0, depth > 0 else { return nil }
        return used / p.minutes / bar(atDepth: depth)
    }
    /// The air use to show: what the diver typed, else what the app worked out.
    public static func sacShown(_ p: DiverPart) -> (value: Double, calculated: Bool)? {
        if p.sacTyped > 0 { return (p.sacTyped, false) }
        return sac(p).map { ($0, true) }
    }
    /// Oxygen pressure of a mix at a depth.
    public static func pO2(o2: Int, depth: Double) -> Double { Double(o2) / 100 * bar(atDepth: depth) }
    /// The deepest point a mix reaches a given oxygen pressure (1.4 by default), in whole metres.
    public static func mod(o2: Int, limit: Double = 1.4) -> Double? {
        guard o2 > 0 else { return nil }
        return ((limit / (Double(o2) / 100) - 1) * 10).rounded(.down)
    }
    /// Equivalent narcotic depth of a mix with helium (oxygen counted as narcotic), in metres.
    public static func end(he: Int, depth: Double) -> Double { max(0, (1 - Double(he) / 100) * (depth + 10) - 10) }
    /// "32/0" → "EAN32", "21/0" → "Air", "18/45" → "Tx 18/45", "100/0" → "Oxygen".
    public static func mixName(o2: Int, he: Int) -> String {
        if he > 0 { return "Tx \(o2)/\(he)" }
        if o2 == 21 { return "Air" }
        if o2 == 100 { return "Oxygen" }
        return "EAN\(o2)"
    }
    /// Oxygen tolerance units for the whole dive at its average depth on the back gas (a rough log figure).
    public static func otu(_ p: DiverPart) -> Double? {
        guard p.minutes > 0, let g = p.gases.first else { return nil }
        let depth = p.avgDepth > 0 ? p.avgDepth : p.maxDepth * 2 / 3
        let po2 = pO2(o2: g.o2, depth: depth)
        guard po2 > 0.5 else { return 0 }
        return p.minutes * pow((po2 - 0.5) / 0.5, 0.83)
    }
}

// MARK: - Stars: round numbers and firsts

public struct StarReason: Equatable, Identifiable {
    public var id: String { diveID + "|" + text }
    public var diveID: String
    public var diverID: String
    public var text: String
    public init(diveID: String, diverID: String, text: String) { self.diveID = diveID; self.diverID = diverID; self.text = text }
}

public enum Milestones {
    /// Dive numbers that get a star: 1, 100, 250, 500, 750, 1 000, then every 500.
    public static func isRound(_ n: Int) -> Bool {
        if [1, 100, 250, 500, 750, 1000].contains(n) { return true }
        return n > 1000 && n % 500 == 0
    }
    /// Why each dive of a diver has a star (by rule): a round count by date, or the first dive of a water or a tick.
    public static func stars(in data: AppData, diverID: String) -> [StarReason] {
        var out: [StarReason] = []
        var seenWater: Set<String> = [], seenTick: Set<String> = []
        let name = data.diver(diverID)?.firstName ?? ""
        for (i, d) in data.dives(of: diverID).enumerated() {
            let n = i + 1
            if isRound(n) && n > 1 { out.append(StarReason(diveID: d.id, diverID: diverID, text: "\(name)'s dive \(Num.grouped(n))")) }
            if n == 1 { out.append(StarReason(diveID: d.id, diverID: diverID, text: "\(name)'s first dive")) }
            if let w = Water.of(d.water), !seenWater.contains(w.rawValue) {
                seenWater.insert(w.rawValue)
                if n > 1, w != .home, w != .pool { out.append(StarReason(diveID: d.id, diverID: diverID, text: "\(name)'s first \(w.title.lowercased()) dive")) }
            }
            for t in d.ticks where !seenTick.contains(t) {
                seenTick.insert(t)
                if let tick = DiveTick(rawValue: t), [.deco, .trimix, .wreck, .cave, .night].contains(tick), n > 1 {
                    out.append(StarReason(diveID: d.id, diverID: diverID, text: "\(name)'s first \(tick.title.lowercased()) dive"))
                }
            }
        }
        return out
    }
    /// Every star by rule, for all divers.
    public static func allStars(in data: AppData) -> [StarReason] { data.liveDivers.flatMap { stars(in: data, diverID: $0.id) } }
    /// Dive ids that carry a star, by rule or by hand.
    public static func starredDiveIDs(in data: AppData) -> Set<String> {
        Set(allStars(in: data).map(\.diveID)).union(data.live(data.dives).filter(\.starred).map(\.id))
    }
}

// MARK: - Freediving: personal bests and points

public struct Best: Equatable, Identifiable {
    public var id: String { discipline + "|" + sourceID }
    public var discipline: String
    public var value: Double
    public var day: String
    /// The session or competition it comes from.
    public var sourceID: String
    public init(discipline: String, value: Double, day: String, sourceID: String) { self.discipline = discipline; self.value = value; self.day = day; self.sourceID = sourceID }
}

public enum PersonalBests {
    /// The number a discipline is measured by.
    public static func value(_ f: FreeDive) -> Double {
        switch Discipline.of(f.discipline)?.measure { case .seconds: f.seconds; case .distance: f.distance; case .depth: f.depth; case nil: 0 }
    }
    /// List 1 — every dive. A blackout or a shaky surfacing is never a personal best.
    public static func everyDive(_ data: AppData, diverID: String) -> [Best] { training(data, diverID: diverID) { $0.event.isEmpty } }
    /// List 2 — clean training dives only.
    public static func cleanTraining(_ data: AppData, diverID: String) -> [Best] { training(data, diverID: diverID) { $0.event.isEmpty && !$0.unclean } }
    /// List 3 — competition dives the judges approved (white card).
    public static func competition(_ data: AppData, diverID: String) -> [Best] {
        var best: [String: Best] = [:]
        for c in data.live(data.competitions) {
            for s in c.starts where s.diverID == diverID && s.card == Card.white.rawValue && s.reached > 0 {
                let day = s.day.isEmpty ? c.startDay : s.day
                if s.reached > (best[s.discipline]?.value ?? 0) { best[s.discipline] = Best(discipline: s.discipline, value: s.reached, day: day, sourceID: c.id) }
            }
        }
        return ordered(best)
    }
    private static func training(_ data: AppData, diverID: String, _ counts: (FreeDive) -> Bool) -> [Best] {
        var best: [String: Best] = [:]
        for s in data.liveSessions where s.diverID == diverID && s.kind != SessionKind.dry.rawValue {
            for f in s.dives where counts(f) {
                let v = value(f)
                if v > (best[f.discipline]?.value ?? 0) { best[f.discipline] = Best(discipline: f.discipline, value: v, day: s.day, sourceID: s.id) }
            }
        }
        return ordered(best)
    }
    private static func ordered(_ best: [String: Best]) -> [Best] {
        Discipline.allCases.compactMap { best[$0.rawValue] } + best.values.filter { Discipline.of($0.discipline) == nil }.sorted { $0.discipline < $1.discipline }
    }
}

public enum AidaPoints {
    /// Points before penalties: whole seconds or whole metres times the discipline's factor.
    public static func raw(discipline: String, reached: Double) -> Double {
        guard let d = Discipline.of(discipline) else { return 0 }
        return (reached.rounded(.down) * d.aidaPointsPerUnit * 10).rounded() / 10
    }
    /// Points after the penalties as the judges wrote them; a red card gives none.
    public static func final(_ s: CompStart) -> Double {
        if s.card == Card.red.rawValue { return 0 }
        return max(0, raw(discipline: s.discipline, reached: s.reached) - s.penalties.values.reduce(0, +))
    }
}

/// "5:12" for 312 seconds; "62 m" for metres.
public enum FreeFormat {
    public static func time(_ seconds: Double) -> String {
        guard seconds.isFinite, abs(seconds) < 1e9 else { return "–" }
        let s = Int(seconds.rounded())
        return "\(s / 60):" + String(format: "%02d", s % 60)
    }
    public static func value(_ v: Double, discipline: String) -> String {
        Discipline.of(discipline)?.measure == .seconds ? time(v) : Num.text(v) + " m"
    }
}

/// Numbers as the logbook shows them: no ".0", one decimal at most, a space between thousands, never on a year.
public enum Num {
    public static func text(_ v: Double, decimals: Int = 1) -> String {
        guard v.isFinite, abs(v) < 1e15 else { return "–" }
        if v == v.rounded() { return grouped(Int(v)) }
        return String(format: "%.\(decimals)f", v)
    }
    public static func grouped(_ n: Int) -> String {
        let s = String(abs(n))
        var out = ""
        for (i, ch) in s.reversed().enumerated() { if i > 0 && i % 3 == 0 { out.append(" ") }; out.append(ch) }
        return (n < 0 ? "-" : "") + String(out.reversed())
    }
    /// "1 dive", "2 380 dives": a count with its noun, right for one.
    public static func count(_ n: Int, _ one: String, _ many: String) -> String {
        "\(grouped(n)) \(n == 1 ? one : many)"
    }
    /// "48 min", "1 h 12 min".
    public static func minutes(_ m: Double) -> String {
        guard m.isFinite, abs(m) < 1e9 else { return "–" }
        let n = Int(m.rounded())
        return n >= 60 ? "\(n / 60) h \(n % 60) min" : "\(n) min"
    }
}

// MARK: - The numbers of a diving life

public struct Totals: Equatable {
    public var dives = 0
    public var minutes = 0.0
    public var deepest = 0.0
    public var longest = 0.0
    public var byYear: [String: Int] = [:]
    public var byWater: [String: Int] = [:]
    public var places = 0
    public var countries = 0
    public var hours: Double { minutes / 60 }
}

public enum Numbers {
    public static func totals(_ data: AppData, diverID: String) -> Totals {
        var t = Totals()
        var places: Set<String> = [], countries: Set<String> = []
        for d in data.dives(of: diverID) {
            guard let p = data.part(d, diverID) else { continue }
            t.dives += 1
            t.minutes += p.minutes
            t.deepest = max(t.deepest, p.maxDepth)
            t.longest = max(t.longest, p.minutes)
            let y = Day.year(d.day)
            if !y.isEmpty { t.byYear[y, default: 0] += 1 }
            if !d.water.isEmpty { t.byWater[d.water, default: 0] += 1 }
            let place = data.placeName(d)
            if !place.isEmpty { places.insert(place.lowercased()) }
            if let c = data.site(d.siteID)?.country, !c.isEmpty { countries.insert(c.lowercased()) }
        }
        t.places = places.count
        t.countries = countries.count
        return t
    }
    /// Students taught and certifications issued over the instructor years.
    public static func teaching(_ data: AppData, diverID: String) -> (students: Int, certifications: Int, years: Int) {
        let rows = data.live(data.career).filter { $0.diverID == diverID && $0.kind == "numbers" }
        return (rows.map(\.students).reduce(0, +), rows.map(\.certifications).reduce(0, +), Set(rows.map { Day.year($0.day) }.filter { !$0.isEmpty }).count)
    }
    /// Dives on today's day and month in earlier years, newest first.
    public static func onThisDay(_ data: AppData, today: String = Day.today) -> [Dive] {
        guard today.count == 10 else { return [] }
        let md = today.suffix(5)
        return data.divesNewestFirst.filter { $0.day.count == 10 && $0.day.suffix(5) == md && $0.day < today }
    }
    /// Dives and hours in the water for every piece of equipment.
    public static func gearUse(_ data: AppData) -> [String: (dives: Int, minutes: Double)] {
        var out: [String: (dives: Int, minutes: Double)] = [:]
        for d in data.live(data.dives) { for p in d.parts { for g in p.equipmentIDs {
            let have = out[g] ?? (0, 0)
            out[g] = (have.dives + 1, have.minutes + p.minutes)
        } } }
        return out
    }
    /// The first dive each kind of sea life was seen on.
    public static func firstSightings(_ data: AppData) -> [String: Dive] {
        var out: [String: Dive] = [:]
        for d in data.live(data.dives).sorted(byKey: { DiveOrder.key($0) }) { for s in d.speciesIDs where out[s] == nil { out[s] = d } }
        return out
    }
}

// MARK: - What is due

public struct Due: Equatable, Identifiable {
    public var id: String
    public var title: String
    public var detail: String
    public var day: String
    /// "service", "test", "paper", "medical", "reminder", "followUp".
    public var kind: String
    /// The record to open.
    public var linkID: String
    public init(id: String, title: String, detail: String, day: String, kind: String, linkID: String) {
        self.id = id; self.title = title; self.detail = detail; self.day = day; self.kind = kind; self.linkID = linkID
    }
}

public enum DueRules {
    /// The day a service or test of this kind is next due for a piece of equipment ("" when there is no plan).
    public static func nextDay(_ g: Gear, what: String, everyMonths: Int) -> String {
        guard everyMonths > 0 else { return "" }
        let last = g.service.filter { $0.what == what && Day.isValid($0.day) }.map(\.day).max() ?? (Day.isValid(g.boughtDay) ? g.boughtDay : "")
        guard !last.isEmpty else { return "" }
        return Day.adding(last, months: everyMonths) ?? ""
    }
    /// Everything with a day, soonest first: equipment service and cylinder tests, papers that run out,
    /// dive medicals, the diver's own reminders and follow-ups after a blackout.
    public static func all(_ data: AppData) -> [Due] {
        var out: [Due] = []
        for g in data.live(data.gear) where !g.retired {
            for (what, months, word) in [("service", g.serviceEveryMonths, "Service"), ("visual test", g.visualEveryMonths, "Visual test"), ("hydro test", g.hydroEveryMonths, "Pressure test")] {
                let day = nextDay(g, what: what, everyMonths: months)
                if !day.isEmpty { out.append(Due(id: g.id + "|" + what, title: "\(word): \(g.name)", detail: "Every \(months) months", day: day, kind: what == "service" ? "service" : "test", linkID: g.id)) }
            }
        }
        for c in data.live(data.certificates) where Day.isValid(c.expiryDay) {
            let who = data.diver(c.diverID)?.firstName ?? ""
            out.append(Due(id: c.id, title: (c.title.isEmpty ? (PaperKind(rawValue: c.kind)?.title ?? "Paper") : c.title) + " runs out", detail: who, day: c.expiryDay, kind: "paper", linkID: c.id))
        }
        for m in data.live(data.medical) where Day.isValid(m.validUntil) {
            out.append(Due(id: m.id, title: "Dive medical runs out", detail: data.diver(m.diverID)?.firstName ?? "", day: m.validUntil, kind: "medical", linkID: m.id))
        }
        for r in data.live(data.reminders) where Day.isValid(r.dueDay) && r.doneDay.isEmpty {
            out.append(Due(id: r.id, title: r.title, detail: data.diver(r.diverID)?.firstName ?? "", day: r.dueDay, kind: "reminder", linkID: r.id))
        }
        for s in data.liveSessions where Day.isValid(s.followUpDay) && !s.followUpDone {
            out.append(Due(id: s.id + "|followUp", title: "Look back at the session of \(Day.shown(s.day))", detail: data.diver(s.diverID)?.firstName ?? "", day: s.followUpDay, kind: "followUp", linkID: s.id))
        }
        return out.sorted { ($0.day, $0.title) < ($1.day, $1.title) }
    }
    /// Due within the next `days` days, or overdue.
    public static func soon(_ data: AppData, today: String = Day.today, days: Int = 60) -> [Due] {
        let limit = Day.adding(today, days: days) ?? today
        return all(data).filter { $0.day <= limit }
    }
}

// MARK: - Old logbooks

public enum BookRules {
    /// Dives typed from a scanned logbook, in page order.
    public static func dives(of book: ScanBook, in data: AppData) -> [Dive] {
        data.live(data.dives).filter { $0.scan.bookID == book.id }.sorted { ($0.scan.page, DiveOrder.key($0)) < ($1.scan.page, DiveOrder.key($1)) }
    }
    /// "12 of 40 pages done".
    public static func progress(_ b: ScanBook) -> String { "\(Set(b.pagesDone).count) of \(Num.count(b.pages, "page", "pages")) done" }
    /// Fields of a dive that hold a best guess and wait to be checked.
    public static func toCheckCount(_ data: AppData) -> Int { data.live(data.dives).filter { !$0.meta.toCheck.isEmpty }.count + data.liveSessions.filter { !$0.meta.toCheck.isEmpty }.count }
}
