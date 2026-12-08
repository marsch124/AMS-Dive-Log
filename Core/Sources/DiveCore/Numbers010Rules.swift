import Foundation

// AMS Dive Log 0.10, the numbers lane: the rules behind the drawn profile, the surface interval, "same as the last dive",
// air-use trend, hours under water, the year in review, the world map, months at a site, the freediving best curve,
// the "to check" walk, the one search box and the classic logbook page. No screens here, so every rule is tested in seconds.
// 🚨 Old dives often have only a year or a month as day: every rule here copes with that (it leaves the dive out, never guesses).

// MARK: - 8. A drawn profile when there is no computer data

public struct DrawnPoint: Equatable {
    public var minute: Double
    public var depth: Double
    public init(_ minute: Double, _ depth: Double) { self.minute = minute; self.depth = depth }
}

public enum DrawnProfile {
    /// Descent 18 m/min, ascent 9 m/min to 5 m, a 3-minute stop at 5 m when deeper than 10 m, then the last 5 m in a minute.
    /// When max depth and dive time leave no room for that, the descent, ascent and stop shrink together so the bottom keeps
    /// at least a tenth of the time. The last point is always the dive time at 0 m. Nil when depth or time is missing.
    public static func points(maxDepth: Double, minutes: Double) -> [DrawnPoint]? {
        guard maxDepth > 0, minutes > 0, maxDepth.isFinite, minutes.isFinite else { return nil }
        let stopDepth = 5.0
        let hasStop = maxDepth > 10
        var descent = maxDepth / 18
        var ascent = hasStop ? (maxDepth - stopDepth) / 9 : maxDepth / 9
        var stop = hasStop ? 3.0 : 0.0
        var last = hasStop ? 1.0 : 0.0
        let overhead = descent + ascent + stop + last
        let room = minutes * 0.9
        if overhead > room {
            let f = room / overhead
            descent *= f; ascent *= f; stop *= f; last *= f
        }
        let bottomEnd = minutes - ascent - stop - last
        var pts = [DrawnPoint(0, 0), DrawnPoint(descent, maxDepth), DrawnPoint(bottomEnd, maxDepth)]
        if hasStop {
            pts.append(DrawnPoint(bottomEnd + ascent, stopDepth))
            pts.append(DrawnPoint(bottomEnd + ascent + stop, stopDepth))
        }
        pts.append(DrawnPoint(minutes, 0))
        return pts
    }

    /// The words that stand with the picture, always.
    public static let caption = "Drawn from max depth and time — not measured"
}

// MARK: - 11. Surface interval

public struct SurfaceInterval: Equatable {
    public var minutes: Int
    /// The earlier dive and its number as the diver knows it ("1203", else the count by date).
    public var afterDiveID: String
    public var afterNumber: String
    /// "Surface interval 1 h 12 min after dive 1 203".
    public var sentence: String { "Surface interval \(Num.minutes(Double(minutes))) after dive \(afterNumber)" }
    /// For a list row: "1 h 12 min since dive 1 203".
    public var short: String { "\(Num.minutes(Double(minutes))) since dive \(afterNumber)" }
}

public enum SurfaceIntervalRules {
    /// "09:40" → minutes since midnight; nil for anything else.
    static func clock(_ t: String) -> Int? {
        let p = t.split(separator: ":")
        guard p.count == 2, let h = Int(p[0]), let m = Int(p[1]), (0..<24).contains(h), (0..<60).contains(m) else { return nil }
        return h * 60 + m
    }

