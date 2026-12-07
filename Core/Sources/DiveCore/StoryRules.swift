import Foundation

// The rules of the "story" part: highlights, dive sites, people, trips, sea life. Worked out from the records,
// never stored. No screens here, so they are tested in seconds.

public enum StoryRules {
    /// A text that sorts days (also partial ones: "2019", "2019-06") the way the logbook does.
    public static func dayKey(_ day: String) -> String { DiveOrder.pad(day) }

    // MARK: Highlights

    /// One line of the Highlights list: a story page, or a dive that carries a star.
    public enum Entry: Equatable, Identifiable {
        case story(Highlight)
        case star(StarReason, Dive)
        public var id: String {
            switch self { case .story(let h): h.id; case .star(let r, _): "star|" + r.id }
        }
    }

    /// The Highlights list: the story pages first, in the owner's own order (then newest first), and after them
    /// every dive with a star by itself — newest first. A dive whose star the owner already turned into a story
    /// page of its own ("automatic") is not listed twice.
    public static func highlightList(_ data: AppData) -> [Entry] {
        let stories = data.live(data.highlights).sorted {
            if $0.order != $1.order { return $0.order < $1.order }
            return DiveOrder.pad($0.day) > DiveOrder.pad($1.day)
        }
        let covered = Set(stories.filter(\.automatic).flatMap(\.diveIDs))
        var seen = Set<String>()
        var stars: [(String, Entry)] = []
        for r in Milestones.allStars(in: data) where !covered.contains(r.diveID) {
            guard let d = data.dive(r.diveID), seen.insert(r.id).inserted else { continue }
            stars.append((DiveOrder.key(d), .star(r, d)))
        }
        // A star set by hand has no rule behind it: the reason says so.
        let ruled = Set(stars.compactMap { e -> String? in if case .star(let r, _) = e.1 { r.diveID } else { nil } })
        for d in data.live(data.dives) where d.starred && !ruled.contains(d.id) && !covered.contains(d.id) {
            stars.append((DiveOrder.key(d), .star(StarReason(diveID: d.id, diverID: "", text: "Starred by hand"), d)))
        }
        return stories.map { .story($0) } + stars.sorted { $0.0 > $1.0 }.map(\.1)
    }

    /// The dives, files and people of a project, and what it holds — only what it holds is shown.
    public static func fileKind(_ f: FileRef) -> String {
        if f.kind == "map" || f.kind == "book" { return f.kind }
        if f.kind == "video" || ["mov", "mp4", "m4v"].contains(f.ext.lowercased()) { return "video" }
        return "media"
    }

    // MARK: Sites

