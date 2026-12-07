import Foundation

// The rules of the Numbers screen: what is counted, in which order, with which words. Worked out from the
// records and never stored. No SwiftUI here, so every rule can be tested in seconds.

public struct CountBar: Equatable, Identifiable {
    public var id: String { key }
    /// What identifies the bar (a water's raw value, a tick, a site id …).
    public var key: String
    public var label: String
    public var count: Int
    public init(key: String, label: String, count: Int) { self.key = key; self.label = label; self.count = count }
}

public struct YearCount: Equatable, Identifiable {
    public var id: Int { year }
    public var year: Int
    public var count: Int
    public init(year: Int, count: Int) { self.year = year; self.count = count }
}

/// One record ("Deepest 52.3 m") with the dive it comes from.
public struct RecordLine: Equatable, Identifiable {
    public var id: String { title }
    public var title: String
    public var value: String
    /// "14 Aug 2026 · Coral wall".
    public var detail: String
    public var diveID: String
    public init(title: String, value: String, detail: String, diveID: String) { self.title = title; self.value = value; self.detail = detail; self.diveID = diveID }
}

public struct ScubaNumbers: Equatable {
    public var dives = 0
    public var minutes = 0.0
    public var records: [RecordLine] = []
    /// Dives both divers were on (0 when there is no other diver).
    public var together = 0
    public var perYear: [YearCount] = []
    public var byWater: [CountBar] = []
    public var byTick: [CountBar] = []
    public var depthBands: [CountBar] = []
    public var topSites: [CountBar] = []
    public var topCountries: [CountBar] = []
    public var topBuddies: [CountBar] = []
    public var places = 0
    public var countries = 0
    public init() {}
}

public struct FreeNumbers: Equatable {
    public var sessions = 0
    /// Clean training dives only — a blackout or a shaky surfacing is never a personal best.
    public var bests: [Best] = []
    public var perYear: [YearCount] = []
    public init() {}
}

public enum NumbersRules {
    /// The depth bands: lower end included, upper end not. A dive of exactly 30 m is in "30–40 m".
    public static let bands: [(low: Double, high: Double?, label: String)] = [
        (0, 10, "0–10 m"), (10, 20, "10–20 m"), (20, 30, "20–30 m"), (30, 40, "30–40 m"), (40, 60, "40–60 m"), (60, nil, "60 m and deeper"),
    ]

    public static func band(of depth: Double) -> String? {
        guard depth > 0 else { return nil }
        return bands.first { b in depth >= b.low && (b.high.map { depth < $0 } ?? true) }?.label
    }

    /// Years from the first to the last, none left out (a year without a dive counts 0), so a chart's axis is a true axis.
    public static func yearCounts(_ byYear: [String: Int]) -> [YearCount] {
        let years = byYear.keys.compactMap { Int($0) }
        guard let lo = years.min(), let hi = years.max() else { return [] }
        return (lo...hi).map { YearCount(year: $0, count: byYear[String($0)] ?? 0) }
    }

    /// "142 h 30 min" — hours are never grouped into a year-like figure with a space except from 1 000.
    public static func longTime(minutes: Double) -> String {
        let n = Int(minutes.rounded())
        return n >= 60 ? "\(Num.grouped(n / 60)) h \(n % 60) min" : "\(n) min"
    }

    private static func ranked(_ counts: [String: Int], label: (String) -> String, top: Int) -> [CountBar] {
        counts.map { CountBar(key: $0.key, label: label($0.key), count: $0.value) }
            .sorted { ($1.count, $0.label) < ($0.count, $1.label) }
            .prefix(top).map { $0 }
    }