    /// The surface interval of every dive of one diver that has one, keyed by dive id. A dive has one when it and the dive
    /// before it on the SAME full day both have a time in, and the earlier one has its dive time. An interval that comes out
    /// zero or negative (typed wrong) is left out, never shown.
    public static func all(_ data: AppData, diverID: String) -> [String: SurfaceInterval] {
        let byDay = Dictionary(grouping: data.dives(of: diverID).filter { Day.isExact($0.day) && clock($0.timeIn) != nil }, by: \.day)
        let counts = data.countByDate(of: diverID)
        var out: [String: SurfaceInterval] = [:]
        for (_, list) in byDay where list.count > 1 {
            let sorted = list.sorted { (clock($0.timeIn)!, DiveOrder.key($0)) < (clock($1.timeIn)!, DiveOrder.key($1)) }
            for i in 1..<sorted.count {
                let prev = sorted[i - 1], cur = sorted[i]
                guard let p = data.part(prev, diverID), p.minutes > 0 else { continue }
                let gap = clock(cur.timeIn)! - clock(prev.timeIn)! - Int(p.minutes.rounded())
                guard gap > 0 else { continue }
                let written = Int(p.number.filter(\.isNumber))
                let number = written.map { Num.grouped($0) } ?? counts[prev.id].map { Num.grouped($0) } ?? ""
                guard !number.isEmpty else { continue }
                out[cur.id] = SurfaceInterval(minutes: gap, afterDiveID: prev.id, afterNumber: number)
            }
        }
        return out
    }
}

// MARK: - 10. Same as the last dive

public enum SameAsLast {
    /// The diver's most recent dive in day and time order (a dive with only a year sorts first in that year), other than `excluding`.
    public static func lastDive(in data: AppData, diverID: String, excluding: String = "") -> Dive? {
        data.dives(of: diverID).last { $0.id != excluding }
    }

    /// Fills site, trip, water, buddies, and the diver's gas (empty end pressure), suit and weights from the last dive.
    /// Day, time, depth, time under water, notes and number stay as they were. Nil when there is no earlier dive.
    public static func applied(to dive: Dive, in data: AppData, diverID: String) -> Dive? {
        guard let last = lastDive(in: data, diverID: diverID, excluding: dive.id) else { return nil }
        var d = dive
        d.siteID = last.siteID; d.siteName = last.siteName; d.tripID = last.tripID; d.water = last.water; d.buddyIDs = last.buddyIDs
        if let lp = data.part(last, diverID) {
            var p = d.parts.first { $0.diverID == diverID } ?? DiverPart(diverID: diverID)
            p.gases = lp.gases.map { g in var n = GasUse(); n.role = g.role; n.o2 = g.o2; n.he = g.he; n.litres = g.litres; n.startBar = g.startBar; n.endBar = 0; return n }
            p.suit = lp.suit; p.weightKg = lp.weightKg
            if let i = d.parts.firstIndex(where: { $0.diverID == diverID }) { d.parts[i] = p } else { d.parts.append(p) }
        }
        return d
    }
}

// MARK: - 9. On this day

public enum OnThisDayRules {
    /// "3 dives · 1994, 2003, 2015" (years from the oldest; many years end in "+2 more"). Only full dates count — that is
    /// already so in `Numbers.onThisDay`.
    public static func line(_ dives: [Dive], maxYears: Int = 5) -> String {
        guard !dives.isEmpty else { return "" }
        let years = Array(Set(dives.map { Day.year($0.day) })).sorted()
        let shown = years.prefix(maxYears).joined(separator: ", ")
        let more = years.count > maxYears ? " +\(years.count - maxYears) more" : ""
        return "\(Num.count(dives.count, "dive", "dives")) · \(shown)\(more)"
    }
}

// MARK: - 12. Air use over the years

public struct SacYear: Equatable, Identifiable {
    public var id: Int { year }
    public var year: Int
    public var median: Double
    public var dives: Int
}

public enum SacTrend {
    public static func median(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        let s = values.sorted()
        return s.count % 2 == 1 ? s[s.count / 2] : (s[s.count / 2 - 1] + s[s.count / 2]) / 2
    }

    /// One median per year, over the dives that have an air use (typed or calculated). Years run oldest first;
    /// a year without such a dive is simply not there.
    public static func byYear(_ data: AppData, diverID: String) -> [SacYear] {
        var perYear: [Int: [Double]] = [:]
        for d in data.dives(of: diverID) {
            guard let y = Int(Day.year(d.day)), let p = data.part(d, diverID), let s = Calc.sacShown(p), s.value > 0, s.value.isFinite else { continue }
            perYear[y, default: []].append(s.value)
        }
        return perYear.keys.sorted().compactMap { y in median(perYear[y]!).map { SacYear(year: y, median: $0, dives: perYear[y]!.count) } }
    }

