import Foundation

// Rules of the "papers" part: the certificate ladder, what is valid on a day, and the instructor career totals.
// No SwiftUI here, so the rules can be tested in seconds.

/// The ladders a certificate can stand on. Each is its own path; they run beside each other.
public enum LadderKind: String, CaseIterable, Identifiable {
    case diver, professional, technical, freediving
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .diver: "Diver levels"; case .professional: "Professional levels"; case .technical: "Technical"; case .freediving: "Freediving"
        }
    }
}

public struct LadderStep: Identifiable, Equatable {
    public var id: String { certificateID }
    public var certificateID: String
    public var title: String
    public var agency: String
    /// The year the paper was issued ("" when not known).
    public var year: String
    public var rank: Int
}

public struct Ladder: Identifiable, Equatable {
    public var id: String { kind.rawValue }
    public var kind: LadderKind
    public var steps: [LadderStep]
}

/// Which group of the list a paper belongs to.
public enum PaperGroup: String, CaseIterable, Identifiable {
    case diving, instructor, other
    public var id: String { rawValue }
    public var title: String {
        switch self { case .diving: "Diving certificates"; case .instructor: "Instructor ratings"; case .other: "Other papers" }
    }
}

public enum Validity: Equatable {
    case noExpiry
    case valid(until: String)
    case expired(on: String)
}

public enum Papers {
    // MARK: Ladder

    /// The title of a paper as shown: its own words, else the name of its kind.
    public static func shownTitle(_ c: Certificate) -> String {
        c.title.isEmpty ? (PaperKind(rawValue: c.kind)?.title ?? "Paper") : c.title
    }

    /// Which ladder a paper stands on. Words in the level decide; an instructor rating is always professional.
    public static func ladderKind(of c: Certificate) -> LadderKind {
        let t = c.title.lowercased()
        if c.kind == PaperKind.instructor.rawValue { return .professional }
        if has(t, ["divemaster", "instructor", "course director", "idc staff"]) { return .professional }
        if has(t, ["freediv", "free diver", "apnea", "apnoea", "molchanov", "aida"]) || has(c.agency.lowercased(), ["aida", "molchanov"]) { return .freediving }
        if has(t, ["trimix", "cave", "rebreather", "technical", "tec ", "decompression", "extended range", "sidemount", "advanced nitrox", "normoxic", "hypoxic", "wreck penetration", "ccr"]) { return .technical }
        return .diver
    }

    private static func has(_ text: String, _ words: [String]) -> Bool { words.contains { text.contains($0) } }

    /// A level inside its ladder: lower = earlier on the path. 1000 = the words are not known, so only the day decides.
    public static func rank(of c: Certificate) -> Int {
        let t = c.title.lowercased()
        let table: [(String, Int)]
        switch ladderKind(of: c) {
        case .diver:
            table = [("discover", 0), ("scuba diver", 1), ("junior", 1), ("open water", 2), ("advanced", 3), ("rescue", 4), ("master scuba", 5)]
        case .professional:
            table = [("divemaster", 1), ("assistant instructor", 2), ("open water scuba instructor", 3), ("specialty instructor", 4), ("master instructor", 5), ("idc staff", 6), ("course director", 7), ("instructor", 3)]
        case .technical:
            table = [("nitrox", 1), ("advanced nitrox", 2), ("decompression", 3), ("cave", 4), ("extended range", 4), ("trimix", 5), ("rebreather", 6)]
        case .freediving:
            table = [("basic", 1), ("freediver", 2), ("advanced", 3), ("master", 4), ("instructor", 5)]
        }
        // The longest matching word wins ("advanced nitrox" over "nitrox").
        return table.filter { t.contains($0.0) }.max { $0.0.count < $1.0.count }?.1 ?? 1000
    }

    /// The ladders of one diver: only papers of the kinds that climb (diver certificate, instructor rating),
    /// each ladder in order of level, then of the day, then of the stored step. Empty ladders are left out.
    public static func ladders(_ data: AppData, diverID: String) -> [Ladder] {
        let certs = data.live(data.certificates).filter { $0.diverID == diverID && (PaperKind(rawValue: $0.kind)?.onLadder ?? false) }
        return LadderKind.allCases.compactMap { kind in
            let mine = certs.filter { ladderKind(of: $0) == kind }
                .sorted { (rank(of: $0), pad($0.issueDay), $0.step, $0.id) < (rank(of: $1), pad($1.issueDay), $1.step, $1.id) }
            if mine.isEmpty { return nil }
            return Ladder(kind: kind, steps: mine.map { LadderStep(certificateID: $0.id, title: shownTitle($0), agency: $0.agency, year: Day.year($0.issueDay), rank: rank(of: $0)) })
        }
    }

    // MARK: Groups and validity

    public static func group(of c: Certificate) -> PaperGroup {
        switch PaperKind(rawValue: c.kind) {
        case .diver, .diploma: .diving
        case .instructor: .instructor
        default: .other
        }
    }

    /// Every paper of a diver, grouped; newest first inside a group, papers without a day last.
    public static func grouped(_ data: AppData, diverID: String) -> [(group: PaperGroup, papers: [Certificate])] {
        let mine = data.live(data.certificates).filter { $0.diverID == diverID }
        return PaperGroup.allCases.compactMap { g in
            let list = mine.filter { group(of: $0) == g }.sorted { (pad($1.issueDay), $0.id) < (pad($0.issueDay), $1.id) }
            return list.isEmpty ? nil : (g, list)
        }
    }