    /// How many live dives are at each site.
    public static func diveCounts(bySite data: AppData) -> [String: Int] {
        var out: [String: Int] = [:]
        for d in data.live(data.dives) where !d.siteID.isEmpty { out[d.siteID, default: 0] += 1 }
        return out
    }
    /// The dives at one site, newest first.
    public static func dives(atSite siteID: String, in data: AppData) -> [Dive] {
        data.live(data.dives).filter { $0.siteID == siteID }.sorted { DiveOrder.key($0) > DiveOrder.key($1) }
    }
    /// Dives, first and last day, deepest point at a site.
    public static func siteFacts(_ siteID: String, in data: AppData) -> (count: Int, first: String, last: String, deepest: Double) {
        let list = dives(atSite: siteID, in: data)
        let deepest = list.flatMap(\.parts).map(\.maxDepth).max() ?? 0
        return (list.count, list.last?.day ?? "", list.first?.day ?? "", deepest)
    }
    /// Sites grouped by country (A to Z); a site without a country goes last; sites A to Z inside a group.
    public static func sitesByCountry(_ sites: [Site], search: String = "") -> [(country: String, sites: [Site])] {
        let q = search.trimmingCharacters(in: .whitespaces).lowercased()
        let kept = sites.filter { q.isEmpty || [$0.name, $0.country, $0.region].contains { $0.lowercased().contains(q) } }
        let groups = Dictionary(grouping: kept) { $0.country.trimmingCharacters(in: .whitespaces) }
        let names = groups.keys.sorted {
            if $0.isEmpty != $1.isEmpty { return !$0.isEmpty }
            return $0.localizedCaseInsensitiveCompare($1) == .orderedAscending
        }
        return names.map { n in (n, groups[n]!.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }) }
    }

    // MARK: People

    /// The dives a person was on with the diver: as a buddy, as the guide or as the dive centre. Newest first.
    public static func divesTogether(contactID: String, in data: AppData) -> [Dive] {
        guard !contactID.isEmpty else { return [] }
        return data.live(data.dives).filter { $0.buddyIDs.contains(contactID) || $0.guideID == contactID || $0.centreID == contactID }
            .sorted { DiveOrder.key($0) > DiveOrder.key($1) }
    }
    /// For every person: on how many live dives they were (buddy, guide or dive centre). One pass over the dives.
    public static func togetherCounts(_ data: AppData) -> [String: Int] {
        var out: [String: Int] = [:]
        for d in data.live(data.dives) {
            for id in Set(d.buddyIDs + [d.guideID, d.centreID]) where !id.isEmpty { out[id, default: 0] += 1 }
        }
        return out
    }
    /// "1 dive", "37 dives", "1 021 dives" — the figure stands beside the name.
    public static func diveWord(_ n: Int) -> String { n == 1 ? "1 dive" : "\(Num.grouped(n)) dives" }
    /// Dives together, first and last day.
    public static func togetherFacts(contactID: String, in data: AppData) -> (count: Int, first: String, last: String) {
        let list = divesTogether(contactID: contactID, in: data)
        return (list.count, list.last?.day ?? "", list.first?.day ?? "")
    }
    /// People by role, in the order of `ContactRole`; a person with several roles stands under each; people with
    /// no role stand last under "Others". Names A to Z. `search` looks in name, place and note.
    public static func peopleByRole(_ contacts: [Contact], search: String = "") -> [(title: String, people: [Contact])] {
        let q = search.trimmingCharacters(in: .whitespaces).lowercased()
        let kept = contacts.filter { q.isEmpty || [$0.name, $0.place, $0.note].contains { $0.lowercased().contains(q) } }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        var out: [(String, [Contact])] = []
        for r in ContactRole.allCases {
            let hit = kept.filter { $0.roles.contains(r.rawValue) }
            if !hit.isEmpty { out.append((r.plural, hit)) }
        }
        let known = Set(ContactRole.allCases.map(\.rawValue))
        let rest = kept.filter { !$0.roles.contains { known.contains($0) } }
        if !rest.isEmpty { out.append(("Others", rest)) }
        return out
    }
    /// Certificates a person signed (as the instructor).
    public static func certificates(signedBy contactID: String, in data: AppData) -> [Certificate] {
        guard !contactID.isEmpty else { return [] }
        return data.live(data.certificates).filter { $0.instructorID == contactID }.sorted { DiveOrder.pad($0.issueDay) > DiveOrder.pad($1.issueDay) }
    }
    /// Trips a person was on: the dive centre of the trip, or on a dive of the trip.
    public static func trips(with contactID: String, in data: AppData) -> [Trip] {
        guard !contactID.isEmpty else { return [] }
        let viaDives = Set(divesTogether(contactID: contactID, in: data).map(\.tripID).filter { !$0.isEmpty })
        return data.live(data.trips).filter { $0.centreID == contactID || $0.withIDs.contains(contactID) || viaDives.contains($0.id) }
            .sorted { DiveOrder.pad($0.startDay) > DiveOrder.pad($1.startDay) }
    }

    // MARK: Trips

    /// The dives of a trip, newest first.
    public static func dives(ofTrip tripID: String, in data: AppData) -> [Dive] {
        guard !tripID.isEmpty else { return [] }
        return data.live(data.dives).filter { $0.tripID == tripID }.sorted { DiveOrder.key($0) > DiveOrder.key($1) }
    }
    /// What a trip holds for one diver: dives, the deepest point, the time in the water.
    public static func tripTotals(_ tripID: String, diverID: String, in data: AppData) -> (dives: Int, deepest: Double, minutes: Double) {
        let list = dives(ofTrip: tripID, in: data)
        var deepest = 0.0, minutes = 0.0
        for d in list {
            guard let p = data.part(d, diverID) ?? d.parts.first else { continue }
            deepest = max(deepest, p.maxDepth)
            minutes += p.minutes
        }
        return (list.count, deepest, minutes)
    }
    /// The dives between two days (both included) that are not on this trip yet — "Add the 14 dives between these days".
    public static func divesBetween(_ start: String, _ end: String, notOn tripID: String, in data: AppData) -> [Dive] {
        guard Day.isValid(start), Day.isValid(end) else { return [] }
        let lo = DiveOrder.pad(start), hi = DiveOrder.pad(end)
        return data.live(data.dives).filter { d in
            guard d.tripID != tripID, Day.isExact(d.day) else { return false }
            return d.day >= lo && d.day <= hi
        }.sorted { DiveOrder.key($0) < DiveOrder.key($1) }
    }

    // MARK: Sea life

    public enum SpeciesSort: String, CaseIterable, Identifiable {
        case firstSeen, name, mostSeen
        public var id: String { rawValue }
        public var title: String { switch self { case .firstSeen: "First seen"; case .name: "Name"; case .mostSeen: "Most seen" } }
    }
    public struct SpeciesRow: Equatable, Identifiable {
        public var species: Species
        public var seenOn: Int
        public var first: Dive?
        public var id: String { species.id }
    }
    /// Every kind of sea life with its first sighting and on how many dives it was seen.
    public static func lifeList(_ data: AppData, search: String = "", sort: SpeciesSort = .firstSeen) -> [SpeciesRow] {
        var counts: [String: Int] = [:]
        for d in data.live(data.dives) { for s in Set(d.speciesIDs) { counts[s, default: 0] += 1 } }
        let firsts = Numbers.firstSightings(data)
        let q = search.trimmingCharacters(in: .whitespaces).lowercased()
        let rows = data.live(data.species)
            .filter { q.isEmpty || [$0.name, $0.latin, $0.group].contains { $0.lowercased().contains(q) } }
            .map { SpeciesRow(species: $0, seenOn: counts[$0.id] ?? 0, first: firsts[$0.id]) }
        func byName(_ a: SpeciesRow, _ b: SpeciesRow) -> Bool { a.species.name.localizedCaseInsensitiveCompare(b.species.name) == .orderedAscending }
        switch sort {
        case .name: return rows.sorted(by: byName)
        case .mostSeen: return rows.sorted { $0.seenOn != $1.seenOn ? $0.seenOn > $1.seenOn : byName($0, $1) }
        case .firstSeen:
            // Oldest first sighting first; kinds never seen come last.
            return rows.sorted {
                switch ($0.first, $1.first) {
                case (let a?, let b?): return DiveOrder.key(a) != DiveOrder.key(b) ? DiveOrder.key(a) < DiveOrder.key(b) : byName($0, $1)
                case (nil, nil): return byName($0, $1)
                case (nil, _): return false
                default: return true
                }
            }
        }
    }
}