    public static func sentence(_ years: [SacYear]) -> String {
        guard let first = years.first, let last = years.last else { return "" }
        let n = years.map(\.dives).reduce(0, +)
        if years.count == 1 { return "Median air use \(Num.text(first.median)) l/min in \(first.year), from \(Num.count(n, "dive", "dives"))." }
        let word = last.median < first.median - 0.05 ? "went down" : (last.median > first.median + 0.05 ? "went up" : "stayed the same")
        return "Median air use \(word) from \(Num.text(first.median)) l/min in \(first.year) to \(Num.text(last.median)) l/min in \(last.year), over \(Num.count(n, "dive", "dives")). Worked out from typed or calculated figures."
    }
}

// MARK: - 40. Hours under water, in total and per decade

public struct HoursRow: Equatable, Identifiable {
    public var id: String { label }
    /// "1990s", or "Total".
    public var label: String
    public var scubaMinutes: Double
    /// Freediving breath-hold time, in seconds.
    public var freeSeconds: Double
    public init(label: String, scubaMinutes: Double, freeSeconds: Double) { self.label = label; self.scubaMinutes = scubaMinutes; self.freeSeconds = freeSeconds }
}

public enum HoursRules {
    public static func decade(_ year: Int) -> String { "\(year / 10 * 10)s" }

    /// Scuba dive time (minutes) and freediving time (seconds) apart, never added together. Dry training is not under water.
    /// A dive or session without a year counts in the total only.
    public static func rows(_ data: AppData, diverID: String) -> (total: HoursRow, decades: [HoursRow]) {
        var scuba: [String: Double] = [:], free: [String: Double] = [:]
        var tScuba = 0.0, tFree = 0.0
        for d in data.dives(of: diverID) {
            let m = data.part(d, diverID)?.minutes ?? 0
            tScuba += m
            if let y = Int(Day.year(d.day)) { scuba[decade(y), default: 0] += m }
        }
        for s in data.liveSessions where s.diverID == diverID && s.kind != SessionKind.dry.rawValue {
            let sec = s.dives.reduce(0) { $0 + $1.seconds }
            tFree += sec
            if let y = Int(Day.year(s.day)) { free[decade(y), default: 0] += sec }
        }
        let labels = Set(scuba.keys).union(free.keys).sorted()
        return (HoursRow(label: "Total", scubaMinutes: tScuba, freeSeconds: tFree),
                labels.map { HoursRow(label: $0, scubaMinutes: scuba[$0] ?? 0, freeSeconds: free[$0] ?? 0) })
    }

    /// "1 204 h 30 min" for minutes; "–" for none.
    public static func text(minutes: Double) -> String { minutes > 0 ? NumbersRules.longTime(minutes: minutes) : "–" }
    public static func text(seconds: Double) -> String { seconds > 0 ? NumbersRules.longTime(minutes: seconds / 60) : "–" }
}

// MARK: - 38. The year in review

public struct YearReview: Equatable {
    public var year: Int
    public var dives = 0
    public var minutes = 0.0
    public var deepest = 0.0
    public var deepestDiveID = ""
    public var longest = 0.0
    public var longestDiveID = ""
    /// Sites this diver dived for the first time this year.
    public var newSites: [String] = []
    public var countries: [String] = []
    public var buddies: [String] = []
    /// Sea life first seen this year (names).
    public var seaLifeFirsts: [String] = []
    public var freeSessions = 0
    /// The first photo of the first starred dive of the year; "" when there is none.
    public var bestPhotoFileID = ""
    public var bestPhotoDiveID = ""
}

public enum YearReviewRules {
    /// Years with at least one dive or freediving session of the diver, newest first.
    public static func years(_ data: AppData, diverID: String) -> [Int] {
        var s = Set(data.dives(of: diverID).compactMap { Int(Day.year($0.day)) })
        for f in data.liveSessions where f.diverID == diverID { if let y = Int(Day.year(f.day)) { s.insert(y) } }
        return s.sorted(by: >)
    }

