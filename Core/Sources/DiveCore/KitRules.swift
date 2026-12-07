import Foundation

// Rules of the "kit" part: equipment, planning and checklists, what is due, medical and emergency.
// The app records and calculates; it never calls a plan safe and never judges anything medical.

// MARK: - Gas needed for a plan (calculated, always changeable)

public struct GasNeed: Equatable {
    /// Litres of gas at surface pressure, for the time at depth, the way up and the stops.
    public var bottom: Double
    public var ascent: Double
    public var stops: Double
    public var total: Double { bottom + ascent + stops }
    /// Minutes of the way up from the deepest point (to the surface, or to the first stop and then the stops).
    public var ascentMinutes: Double
    /// Bar the total takes out of a cylinder of this many litres of water volume; nil when no size is given.
    public func bar(cylinderLitres: Double) -> Double? { cylinderLitres > 0 ? total / cylinderLitres : nil }
}

public enum KitRules {
    /// The air use to calculate with: what the plan says, else the diver's own from the dives (average of the
    /// shown figures), else nil. Never a made-up figure.
    public static func airUse(plan: PlanEvent, data: AppData, diverID: String) -> (value: Double, fromDives: Bool)? {
        if plan.airUse > 0 { return (plan.airUse, false) }
        let sacs = data.live(data.dives).compactMap { d in d.parts.first { $0.diverID == diverID }.flatMap(Calc.sac) }
        guard !sacs.isEmpty else { return nil }
        return (sacs.reduce(0, +) / Double(sacs.count), true)
    }

    /// The gas a plan takes, breathed at `air` litres per minute at the surface. Plain arithmetic:
    /// air × pressure × minutes. The way up is worked from the deepest point at `ascentRate` metres per minute
    /// at the average pressure; each stop at its own pressure. No reserve is added: that is the diver's choice.
    public static func gasNeed(maxDepth: Double, bottomMinutes: Double, stops: [Stop], air: Double, ascentRate: Double = 9) -> GasNeed {
        guard air > 0, maxDepth > 0 else { return GasNeed(bottom: 0, ascent: 0, stops: 0, ascentMinutes: 0) }
        let bottom = air * Calc.bar(atDepth: maxDepth) * max(0, bottomMinutes)
        let deepestStop = stops.map(\.depth).max() ?? 0
        let upTo = min(maxDepth, max(0, deepestStop))      // the free ascent ends at the first stop (or the surface)
        let upMinutes = (maxDepth - upTo) / ascentRate
        let up = air * Calc.bar(atDepth: (maxDepth + upTo) / 2) * upMinutes
        let atStops = stops.reduce(0.0) { $0 + air * Calc.bar(atDepth: $1.depth) * max(0, $1.minutes) }
        // From the last stop to the surface, if there are stops.
        let lastStop = stops.map(\.depth).min() ?? 0
        let finalMinutes = stops.isEmpty ? 0 : lastStop / ascentRate
        let final = stops.isEmpty ? 0 : air * Calc.bar(atDepth: lastStop / 2) * finalMinutes
        return GasNeed(bottom: bottom, ascent: up + final, stops: atStops, ascentMinutes: upMinutes + finalMinutes)
    }

    // MARK: Checklists

