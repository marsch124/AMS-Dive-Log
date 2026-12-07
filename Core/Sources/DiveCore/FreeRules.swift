import Foundation

// The rules of the freediving section: no screens here, so they can be tested in seconds.

public enum FreeRules {
    // MARK: Best dive and the row of a session

    /// How a discipline ranks inside ONE session: a depth dive outranks a distance, a distance outranks a hold.
    private static func rank(_ f: FreeDive) -> Int {
        switch Discipline.of(f.discipline)?.measure { case .depth: 3; case .distance: 2; case .seconds: 1; case nil: 0 }
    }

    /// The best dive of a session: the biggest number of the most "vertical" measure. A blackout or shaky
    /// surfacing is never the best (the same rule as the personal-best lists). Nil when nothing counts.
    public static func bestDive(of s: FreeSession) -> FreeDive? {
        s.dives.filter { $0.event.isEmpty && rank($0) > 0 && PersonalBests.value($0) > 0 }
            .max { (rank($0), PersonalBests.value($0)) < (rank($1), PersonalBests.value($1)) }
    }

    /// "CWT 42 m", "STA 5:12"; "" when there is none.
    public static func bestText(of s: FreeSession) -> String {
        guard let f = bestDive(of: s) else { return "" }
        return f.discipline + " " + FreeFormat.value(PersonalBests.value(f), discipline: f.discipline)
    }

    /// "7 dives", "1 dive", "No dives yet".
    public static func countText(_ s: FreeSession) -> String {
        s.dives.isEmpty ? "No dives yet" : Num.count(s.dives.count, "dive", "dives")
    }

    /// Dry training has no discipline: its figure is the time it took ("45 min").
    public static func dryMinutesText(_ s: FreeSession) -> String {
        let total = s.dives.reduce(0) { $0 + $1.seconds }
        return total > 0 ? Num.minutes(total / 60) : ""
    }

    /// The part of a session row that follows the kind: best dive (or the time of dry training), then the count.
    public static func rowLine(_ s: FreeSession) -> String {
        var parts: [String] = []
        let best = bestText(of: s)
        if !best.isEmpty { parts.append("Best " + best) } else if s.kind == SessionKind.dry.rawValue, !dryMinutesText(s).isEmpty { parts.append(dryMinutesText(s)) }
        parts.append(countText(s))
        return parts.joined(separator: " · ")
    }

    // MARK: The list of sessions

    public enum Who: String, CaseIterable { case me, partner, both }

    /// Live sessions, newest first, filtered by kind ("" = every kind) and diver.
    public static func sessions(_ data: AppData, kind: String = "", who: Who = .both, meID: String, partnerID: String) -> [FreeSession] {
        // "plan-draft": made from a plan, its editor is still open — not a session yet.
        data.liveSessions.filter { $0.meta.origin != "plan-draft" }
            .filter { kind.isEmpty || $0.kind == kind }
            .filter { who == .both || (who == .me ? $0.diverID == meID : $0.diverID == partnerID) }
            .sorted { ($0.day, $0.timeStart, $0.meta.createdAt) > ($1.day, $1.timeStart, $1.meta.createdAt) }
    }

    public struct YearGroup: Equatable { public var year: String; public var sessions: [FreeSession] }
    /// Newest first (the input order is kept inside a year). A session with no readable day goes last under "No year".
    public static func byYear(_ list: [FreeSession]) -> [YearGroup] {
        var groups: [YearGroup] = []
        for s in list {
            let y = Day.year(s.day).isEmpty ? "No year" : Day.year(s.day)
            if let i = groups.firstIndex(where: { $0.year == y }) { groups[i].sessions.append(s) } else { groups.append(YearGroup(year: y, sessions: [s])) }
        }
        return groups.sorted { $0.year == "No year" ? false : ($1.year == "No year" ? true : $0.year > $1.year) }
    }
    public static func yearHeading(_ g: YearGroup) -> String { "\(g.year) · " + Num.count(g.sessions.count, "session", "sessions") }

    // MARK: The next dive starts from the last