    /// Everything the scuba part of the Numbers screen shows, for one diver. `otherID` is the other diver, for "together".
    public static func scuba(_ data: AppData, diverID: String, otherID: String? = nil) -> ScubaNumbers {
        var n = ScubaNumbers()
        var byYear: [String: Int] = [:], byWater: [String: Int] = [:], byTick: [String: Int] = [:], bandCount: [String: Int] = [:]
        var sites: [String: Int] = [:], siteLabel: [String: String] = [:], countries: [String: Int] = [:], buddies: [String: Int] = [:]
        var deepest: (Double, Dive)?, longest: (Double, Dive)?, coldest: (Double, Dive)?, warmest: (Double, Dive)?
        for d in data.dives(of: diverID) {
            guard let p = data.part(d, diverID) else { continue }
            n.dives += 1
            n.minutes += p.minutes
            let y = Day.year(d.day)
            if !y.isEmpty { byYear[y, default: 0] += 1 }
            byWater[d.water, default: 0] += 1
            for t in d.ticks { byTick[t, default: 0] += 1 }
            if let b = band(of: p.maxDepth) { bandCount[b, default: 0] += 1 }
            if p.maxDepth > (deepest?.0 ?? 0) { deepest = (p.maxDepth, d) }
            if p.minutes > (longest?.0 ?? 0) { longest = (p.minutes, d) }
            if let t = d.waterTemp {
                if t < (coldest?.0 ?? .infinity) { coldest = (t, d) }
                if t > (warmest?.0 ?? -.infinity) { warmest = (t, d) }
            }
            let place = data.placeName(d)
            if !place.isEmpty {
                let key = d.siteID.isEmpty ? "name:" + place.lowercased() : d.siteID
                sites[key, default: 0] += 1
                siteLabel[key] = place
            }
            if let c = data.site(d.siteID)?.country, !c.isEmpty { countries[c, default: 0] += 1 }
            for b in d.buddyIDs { buddies[b, default: 0] += 1 }
        }
        func line(_ title: String, _ hit: (Double, Dive)?, _ text: (Double) -> String) -> RecordLine? {
            guard let (v, d) = hit else { return nil }
            let place = data.placeName(d)
            return RecordLine(title: title, value: text(v), detail: [Day.shown(d.day), place].filter { !$0.isEmpty }.joined(separator: " · "), diveID: d.id)
        }
        n.records = [
            line("Deepest", deepest) { Num.text($0) + " m" },
            line("Longest", longest) { longTime(minutes: $0) },
            line("Coldest water", coldest) { Num.text($0) + " °C" },
            line("Warmest water", warmest) { Num.text($0) + " °C" },
        ].compactMap { $0 }
        if let other = otherID { n.together = data.divesTogether(diverID, other).count }
        n.perYear = yearCounts(byYear)
        n.byWater = (Water.allCases.map(\.rawValue) + [""]).compactMap { k in
            byWater[k].map { CountBar(key: k, label: Water.of(k)?.title ?? "Water not said", count: $0) }
        }
        n.byTick = byTick.compactMap { k, v in DiveTick(rawValue: k).map { CountBar(key: k, label: $0.title, count: v) } }
            .sorted { ($1.count, $0.label) < ($0.count, $1.label) }
        n.depthBands = bands.map { CountBar(key: $0.label, label: $0.label, count: bandCount[$0.label] ?? 0) }
        n.places = sites.count
        n.countries = countries.count
        n.topSites = ranked(sites, label: { siteLabel[$0] ?? $0 }, top: 8)
        n.topCountries = ranked(countries, label: { $0 }, top: 6)
        n.topBuddies = ranked(buddies, label: { data.contact($0)?.name ?? "" }, top: 6).filter { !$0.label.isEmpty }
        return n
    }

    public static func free(_ data: AppData, diverID: String) -> FreeNumbers {
        var f = FreeNumbers()
        var byYear: [String: Int] = [:]
        for s in data.liveSessions where s.diverID == diverID {
            f.sessions += 1
            let y = Day.year(s.day)
            if !y.isEmpty { byYear[y, default: 0] += 1 }
        }
        f.perYear = yearCounts(byYear)
        f.bests = PersonalBests.cleanTraining(data, diverID: diverID)
        return f
    }

    private static func single(_ plural: String) -> String { plural.hasSuffix("s") ? String(plural.dropLast()) : plural }
    /// One calm sentence above a chart. Says what is there, never judges.
    public static func yearSentence(_ years: [YearCount], noun: String) -> String {
        let total = years.map(\.count).reduce(0, +)
        guard let first = years.first, let last = years.last, total > 0 else { return "" }
        let top = years.max { $0.count < $1.count }!
        if first.year == last.year { return "\(Num.count(total, single(noun), noun)) in \(first.year)." }
        return "\(Num.count(total, single(noun), noun)) from \(first.year) to \(last.year). Most in \(top.year): \(Num.grouped(top.count))."
    }
}