    public static func of(_ data: AppData, diverID: String, year: Int) -> YearReview {
        var r = YearReview(year: year)
        var seenSites = Set<String>(), seenSpecies = Set<String>()
        var countries = Set<String>(), buddies = Set<String>()
        let stars = Milestones.starredDiveIDs(in: data)
        for d in data.dives(of: diverID) {            // oldest first, so "new" means the first time ever
            let y = Int(Day.year(d.day))
            let p = data.part(d, diverID)
            let place = data.placeName(d)
            let siteKey = d.siteID.isEmpty ? (place.isEmpty ? "" : "name:" + place.lowercased()) : d.siteID
            let newSpecies = d.speciesIDs.filter { !seenSpecies.contains($0) }
            seenSpecies.formUnion(d.speciesIDs)
            let isNewSite = !siteKey.isEmpty && !seenSites.contains(siteKey)
            if !siteKey.isEmpty { seenSites.insert(siteKey) }
            guard y == year else { continue }
            r.dives += 1
            r.minutes += p?.minutes ?? 0
            if (p?.maxDepth ?? 0) > r.deepest { r.deepest = p!.maxDepth; r.deepestDiveID = d.id }
            if (p?.minutes ?? 0) > r.longest { r.longest = p!.minutes; r.longestDiveID = d.id }
            if isNewSite { r.newSites.append(place) }
            if let c = data.site(d.siteID)?.country, !c.isEmpty { countries.insert(c) }
            for b in d.buddyIDs { if let n = data.contact(b)?.name, !n.isEmpty { buddies.insert(n) } }
            for s in newSpecies { if let n = data.speciesItem(s)?.name, !n.isEmpty { r.seaLifeFirsts.append(n) } }
            if r.bestPhotoFileID.isEmpty, stars.contains(d.id), let f = d.photoFileIDs.first, data.file(f) != nil { r.bestPhotoFileID = f; r.bestPhotoDiveID = d.id }
        }
        r.countries = countries.sorted()
        r.buddies = buddies.sorted()
        r.freeSessions = data.liveSessions.filter { $0.diverID == diverID && Int(Day.year($0.day)) == year }.count
        return r
    }

    /// In January the board offers last year's review.
    public static func boardYear(today: String = Day.today) -> Int? {
        guard today.count == 10, today.dropFirst(5).prefix(2) == "01", let y = Int(today.prefix(4)) else { return nil }
        return y - 1
    }
}

// MARK: - 19. World map by decade

public struct WorldSite: Equatable, Identifiable {
    public var id: String
    public var name: String
    public var latitude: Double
    public var longitude: Double
    public var dives: Int
    /// The decade of the first dive there ("1990s"); "" when none of its dives has a year.
    public var decade: String
}

public enum WorldMapRules {
    /// Sites with a position and at least one dive of this diver. Colour = the decade the diver first dived there.
    public static func sites(_ data: AppData, diverID: String) -> [WorldSite] {
        var count: [String: Int] = [:], firstYear: [String: Int] = [:]
        for d in data.dives(of: diverID) where !d.siteID.isEmpty {
            count[d.siteID, default: 0] += 1
            if let y = Int(Day.year(d.day)), y < (firstYear[d.siteID] ?? Int.max) { firstYear[d.siteID] = y }
        }
        return count.compactMap { id, n in
            guard let s = data.site(id), let lat = s.latitude, let lon = s.longitude, abs(lat) <= 90, abs(lon) <= 180 else { return nil }
            return WorldSite(id: id, name: s.name, latitude: lat, longitude: lon, dives: n, decade: firstYear[id].map(HoursRules.decade) ?? "")
        }.sorted { ($0.decade, $0.name) < ($1.decade, $1.name) }
    }

    /// The legend: every decade with its number of sites, oldest first.
    public static func legend(_ sites: [WorldSite]) -> [(decade: String, sites: Int)] {
        Dictionary(grouping: sites, by: \.decade).map { ($0.key, $0.value.count) }.sorted { $0.0 < $1.0 }
    }
}