    /// The last day a day-text can mean: "2027" → 31 Dec 2027, "2027-02" → 28 Feb 2027.
    public static func lastDay(of text: String) -> String? {
        guard let first = Day.date(text) else { return nil }
        switch text.count {
        case 4: return text + "-12-31"
        case 7: return Day.adding(Day.text(first), months: 1, days: -1)
        default: return text
        }
    }

    /// Valid through the last day of its expiry day (a paper that runs out on 14 Aug is still valid on 14 Aug).
    public static func validity(_ c: Certificate, on day: String = Day.today) -> Validity {
        guard !c.expiryDay.isEmpty, let last = lastDay(of: c.expiryDay) else { return .noExpiry }
        return day <= last ? .valid(until: c.expiryDay) : .expired(on: c.expiryDay)
    }

    /// Text that sorts a possibly partial day; no day sorts first.
    static func pad(_ day: String) -> String {
        switch day.count { case 4: day + "-00-00"; case 7: day + "-00"; case 10: day; default: "0000-00-00" }
    }

    // MARK: Courses taken

    /// Courses of a diver, newest first.
    public static func courses(_ data: AppData, diverID: String) -> [CourseTaken] {
        data.live(data.courses).filter { $0.diverID == diverID }.sorted { (pad($1.startDay), $0.id) < (pad($0.startDay), $1.id) }
    }
    /// The course a certificate came from (either side may hold the link).
    public static func course(of c: Certificate, in data: AppData) -> CourseTaken? {
        data.live(data.courses).first { $0.id == c.courseID && !c.courseID.isEmpty } ?? data.live(data.courses).first { $0.certificateID == c.id }
    }

    // MARK: Career

    /// The kinds of career entry: courses taught with counts, a place or dive centre worked at, a milestone.
    public static let careerKinds: [(value: String, title: String)] = [("numbers", "Courses taught"), ("post", "Worked at"), ("milestone", "Milestone")]
    public static let courseLevels = ["Discover Scuba Diving", "Scuba Diver", "Open Water Diver", "Advanced Open Water Diver", "Rescue Diver", "Emergency First Response",
                                      "Divemaster", "Specialty course", "Refresher", "Instructor Development Course", "Technical course", "Freediver course"]
    public static let agencies = ["PADI", "SSI", "NAUI", "CMAS", "TDI", "IANTD", "GUE", "NSS-CDS", "AIDA", "Molchanovs", "DAN", "EFR"]

    public struct LevelTotal: Equatable { public var level: String; public var students: Int; public var certifications: Int }
    public struct YearTotal: Equatable { public var year: String; public var students: Int; public var certifications: Int; public var courses: Int }

    /// Students and certifications by course level, most students first. A missing level reads "Level not said".
    public static func careerByLevel(_ data: AppData, diverID: String) -> [LevelTotal] {
        var sums: [String: (Int, Int)] = [:]
        for e in data.live(data.career) where e.diverID == diverID && e.kind == "numbers" {
            let key = e.level.isEmpty ? "Level not said" : e.level
            let old = sums[key] ?? (0, 0)
            sums[key] = (old.0 + e.students, old.1 + e.certifications)
        }
        return sums.map { LevelTotal(level: $0.key, students: $0.value.0, certifications: $0.value.1) }
            .sorted { ($1.students, $0.level) < ($0.students, $1.level) }
    }

    /// Students, certifications and number of courses by year, oldest first.
    public static func careerByYear(_ data: AppData, diverID: String) -> [YearTotal] {
        var sums: [String: YearTotal] = [:]
        for e in data.live(data.career) where e.diverID == diverID && e.kind == "numbers" {
            let y = Day.year(e.day)
            if y.isEmpty { continue }
            var t = sums[y] ?? YearTotal(year: y, students: 0, certifications: 0, courses: 0)
            t.students += e.students; t.certifications += e.certifications; t.courses += 1
            sums[y] = t
        }
        return sums.values.sorted { $0.year < $1.year }
    }

    /// The entries of the timeline by year, newest year first; inside a year oldest first. Entries without a year come last.
    public static func timeline(_ data: AppData, diverID: String) -> [(year: String, entries: [CareerEntry])] {
        let mine = data.live(data.career).filter { $0.diverID == diverID }
        let years = Set(mine.map { Day.year($0.day) })
        return years.sorted { ($0.isEmpty ? 1 : 0, $1) < ($1.isEmpty ? 1 : 0, $0) }.map { y in
            (y, mine.filter { Day.year($0.day) == y }.sorted { (pad($0.day), $0.kind, $0.id) < (pad($1.day), $1.kind, $1.id) })
        }
    }

    /// Places and dive centres worked at, in the order they first appear by day, each once.
    public static func placesWorked(_ data: AppData, diverID: String) -> [String] {
        var seen = Set<String>(), out: [String] = []
        for e in data.live(data.career).filter({ $0.diverID == diverID && !$0.place.isEmpty }).sorted(by: { pad($0.day) < pad($1.day) }) where seen.insert(e.place.lowercased()).inserted { out.append(e.place) }
        return out
    }

    /// Dives of this diver ticked "Teaching" or with a teaching course written down.
    public static func teachingDiveCount(_ data: AppData, diverID: String) -> Int {
        data.dives(of: diverID).filter { $0.ticks.contains(DiveTick.teaching.rawValue) || !$0.teachingCourse.isEmpty }.count
    }
}