    /// A new dive row: the same discipline and the same target (depth or distance); marks, contractions,
    /// time and anything that happened start empty — those are never copied.
    public static func nextDive(after last: FreeDive?, kind: SessionKind) -> FreeDive {
        var f = FreeDive()
        if let last, !last.discipline.isEmpty || kind == .dry {
            f.discipline = last.discipline; f.depth = last.depth; f.distance = last.distance
        } else {
            f.discipline = kind == .dry ? "" : (kind.disciplines.first?.rawValue ?? "")
        }
        return f
    }

    /// A new session starts from the last one of the same diver: place, water, kind, buddies, suit, weight.
    public static func newSession(after last: FreeSession?, diverID: String, today: String) -> FreeSession {
        var s = FreeSession()
        s.diverID = diverID; s.day = today
        if let last {
            s.kind = last.kind; s.water = last.water; s.siteID = last.siteID; s.siteName = last.siteName
            s.buddyIDs = last.buddyIDs; s.suit = last.suit; s.weightKg = last.weightKg
        } else { s.kind = SessionKind.depth.rawValue }
        return s
    }

    /// The last live session of a diver (by day), the one a new session starts from.
    public static func lastSession(_ data: AppData, diverID: String) -> FreeSession? {
        data.liveSessions.filter { $0.diverID == diverID }.max { ($0.day, $0.meta.createdAt) < ($1.day, $1.meta.createdAt) }
    }

    /// Dives that are a hold (seconds) take the time typed as minutes and seconds.
    public static func split(seconds: Double) -> (minutes: Int, seconds: Int) {
        guard seconds.isFinite, abs(seconds) < 1e9 else { return (0, 0) }
        let t = Int(seconds.rounded()); return (t / 60, t % 60)
    }
    public static func join(minutes: Int, seconds: Int) -> Double { Double(max(0, minutes) * 60 + max(0, seconds)) }

    /// A dive row nobody filled in (the row a new session starts with) is not saved.
    public static func isBlank(_ f: FreeDive) -> Bool {
        PersonalBests.value(f) == 0 && f.seconds == 0 && f.note.isEmpty && f.event.isEmpty && f.equalising + f.mind + f.body == 0 && f.contractionsAt == 0 && !f.unclean
    }

    // MARK: Follow-up of an event

    /// ONE reminder per session, with a fixed id, so saving again changes it instead of making another.
    public static func reminderID(for sessionID: String) -> String { "rem_" + sessionID }
    /// Nothing medical on a lock screen: the title is neutral.
    public static func followUpReminder(for s: FreeSession, existing: Reminder?) -> Reminder {
        var r = existing ?? Reminder()
        r.meta.deletedAt = nil
        r.id = reminderID(for: s.id); r.diverID = s.diverID; r.title = "Look back at a freediving session"
        r.kind = "other"; r.dueDay = s.followUpDay
        r.note = "Session of " + Day.shown(s.day)
        if existing == nil || s.followUpDone == false { r.doneDay = "" }
        if s.followUpDone, r.doneDay.isEmpty { r.doneDay = Day.today }
        return r
    }
    /// The day after, when a session holds an event and no day was chosen.
    public static func defaultFollowUp(day: String) -> String { Day.adding(day, days: 1) ?? day }
    public static func hasEvent(_ s: FreeSession) -> Bool { s.dives.contains { !$0.event.isEmpty } }
    public static func eventTitle(_ raw: String) -> String {
        switch raw { case "lmc": "Loss of motor control"; case "blackout": "Blackout"; case "": ""; default: raw }
    }

    // MARK: Competitions

    /// Calculated points differ from the stored ones when somebody changed them by hand.
    public static func pointsAreCalculated(_ s: CompStart) -> Bool {
        s.points == 0 || abs(s.points - AidaPoints.final(s)) < 0.05
    }
    public static func penaltyText(_ s: CompStart) -> String {
        s.penalties.sorted { $0.key < $1.key }.map { "\($0.key) −\(Num.text($0.value))" }.joined(separator: ", ")
    }
    public static let roleWords: [(value: String, title: String)] = [("athlete", "Athlete"), ("organiser", "Organiser"), ("judge", "Judge"), ("safety", "Safety diver")]
    public static func rolesText(_ c: Competition) -> String {
        c.roles.map { r in roleWords.first { $0.value == r }?.title ?? r }.joined(separator: ", ")
    }
    public static func competitions(_ data: AppData) -> [Competition] {
        data.live(data.competitions).sorted { ($0.startDay, $0.meta.createdAt) > ($1.startDay, $1.meta.createdAt) }
    }
    /// "8–9 Nov 2025" style is avoided: two plain days are clearer and never wrong across a month.
    public static func daysText(_ c: Competition) -> String {
        if c.endDay.isEmpty || c.endDay == c.startDay { return Day.shown(c.startDay) }
        return Day.shown(c.startDay) + " to " + Day.shown(c.endDay)
    }