// MARK: - 20. Months dived at a site

public struct SiteMonth: Equatable, Identifiable {
    public var id: Int { month }
    public var month: Int
    public var dives: Int
    public var coldest: Double?
    public var warmest: Double?
    public var tempText: String {
        guard let c = coldest, let w = warmest else { return "" }
        return c == w ? "\(Num.text(c)) °C" : "\(Num.text(c))–\(Num.text(w)) °C"
    }
}

public enum SiteMonthsRules {
    public static let names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

    /// Twelve months, January to December. Only dives whose day names the month count; a year-only dive is left out.
    public static func months(siteID: String, in data: AppData) -> [SiteMonth] {
        var out = (1...12).map { SiteMonth(month: $0, dives: 0, coldest: nil, warmest: nil) }
        for d in data.live(data.dives) where d.siteID == siteID && d.day.count >= 7 {
            guard let m = Int(d.day.dropFirst(5).prefix(2)), (1...12).contains(m) else { continue }
            out[m - 1].dives += 1
            if let t = d.waterTemp {
                out[m - 1].coldest = min(out[m - 1].coldest ?? t, t)
                out[m - 1].warmest = max(out[m - 1].warmest ?? t, t)
            }
        }
        return out
    }
}

// MARK: - 29. Freediving best over time

public struct BestStep: Equatable, Identifiable {
    public var id: String { sourceID + "|" + day }
    public var day: String
    public var value: Double
    public var sourceID: String
}

public enum BestCurve {
    /// For one discipline: each time a clean training dive beat every earlier one, oldest first. Sessions with only a
    /// year or a month as day cannot be put on a time axis and are left out. Dry training never counts.
    public static func steps(_ data: AppData, diverID: String, discipline: String) -> [BestStep] {
        var rows: [(day: String, value: Double, id: String)] = []
        for s in data.liveSessions where s.diverID == diverID && s.kind != SessionKind.dry.rawValue && Day.isExact(s.day) {
            for f in s.dives where f.discipline == discipline && f.event.isEmpty && !f.unclean {
                let v = PersonalBests.value(f)
                if v > 0 { rows.append((s.day, v, s.id)) }
            }
        }
        rows.sort { ($0.day, $0.id) < ($1.day, $1.id) }
        var best = 0.0
        var out: [BestStep] = []
        for r in rows where r.value > best { best = r.value; out.append(BestStep(day: r.day, value: r.value, sourceID: r.id)) }
        return out
    }

    /// Disciplines that have at least one step, in the usual order.
    public static func disciplines(_ data: AppData, diverID: String) -> [String] {
        Discipline.allCases.map(\.rawValue).filter { !steps(data, diverID: diverID, discipline: $0).isEmpty }
    }

    public static func sentence(_ s: [BestStep], discipline: String) -> String {
        guard let first = s.first, let last = s.last else { return "" }
        let f = { (v: Double) in FreeFormat.value(v, discipline: discipline) }
        if s.count == 1 { return "\(discipline) best \(f(last.value)) on \(Day.shown(last.day))." }
        return "\(discipline) best went from \(f(first.value)) (\(Day.shown(first.day))) to \(f(last.value)) (\(Day.shown(last.day))) in \(s.count) steps."
    }
}

// MARK: - 44. The "to check" walk

public enum CheckWalk {
    /// Dives with a best guess still to check: dives from a scanned book first in book and page order, then the rest oldest first.
    public static func queue(_ data: AppData) -> [String] {
        data.live(data.dives).filter { !$0.meta.toCheck.isEmpty }.sorted { a, b in
            let ka = (a.scan.isSet ? 0 : 1, a.scan.isSet ? a.scan.bookID : "", a.scan.isSet ? a.scan.page : 0, DiveOrder.key(a))
            let kb = (b.scan.isSet ? 0 : 1, b.scan.isSet ? b.scan.bookID : "", b.scan.isSet ? b.scan.page : 0, DiveOrder.key(b))
            return ka < kb
        }.map(\.id)
    }
    /// "12 of 327" — `index` counts from 0.
    public static func counter(index: Int, of total: Int) -> String { "\(Num.grouped(min(index + 1, total))) of \(Num.grouped(total))" }
}