    /// What a checklist is for. "Charging" and "After the dive" are told by their title.
    public enum Role: String { case before, charging, after }
    public static func role(of c: Checklist) -> Role {
        let t = c.title.lowercased()
        if t.contains("charging") { return .charging }
        if t.hasPrefix("after") { return .after }
        return .before
    }
    /// Days before the dive day: what is stored, else read from the words of an older title ("One week before").
    public static func daysBefore(of c: Checklist) -> Int {
        if c.daysBefore > 0 { return c.daysBefore }
        let t = c.title.lowercased()
        if t.contains("week") { return 7 }
        if t.contains("two days") { return 2 }
        if t.contains("one day") || t.contains("evening") || t.contains("day before") { return 1 }
        return 0
    }
    /// "7 days before", "The evening before", "At the site".
    public static func daysWords(_ n: Int) -> String {
        switch n { case ..<1: "At the site"; case 1: "The evening before"; default: "\(n) days before" }
    }
    /// The lists of a template as a plan's own: new ids, nothing ticked (a plan changes its copy, never the template).
    public static func checklists(from t: ChecklistTemplate) -> [Checklist] {
        t.checklists.map { c in
            var n = Checklist(); n.title = c.title; n.daysBefore = c.daysBefore
            n.items = c.items.map { var i = ChecklistItem($0.text); i.done = false; return i }
            return n
        }
    }
    public static func schedule(from t: ChecklistTemplate) -> [ScheduleRow] {
        t.schedule.map { var r = ScheduleRow(); r.time = $0.time; r.what = $0.what; return r }
    }
    /// Checklists in the order a diver meets them: furthest ahead first, then at the site, charging and after-dive last.
    public static func ordered(_ lists: [Checklist]) -> [Checklist] {
        func rank(_ c: Checklist) -> Int {
            switch role(of: c) { case .before: 1000 - daysBefore(of: c); case .charging: 2000; case .after: 3000 }
        }
        return lists.enumerated().sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }.map(\.element)
    }
    /// "3 of 7 done".
    public static func progress(_ c: Checklist) -> String { "\(c.items.filter(\.done).count) of \(c.items.count) done" }

    // MARK: Plans in order

    /// Coming plans (soonest first) before past ones (latest first); a plan with no day goes last of the coming.
    public static func splitPlans(_ events: [PlanEvent], today: String = Day.today) -> (coming: [PlanEvent], past: [PlanEvent]) {
        let withDay = events.filter { Day.isValid($0.day) }
        let coming = withDay.filter { $0.day >= today }.sorted { ($0.day, $0.title) < ($1.day, $1.title) } + events.filter { !Day.isValid($0.day) }
        let past = withDay.filter { $0.day < today }.sorted { ($0.day, $0.title) > ($1.day, $1.title) }
        return (coming, past)
    }
    public static func kindWord(_ raw: String) -> String {
        switch raw { case "day": "Dive day"; case "trip": "Trip"; default: "Planned dive" }
    }

    // MARK: Equipment

    /// Equipment grouped by kind (in the order of `GearKind`), in use first; the retired in a group of their own at the end.
    public static func gearGroups(_ gear: [Gear]) -> [(title: String, symbol: String, items: [Gear], retired: Bool)] {
        func name(_ a: Gear, _ b: Gear) -> Bool { a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending }
        var out: [(String, String, [Gear], Bool)] = []
        for k in GearKind.allCases {
            let items = gear.filter { !$0.retired && (GearKind(rawValue: $0.kind) ?? .other) == k }.sorted(by: name)
            if !items.isEmpty { out.append((k.title, k.symbol, items, false)) }
        }
        let retired = gear.filter(\.retired).sorted(by: name)
        if !retired.isEmpty { out.append(("Retired", "archivebox", retired, true)) }
        return out
    }
    /// The next service or test of a piece of equipment: the earliest day and its word. Nil without any plan.
    public static func nextGearDay(_ g: Gear) -> (day: String, what: String)? {
        let all = [("service", "Service", g.serviceEveryMonths), ("visual test", "Visual test", g.visualEveryMonths), ("hydro test", "Pressure test", g.hydroEveryMonths)]
            .compactMap { w, word, m -> (String, String)? in let d = DueRules.nextDay(g, what: w, everyMonths: m); return d.isEmpty ? nil : (d, word) }
        return all.min { $0.0 < $1.0 }.map { ($0.0, $0.1) }
    }
    /// "214 dives · 186 h" (hours in the water, one decimal under 100).
    public static func useWords(dives: Int, minutes: Double) -> String {
        let h = minutes / 60
        return "\(Num.grouped(dives)) \(dives == 1 ? "dive" : "dives") · \(h < 100 ? Num.text(h) : Num.grouped(Int(h.rounded()))) h"
    }

    // MARK: Due soon

    public struct DueGroups: Equatable {
        public var overdue: [Due], soon: [Due], later: [Due]
        public var isEmpty: Bool { overdue.isEmpty && soon.isEmpty && later.isEmpty }
    }
    /// Overdue (before today) · the next 60 days (today included) · later. Each group soonest first.
    public static func groupDue(_ all: [Due], today: String = Day.today, days: Int = 60) -> DueGroups {
        let limit = Day.adding(today, days: days) ?? today
        let sorted = all.sorted { ($0.day, $0.title) < ($1.day, $1.title) }
        return DueGroups(overdue: sorted.filter { $0.day < today }, soon: sorted.filter { $0.day >= today && $0.day <= limit }, later: sorted.filter { $0.day > limit })
    }
    /// "in 12 days", "tomorrow", "today", "yesterday", "5 days ago"; far off in months ("in 14 months").
    public static func inWords(_ day: String, today: String = Day.today) -> String {
        guard let n = Day.days(from: today, to: day) else { return "" }
        switch n {
        case 0: return "today"
        case 1: return "tomorrow"
        case -1: return "yesterday"
        case 2...120: return "in \(n) days"
        case ..<(-1): return "\(-n) days ago"
        default: let m = Int((Double(n) / 30.4).rounded()); return "in \(m) months"
        }
    }

    // MARK: Reminders

    /// The day a repeating reminder moves to when it is done: its day plus the repeat, as often as it takes to lie after today.
    /// Nil when it does not repeat.
    public static func nextDay(of r: Reminder, today: String = Day.today) -> String? {
        guard r.repeatMonths > 0, Day.isValid(r.dueDay) else { return nil }
        var day = r.dueDay
        for _ in 0..<600 {
            guard let n = Day.adding(day, months: r.repeatMonths) else { return nil }
            day = n
            if day > today { return day }
        }
        return day
    }
    /// A reminder after "Done": a repeating one moves on, any other is marked done today.
    public static func finished(_ r: Reminder, today: String = Day.today) -> Reminder {
        var n = r
        if let next = nextDay(of: r, today: today) { n.dueDay = next; n.doneDay = "" } else { n.doneDay = today }
        return n
    }
    /// The day the notification is due: the reminder's day minus the days asked for. Empty when "Remind me" is off.
    public static func notifyDay(_ r: Reminder) -> String {
        guard r.remind, Day.isValid(r.dueDay), r.doneDay.isEmpty else { return "" }
        return Day.adding(r.dueDay, days: -max(0, r.remindDays)) ?? ""
    }
    /// Medical and private things are never named on a lock screen.
    public static func isPrivateKind(_ kind: String) -> Bool { kind == "medical" || kind == "insurance" }
    public static func notificationText(_ r: Reminder) -> String { isPrivateKind(r.kind) ? "A reminder from Dive Log" : r.title }

    // MARK: Medical

    /// Notes of one diver: the dive medicals first (newest first), then the rest by day, newest first.
    public static func medicalOrder(_ notes: [MedicalNote]) -> [MedicalNote] {
        notes.sorted { a, b in
            let ea = a.kind == "exam", eb = b.kind == "exam"
            if ea != eb { return ea }
            return (a.day, a.id) > (b.day, b.id)
        }
    }
    public static func medicalKindWord(_ raw: String) -> String {
        switch raw { case "exam": "Dive medical"; case "condition": "Condition"; case "medicine": "Medicine"; case "injury": "Injury"; case "incident": "Incident"; default: "Note" }
    }

    /// The starting lists: made once, so a new plan has something to start from. Plain words, no advice.
    public static func startingTemplates(now: Date = .stamp) -> [ChecklistTemplate] {
        func list(_ title: String, _ days: Int, _ items: [String]) -> Checklist {
            var c = Checklist(); c.title = title; c.daysBefore = days; c.items = items.map { ChecklistItem($0) }; return c
        }
        func row(_ t: String, _ w: String) -> ScheduleRow { var r = ScheduleRow(); r.time = t; r.what = w; return r }
        var scuba = ChecklistTemplate(); scuba.meta = Meta(now: now); scuba.name = "Dive day"; scuba.section = "scuba"; scuba.order = 0
        scuba.checklists = [
            list("7 days before", 7, ["Book gas fills", "Check the weather outlook", "Check service dates"]),
            list("The evening before", 1, ["Pack the bags", "Charge lights and computers", "Agree the plan with the buddy"]),
            list("At the site", 0, ["Check cylinders and gas", "Bubble check", "Buddy check"]),
            list("Charging", 0, ["Lights", "Dive computer", "Camera"]),
            list("After the dive", 0, ["Rinse equipment", "Log the dive", "Note what to service"]),
        ]
        scuba.schedule = [row("08:00", "Leave"), row("09:30", "Set up"), row("11:00", "In the water")]
        var free = ChecklistTemplate(); free.meta = Meta(now: now); free.name = "Freediving day"; free.section = "freediving"; free.order = 1
        free.checklists = [
            list("The evening before", 1, ["Pack the bag", "Charge the watch and the lights"]),
            list("At the site", 0, ["Safety buddy agreed", "Lanyard and weights checked"]),
            list("After the dive", 0, ["Rinse the suit", "Write the session down"]),
        ]
        return [scuba, free]
    }
}