    // MARK: Training plans

    public struct Progress: Equatable {
        public var done: Int; public var total: Int
        public var fraction: Double { total == 0 ? 0 : Double(done) / Double(total) }
        public var text: String { total == 0 ? "Nothing planned yet" : "\(done) of \(total) done" }
    }
    public static func progress(_ plan: TrainingPlan) -> Progress {
        let all = plan.weeks.flatMap(\.sessions)
        return Progress(done: all.filter(\.done).count, total: all.count)
    }
    public static func progress(_ week: PlanWeek) -> Progress { Progress(done: week.sessions.filter(\.done).count, total: week.sessions.count) }

    /// The day a planned session falls on: week 1 starts on the plan's first day, weekday 1 = Monday.
    public static func day(of planned: PlannedSession, weekIndex: Int, plan: TrainingPlan) -> String {
        Day.adding(plan.startDay, days: weekIndex * 7 + max(1, min(7, planned.weekday)) - 1) ?? ""
    }
    public static let weekdays = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
    public static func weekdayName(_ n: Int) -> String { weekdays[max(1, min(7, n)) - 1] }

    /// A guess of the kind of session from what the plan says ("CO2 table, dry", "Pool: 3 × static"); the person can change it.
    public static func kind(of planned: String) -> SessionKind {
        let t = planned.lowercased()
        if t.contains("dry") || t.contains("table") || t.contains("stretch") || t.contains("yoga") || t.contains("walk") { return .dry }
        if t.contains("pool") || t.contains("dynamic") || t.contains("dyn") { return .pool }
        if t.contains("static") || t.contains("sta ") { return .staticHold }
        return .depth
    }

    /// A session made from a planned one: its day, its kind, its words in the notes, linked by the planned session's id.
    /// `origin` "plan-draft" marks it as not saved by the person yet (the editor removes it again on Cancel).
    public static func session(from planned: PlannedSession, weekIndex: Int, plan: TrainingPlan, diverID: String, last: FreeSession?) -> FreeSession {
        var s = newSession(after: last, diverID: diverID, today: Day.today)
        let planned_day = day(of: planned, weekIndex: weekIndex, plan: plan)
        if !planned_day.isEmpty { s.day = planned_day }
        s.kind = kind(of: planned.what).rawValue
        if s.kind == SessionKind.dry.rawValue { s.siteID = ""; s.siteName = ""; s.water = "" }
        if s.kind == SessionKind.pool.rawValue || s.kind == SessionKind.staticHold.rawValue { s.water = Water.pool.rawValue }
        s.notes = "Plan: " + planned.what
        s.planID = planned.id
        s.meta.origin = "plan-draft"
        return s
    }
    /// Drafts left behind by "Log this session" (never saved by the person): older than a day and with no dives inside.
    /// They are removed quietly when the freediving list appears.
    public static func staleDrafts(_ data: AppData, now: Date = Date()) -> [String] {
        data.live(data.sessions)
            .filter { $0.meta.origin == "plan-draft" && $0.dives.isEmpty && now.timeIntervalSince($0.meta.createdAt) > 24 * 3600 }
            .map(\.id)
    }
    public static func linkedSessions(_ data: AppData, plannedID: String) -> [FreeSession] {
        data.liveSessions.filter { $0.planID == plannedID && $0.meta.origin != "plan-draft" }.sorted { $0.day < $1.day }
    }
    /// Marks the planned session with this id done, in the plan that holds it. Nil when no plan holds it.
    public static func markDone(plannedID: String, in plans: [TrainingPlan]) -> TrainingPlan? {
        for var p in plans {
            for w in p.weeks.indices { if let i = p.weeks[w].sessions.firstIndex(where: { $0.id == plannedID }) {
                if p.weeks[w].sessions[i].done { return nil }
                p.weeks[w].sessions[i].done = true; return p
            } }
        }
        return nil
    }
}