// MARK: - 46. One search box for everything

public enum SearchKind: String, CaseIterable {
    case dive, site, person, life, trip, highlight, certificate, gear
    public var title: String {
        switch self {
        case .dive: "Dives"; case .site: "Dive sites"; case .person: "People"; case .life: "Sea life"
        case .trip: "Trips"; case .highlight: "Highlights"; case .certificate: "Certificates"; case .gear: "Equipment"
        }
    }
}

public struct SearchHit: Equatable, Identifiable {
    public var id: String { kind.rawValue + "|" + recordID }
    public var kind: SearchKind
    public var recordID: String
    public var title: String
    public var subtitle: String
}

public struct SearchGroup: Equatable {
    public var kind: SearchKind
    public var hits: [SearchHit]
    /// How many matched in all (the hits are only the first few).
    public var total: Int
}

/// Lower-case text of every record, made once per change of the data; a search is then one pass over plain strings.
public struct SearchIndex {
    struct Entry { var hit: SearchHit; var text: String }
    var entries: [SearchKind: [Entry]] = [:]

    public init(_ data: AppData) {
        func add(_ kind: SearchKind, _ id: String, _ title: String, _ subtitle: String, _ words: [String]) {
            let text = ([title, subtitle] + words).filter { !$0.isEmpty }.joined(separator: " ").lowercased()
            entries[kind, default: []].append(Entry(hit: SearchHit(kind: kind, recordID: id, title: title, subtitle: subtitle), text: text))
        }
        for d in data.divesNewestFirst {
            let numbers = d.parts.map(\.number).filter { !$0.isEmpty }
            let place = data.placeName(d)
            let who = d.parts.first.map(\.number) ?? ""
            let title = (who.isEmpty ? "Dive" : "Dive \(who)") + (place.isEmpty ? "" : " · " + place)
            let words = [Day.shown(d.day), d.day, data.site(d.siteID)?.country ?? "", d.boat, d.wreckName, d.notes, d.notesPlanned, d.notesPerformed, data.trip(d.tripID)?.name ?? ""]
                + d.buddyIDs.compactMap { data.contact($0)?.name } + [data.contact(d.guideID)?.name ?? "", data.contact(d.centreID)?.name ?? ""]
                + d.parts.flatMap { [$0.notes, $0.suit] } + numbers
            add(.dive, d.id, title, Day.shown(d.day), words)
        }
        for s in data.live(data.sites) { add(.site, s.id, s.name, [s.region, s.country].filter { !$0.isEmpty }.joined(separator: ", "), [s.text, s.kinds.joined(separator: " ")]) }
        for c in data.live(data.contacts) { add(.person, c.id, c.name, c.place, [c.note, c.roles.joined(separator: " ")]) }
        for s in data.live(data.species) { add(.life, s.id, s.name, s.latin, [s.group, s.note]) }
        for t in data.live(data.trips) { add(.trip, t.id, t.name, [t.place, t.country].filter { !$0.isEmpty }.joined(separator: ", "), [t.text, t.boat]) }
        for h in data.live(data.highlights) { add(.highlight, h.id, h.title, h.subtitle, [h.story]) }
        for c in data.live(data.certificates) { add(.certificate, c.id, c.title.isEmpty ? c.agency : c.title, c.agency, [c.number, c.instructor, c.centre, c.place, c.notes]) }
        for g in data.live(data.gear) { add(.gear, g.id, g.name, [g.brand, g.model].filter { !$0.isEmpty }.joined(separator: " "), [g.serial, g.note, g.kind]) }
    }

    /// Every word of the query must be somewhere in the record. Each group shows the first `perGroup` hits and says how many there were.
    public func search(_ query: String, perGroup: Int = 6) -> [SearchGroup] {
        let words = LogbookRules.words(query)
        guard !words.isEmpty else { return [] }
        return SearchKind.allCases.compactMap { kind in
            let hits = (entries[kind] ?? []).filter { e in words.allSatisfy { e.text.contains($0) } }
            return hits.isEmpty ? nil : SearchGroup(kind: kind, hits: hits.prefix(perGroup).map(\.hit), total: hits.count)
        }
    }
}

// MARK: - 48. The classic logbook page for one dive

public struct ClassicLogPage: Equatable {
    public var number: String
    public var date: String
    public var place: String
    public var rows: [PrintRow]
    public var notes: String
    public var buddy: String
    /// The buddy's drawn signature (a file), "" = the box stays empty to sign on paper.
    public var signatureFileID: String
}

public enum ClassicLogRules {
    public static func page(_ data: AppData, diveID: String, diverID: String? = nil) -> ClassicLogPage? {
        guard let d = data.dive(diveID) else { return nil }
        let p = diverID.flatMap { data.part(d, $0) } ?? d.parts.first
        func m(_ v: Double) -> String { v > 0 ? Num.text(v) + " m" : "" }
        var rows: [PrintRow] = []
        func add(_ l: String, _ v: String) { if !v.isEmpty { rows.append(PrintRow(l, v)) } }
        add("Time in", d.timeIn)
        add("Max depth", m(p?.maxDepth ?? 0))
        add("Average depth", m(p?.avgDepth ?? 0))
        add("Dive time", (p?.minutes ?? 0) > 0 ? Num.minutes(p!.minutes) : "")
        for g in p?.gases ?? [] { add(g.role.isEmpty ? "Gas" : g.role.capitalized, PrintPlan.gasText(g)) }
        add("Water", Water.of(d.water)?.title ?? "")
        add("Water temperature", d.waterTemp.map { Num.text($0) + " °C" } ?? "")
        add("Air temperature", d.airTemp.map { Num.text($0) + " °C" } ?? "")
        add("Visibility", d.visibility.map { Num.text($0) + " m" } ?? "")
        add("Current", d.current); add("Weather", d.weather)
        add("Weights", (p?.weightKg ?? 0) > 0 ? Num.text(p!.weightKg) + " kg" : "")
        add("Suit", p?.suit ?? "")
        let buddy = d.buddyIDs.compactMap { data.contact($0)?.name }.joined(separator: ", ")
        // The buddy's signature: the dive's own signature pictures captioned "Buddy signature", else the first drawn one.
        let sigs = d.signatureFileIDs.filter { data.file($0) != nil }
        let sig = sigs.first { data.file($0)?.caption == "Buddy signature" } ?? sigs.first ?? ""
        let note = [d.notes, d.notesPerformed, p?.notes ?? ""].filter { !$0.isEmpty }.joined(separator: "\n")
        return ClassicLogPage(number: p?.number ?? "", date: Day.shown(d.day), place: PrintPlan.place(data, d), rows: rows, notes: note, buddy: buddy, signatureFileID: sig)
    }
}

public extension ClassicLogRules {
    /// The classic page as printable blocks: title (number, date and place), the facts, the notes, and the framed signature box
    /// (it holds the buddy's drawn signature when there is one, else it stays empty to sign on paper).
    static func document(_ data: AppData, diveID: String, diverID: String? = nil) -> PrintDocument {
        guard let c = page(data, diveID: diveID, diverID: diverID) else { return PrintDocument(title: "Dive", pages: []) }
        var blocks = [PrintBlock(.title, heading: c.number.isEmpty ? "Dive" : "Dive No. \(c.number)", text: [c.date, c.place].filter { !$0.isEmpty }.joined(separator: " · "))]
        blocks.append(PrintBlock(.facts, heading: "The dive", rows: c.rows + (c.buddy.isEmpty ? [] : [PrintRow("Buddy", c.buddy)])))
        blocks.append(PrintBlock(.paragraph, heading: "Notes", text: c.notes))
        blocks.append(PrintBlock(.signatures, heading: "Signature", fileIDs: c.signatureFileID.isEmpty ? [] : [c.signatureFileID]))
        return PrintDocument(title: "Logbook page " + (c.date.isEmpty ? "dive" : c.date), pages: [PrintPage(blocks: blocks)])
    }
}
