import Foundation

// What goes on each printed page, as plain data: the lines of text and their order. The app draws these on
// A4 paper (white, dark ink); nothing here knows about drawing, so it can be tested.

public struct PrintRow: Equatable {
    public var label: String
    public var value: String
    public init(_ label: String, _ value: String) { self.label = label; self.value = value }
}

/// A box on the page: one dive of a book, one certificate card, one line of a list.
public struct PrintEntry: Equatable {
    public var title: String
    public var subtitle: String
    public var rows: [PrintRow]
    public var text: String
    public init(title: String, subtitle: String = "", rows: [PrintRow] = [], text: String = "") { self.title = title; self.subtitle = subtitle; self.rows = rows; self.text = text }
}

public struct PrintBlock: Equatable {
    public enum Kind: Equatable { case title, heading, facts, paragraph, photos, sketches, signatures, entries, grid }
    public var kind: Kind
    public var heading: String
    public var text: String
    public var rows: [PrintRow]
    public var entries: [PrintEntry]
    public var fileIDs: [String]
    public init(_ kind: Kind, heading: String = "", text: String = "", rows: [PrintRow] = [], entries: [PrintEntry] = [], fileIDs: [String] = []) {
        self.kind = kind; self.heading = heading; self.text = text; self.rows = rows; self.entries = entries; self.fileIDs = fileIDs
    }
}

public struct PrintPage: Equatable {
    public var chapter: String
    public var blocks: [PrintBlock]
    public init(chapter: String = "", blocks: [PrintBlock]) { self.chapter = chapter; self.blocks = blocks }
}

public struct PrintChapter: Equatable {
    public var title: String
    /// 1 = the first page.
    public var firstPage: Int
}

public struct PrintDocument: Equatable {
    public var title: String
    public var pages: [PrintPage]
    public var chapters: [PrintChapter]
    public init(title: String, pages: [PrintPage]) {
        self.title = title; self.pages = pages
        var out: [PrintChapter] = []
        for (i, p) in pages.enumerated() where !p.chapter.isEmpty && out.last?.title != p.chapter { out.append(PrintChapter(title: p.chapter, firstPage: i + 1)) }
        chapters = out
    }
}

public enum PrintPlan {
    // MARK: Helpers

    static func gasText(_ g: GasUse) -> String {
        var s = Calc.mixName(o2: g.o2, he: g.he)
        if !g.role.isEmpty { s += " (\(g.role))" }
        if g.litres > 0 { s += " · \(Num.text(g.litres)) L" }
        if g.startBar > 0 || g.endBar > 0 { s += " · \(Num.text(g.startBar)) → \(Num.text(g.endBar)) bar" }
        return s
    }
    static func stopsText(_ stops: [Stop]) -> String {
        stops.map { "\(Num.text($0.depth)) m × \(Num.text($0.minutes)) min" + ($0.gas.isEmpty ? "" : " \($0.gas)") }.joined(separator: ", ")
    }
    static func row(_ label: String, _ value: String) -> PrintRow? { value.isEmpty ? nil : PrintRow(label, value) }
    static func m(_ v: Double) -> String { v > 0 ? Num.text(v) + " m" : "" }

    /// Splits long text on paragraph ends so each piece fits one page.
    public static func chunk(_ text: String, maxChars: Int) -> [String] {
        var out: [String] = [], cur = ""
        for para in text.components(separatedBy: "\n") {
            var p = para
            while p.count > maxChars { out.append(cur); cur = ""; out.append(String(p.prefix(maxChars))); p = String(p.dropFirst(maxChars)) }
            if cur.count + p.count + 1 > maxChars, !cur.isEmpty { out.append(cur); cur = "" }
            cur += (cur.isEmpty ? "" : "\n") + p
        }
        out.append(cur)
        return out.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }
    public static func chunk<T>(_ items: [T], size: Int) -> [[T]] {
        guard size > 0 else { return [items] }
        return stride(from: 0, to: items.count, by: size).map { Array(items[$0..<min($0 + size, items.count)]) }
    }

    static func place(_ data: AppData, _ d: Dive) -> String {
        let name = data.placeName(d)
        let country = data.site(d.siteID)?.country ?? ""
        return [name, country].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    // MARK: One dive as a page

    /// The lines of one dive page: facts for each diver, gas, plan and real, notes, pictures, signatures, the scan page.
    public static func diveBlocks(_ data: AppData, _ d: Dive) -> [PrintBlock] {
        var b: [PrintBlock] = []
        let title = Day.shown(d.day).isEmpty ? "Dive" : "Dive on \(Day.shown(d.day))"
        b.append(PrintBlock(.title, heading: title, text: place(data, d)))
        let ticks = d.ticks.compactMap { DiveTick(rawValue: $0)?.title }.joined(separator: ", ")
        b.append(PrintBlock(.facts, heading: "Dive", rows: [
            row("Date", Day.shown(d.day)), row("Time in", d.timeIn), row("Place", place(data, d)), row("Water", Water.of(d.water)?.title ?? ""),
            row("Kind", ticks), row("Trip", data.trip(d.tripID)?.name ?? ""), row("Boat", d.boat),
        ].compactMap { $0 }))
        let counts = [String: [String: Int]]()
        for p in d.parts {
            let who = data.diver(p.diverID)?.name ?? "Diver"
            var rows: [PrintRow?] = [row("Dive number", p.number), row("Max depth", m(p.maxDepth)), row("Average depth", m(p.avgDepth)),
                                     row("Dive time", p.minutes > 0 ? Num.minutes(p.minutes) : "")]
            for g in p.gases { rows.append(PrintRow(g.role.isEmpty ? "Gas" : g.role.capitalized, gasText(g))) }
            rows.append(row("Weight", p.weightKg > 0 ? Num.text(p.weightKg) + " kg" : ""))
            rows.append(row("Suit", p.suit))
            if let s = Calc.sacShown(p) { rows.append(PrintRow("Air use", Num.text(s.value) + " L/min" + (s.calculated ? " (calculated)" : ""))) }
            rows.append(row("Stops made", stopsText(p.stops)))
            _ = counts
            b.append(PrintBlock(.facts, heading: who, rows: rows.compactMap { $0 }))
        }
        var cond: [PrintRow?] = [row("Water temperature", d.waterTemp.map { Num.text($0) + " °C" } ?? ""), row("Air temperature", d.airTemp.map { Num.text($0) + " °C" } ?? ""),
                                 row("Visibility", d.visibility.map { Num.text($0) + " m" } ?? ""), row("Current", d.current), row("Waves", d.waves), row("Weather", d.weather), row("Entry", d.entry)]
        let team = (d.buddyIDs.compactMap { data.contact($0)?.name } + [data.contact(d.guideID)?.name].compactMap { $0 }).joined(separator: ", ")
        cond.append(row("Team", team)); cond.append(row("Centre", data.contact(d.centreID)?.name ?? ""))
        let condRows = cond.compactMap { $0 }
        if !condRows.isEmpty { b.append(PrintBlock(.facts, heading: "Conditions and team", rows: condRows)) }
        if !d.plan.isEmpty || !d.notesPlanned.isEmpty || !d.notesPerformed.isEmpty {
            let real = d.parts.first
            var rows: [PrintRow?] = []
            func pair(_ label: String, _ plan: String, _ real: String) { if !plan.isEmpty || !real.isEmpty { rows.append(PrintRow(label, "planned \(plan.isEmpty ? "–" : plan) · real \(real.isEmpty ? "–" : real)")) } }
            pair("Max depth", m(d.plan.maxDepth), m(real?.maxDepth ?? 0))
            pair("Bottom time", d.plan.bottomMinutes > 0 ? Num.minutes(d.plan.bottomMinutes) : "", "")
            pair("Run time", d.plan.runtimeMinutes > 0 ? Num.minutes(d.plan.runtimeMinutes) : "", real.map { $0.minutes > 0 ? Num.minutes($0.minutes) : "" } ?? "")
            pair("Stops", stopsText(d.plan.stops), stopsText(real?.stops ?? []))
            for g in d.plan.gases { rows.append(PrintRow("Planned gas", gasText(g))) }
            b.append(PrintBlock(.facts, heading: "Plan and what happened", text: [d.notesPlanned.isEmpty ? "" : "Plan: " + d.notesPlanned, d.notesPerformed.isEmpty ? "" : "Done: " + d.notesPerformed].filter { !$0.isEmpty }.joined(separator: "\n"), rows: rows.compactMap { $0 }))
        }
        let notes = ([d.notes] + d.parts.map(\.notes)).filter { !$0.isEmpty }.joined(separator: "\n")
        if !notes.isEmpty { b.append(PrintBlock(.paragraph, heading: "Notes", text: notes)) }
        if !d.photoFileIDs.isEmpty { b.append(PrintBlock(.photos, heading: "Photos", fileIDs: Array(d.photoFileIDs.prefix(4)))) }
        if !d.sketchFileIDs.isEmpty { b.append(PrintBlock(.sketches, heading: "Sketch", fileIDs: Array(d.sketchFileIDs.prefix(2)))) }
        let sigs = d.parts.map(\.signatureFileID).filter { !$0.isEmpty } + d.signatureFileIDs
        b.append(PrintBlock(.signatures, heading: "Signature and stamp", fileIDs: Array(sigs.prefix(4))))
        if d.scan.isSet {
            b.append(PrintBlock(.paragraph, heading: "Typed from", text: "\(data.book(d.scan.bookID)?.title ?? "A scanned logbook"), page \(d.scan.page)"))
        }
        return b
    }

    public static func dive(_ data: AppData, id: String) -> PrintDocument {
        guard let d = data.dive(id) else { return PrintDocument(title: "Dive", pages: []) }
        return PrintDocument(title: "Dive on \(Day.shown(d.day))", pages: [PrintPage(blocks: diveBlocks(data, d))])
    }

    // MARK: Books

    /// One dive as a compact box for a book page.
    static func entry(_ data: AppData, _ d: Dive, diverID: String, count: Int?) -> PrintEntry {
        let p = data.part(d, diverID)
        let number = (p?.number.isEmpty == false ? p!.number : count.map { Num.grouped($0) } ?? "")
        var rows: [PrintRow?] = [row("Depth", m(p?.maxDepth ?? 0)), row("Time", (p?.minutes ?? 0) > 0 ? Num.minutes(p!.minutes) : ""),
                                 row("Gas", p?.gases.first.map(gasText) ?? ""), row("Water", d.waterTemp.map { Num.text($0) + " °C" } ?? ""),
                                 row("Visibility", d.visibility.map { Num.text($0) + " m" } ?? "")]
        if let tick = Optional(d.ticks.compactMap { DiveTick(rawValue: $0)?.title }.joined(separator: ", ")), !tick.isEmpty { rows.append(PrintRow("Kind", tick)) }
        return PrintEntry(title: (number.isEmpty ? "" : "No. \(number) · ") + Day.shown(d.day) + (d.timeIn.isEmpty ? "" : " " + d.timeIn),
                          subtitle: place(data, d), rows: rows.compactMap { $0 }, text: String(d.notes.prefix(240)))
    }

    static func facts(_ n: ScubaNumbers) -> [PrintRow] {
        var rows = [PrintRow("Dives", Num.grouped(n.dives)), PrintRow("Time under water", NumbersRules.longTime(minutes: n.minutes))]
        rows += n.records.map { PrintRow($0.title, $0.value + ($0.detail.isEmpty ? "" : " (\($0.detail))")) }
        rows.append(PrintRow("Dive sites", Num.grouped(n.places))); rows.append(PrintRow("Countries", Num.grouped(n.countries)))
        return rows
    }

    /// Two dives to a page, a new page at each chapter.
    static func divePages(_ data: AppData, _ dives: [Dive], diverID: String, counts: [String: Int], chapter: (Dive) -> String) -> [PrintPage] {
        var pages: [PrintPage] = []
        var run: [Dive] = [], runChapter = ""
        func flush() {
            for pair in chunk(run, size: 2) {
                pages.append(PrintPage(chapter: runChapter, blocks: [PrintBlock(.entries, entries: pair.map { entry(data, $0, diverID: diverID, count: counts[$0.id]) })]))
            }
            run = []
        }
        for d in dives {
            let c = chapter(d)
            if c != runChapter { flush(); runChapter = c }
            run.append(d)
        }
        flush()
        return pages
    }

    static func cover(_ title: String, _ who: String, rows: [PrintRow], chapter: String) -> PrintPage {
        PrintPage(chapter: chapter, blocks: [PrintBlock(.title, heading: title, text: who), PrintBlock(.facts, heading: "In numbers", rows: rows)])
    }

    /// Cover, the year's numbers, then the dives one after another with a chapter for each month.
    public static func year(_ data: AppData, year: Int, diverID: String) -> PrintDocument {
        let who = data.diver(diverID)?.name ?? ""
        let counts = data.countByDate(of: diverID)
        let dives = data.dives(of: diverID).filter { Day.year($0.day) == String(year) }
        var inYear = AppData(); inYear.divers = data.divers; inYear.dives = dives; inYear.sites = data.sites; inYear.contacts = data.contacts
        let n = NumbersRules.scuba(inYear, diverID: diverID)
        var pages = [cover("Logbook \(year)", who, rows: facts(n), chapter: "Cover")]
        var numRows: [PrintRow] = n.byWater.map { PrintRow($0.label, Num.count($0.count, "dive", "dives")) }
        numRows += n.topSites.prefix(5).map { PrintRow($0.label, Num.count($0.count, "dive", "dives")) }
        pages.append(PrintPage(chapter: "The year in numbers", blocks: [PrintBlock(.title, heading: "The year in numbers", text: String(year)),
                                                                      PrintBlock(.facts, heading: "By water and by place", rows: numRows)]))
        pages += divePages(data, dives, diverID: diverID, counts: counts) { d in
            let day = d.day.count >= 7 ? String(d.day.prefix(7)) : Day.year(d.day); return Day.shown(day)
        }
        return PrintDocument(title: "Logbook \(year)", pages: pages)
    }

    /// The whole logbook: cover with the totals, then a chapter for each year.
    public static func logbook(_ data: AppData, diverID: String) -> PrintDocument {
        let who = data.diver(diverID)?.name ?? ""
        let counts = data.countByDate(of: diverID)
        let dives = data.dives(of: diverID)
        let n = NumbersRules.scuba(data, diverID: diverID)
        var pages = [cover("Logbook", who, rows: facts(n), chapter: "Cover")]
        let byYear = Dictionary(grouping: dives) { Day.year($0.day) }
        for y in byYear.keys.sorted() {
            let list = byYear[y] ?? []
            let mins = list.compactMap { data.part($0, diverID)?.minutes }.reduce(0, +)
            let deepest = list.compactMap { data.part($0, diverID)?.maxDepth }.max() ?? 0
            let label = y.isEmpty ? "Year not said" : y
            pages.append(PrintPage(chapter: label, blocks: [PrintBlock(.title, heading: label, text: Num.count(list.count, "dive", "dives")),
                PrintBlock(.facts, heading: "In numbers", rows: [PrintRow("Dives", Num.grouped(list.count)), PrintRow("Time under water", NumbersRules.longTime(minutes: mins)), PrintRow("Deepest", m(deepest))].filter { !$0.value.isEmpty })]))
            pages += divePages(data, list, diverID: diverID, counts: counts) { _ in label }
        }
        return PrintDocument(title: "Logbook of \(who)", pages: pages)
    }

    // MARK: Story, certificates, site, career

    public static func highlight(_ data: AppData, id: String) -> PrintDocument {
        guard let h = data.highlights.first(where: { $0.id == id && !$0.isRemoved }) else { return PrintDocument(title: "Highlight", pages: []) }
        let linked: [PrintEntry] = h.diveIDs.compactMap { data.dive($0) }.map { d in
            let p = d.parts.first
            return PrintEntry(title: Day.shown(d.day) + " · " + place(data, d), subtitle: [m(p?.maxDepth ?? 0), (p?.minutes ?? 0) > 0 ? Num.minutes(p!.minutes) : ""].filter { !$0.isEmpty }.joined(separator: " · "))
        }
        let chunks = chunk(h.story, maxChars: 2600)
        var first: [PrintBlock] = [PrintBlock(.title, heading: h.title, text: [h.subtitle, Day.shown(h.day)].filter { !$0.isEmpty }.joined(separator: " · "))]
        let linkRows = [row("Sites", h.siteIDs.compactMap { data.site($0)?.name }.joined(separator: ", ")),
                        row("People", h.contactIDs.compactMap { data.contact($0)?.name }.joined(separator: ", "))].compactMap { $0 }
        if !linkRows.isEmpty { first.append(PrintBlock(.facts, heading: "Linked", rows: linkRows)) }
        if !h.coverFileID.isEmpty { first.append(PrintBlock(.photos, fileIDs: [h.coverFileID])) }
        if let t = chunks.first { first.append(PrintBlock(.paragraph, text: t)) }
        var pages = [PrintPage(blocks: first)]
        for t in chunks.dropFirst() { pages.append(PrintPage(blocks: [PrintBlock(.paragraph, text: t)])) }
        for part in chunk(linked, size: 14) { pages.append(PrintPage(blocks: [PrintBlock(.entries, heading: "Dives in this story", entries: part)])) }
        return PrintDocument(title: h.title, pages: pages)
    }

    public static func certificates(_ data: AppData, diverID: String) -> PrintDocument {
        let who = data.diver(diverID)?.name ?? ""
        let certs = data.live(data.certificates).filter { $0.diverID == diverID }.sorted { ($0.issueDay, $0.id) < ($1.issueDay, $1.id) }
        let cards = certs.map { c in
            PrintEntry(title: c.agency.isEmpty ? (PaperKind(rawValue: c.kind)?.title ?? "Paper") : c.agency,
                       subtitle: c.title.isEmpty ? (PaperKind(rawValue: c.kind)?.title ?? "") : c.title,
                       rows: [row("Number", c.number), row("Issued", Day.shown(c.issueDay)), row("Runs out", Day.shown(c.expiryDay))].compactMap { $0 })
        }
        let pages = chunk(cards, size: 12).enumerated().map { i, part in
            PrintPage(blocks: [PrintBlock(.title, heading: i == 0 ? "Certificates" : "Certificates, continued", text: who), PrintBlock(.grid, entries: part)])
        }
        return PrintDocument(title: "Certificates of \(who)", pages: pages.isEmpty ? [PrintPage(blocks: [PrintBlock(.title, heading: "Certificates", text: who)])] : pages)
    }

    public static func site(_ data: AppData, id: String) -> PrintDocument {
        guard let s = data.site(id) else { return PrintDocument(title: "Dive site", pages: []) }
        let ownerID = data.owner?.id ?? ""
        let dives = data.live(data.dives).filter { $0.siteID == id }.sorted { DiveOrder.key($0) < DiveOrder.key($1) }
        // The people met on the dives here (team, guide, centre), each once, by name.
        var people: [String] = []
        for d in dives { for id in d.buddyIDs + [d.guideID, d.centreID] { if let n = data.contact(id)?.name, !people.contains(n) { people.append(n) } } }
        let facts: [PrintRow] = [row("Country", s.country), row("Region", s.region), row("Water", Water.of(s.water)?.title ?? ""), row("Kind", s.kinds.joined(separator: ", ")),
                                 row("Deepest", m(s.maxDepth)), row("Position", s.latitude.flatMap { la in s.longitude.map { String(format: "%.4f, %.4f", la, $0) } } ?? ""),
                                 row("Getting there", s.access), row("Hazards", s.hazards), row("Dives here", Num.grouped(dives.count)),
                                 row("People", people.joined(separator: ", "))].compactMap { $0 }
        var first: [PrintBlock] = [PrintBlock(.title, heading: s.name, text: s.country), PrintBlock(.facts, heading: "The site", rows: facts)]
        if !s.text.isEmpty { first.append(PrintBlock(.paragraph, heading: "About the site", text: String(s.text.prefix(2000)))) }
        let lines = dives.map { d -> PrintEntry in
            let p = data.part(d, ownerID) ?? d.parts.first
            return PrintEntry(title: Day.shown(d.day) + (p.map { $0.number.isEmpty ? "" : " · No. \($0.number)" } ?? ""),
                              subtitle: [m(p?.maxDepth ?? 0), (p?.minutes ?? 0) > 0 ? Num.minutes(p!.minutes) : ""].filter { !$0.isEmpty }.joined(separator: " · "))
        }
        let parts = chunk(lines, size: 22)
        var pages = [PrintPage(blocks: first + (parts.first.map { [PrintBlock(.entries, heading: "Dives here", entries: $0)] } ?? []))]
        for p in parts.dropFirst() { pages.append(PrintPage(blocks: [PrintBlock(.entries, heading: "Dives here, continued", entries: p)])) }
        return PrintDocument(title: s.name, pages: pages)
    }

    public static func career(_ data: AppData, diverID: String) -> PrintDocument {
        let who = data.diver(diverID)?.name ?? ""
        let t = Numbers.teaching(data, diverID: diverID)
        let rows = data.live(data.career).filter { $0.diverID == diverID }
        let numbers = rows.filter { $0.kind == "numbers" }
        let levels = Dictionary(grouping: numbers) { $0.level.isEmpty ? $0.title : $0.level }.map { name, list -> PrintRow in
            let years = list.map { Day.year($0.day) }.filter { !$0.isEmpty }.sorted()
            let span = years.first == years.last ? (years.first ?? "") : "\(years.first ?? "")–\(years.last ?? "")"
            return PrintRow(name, [span, Num.count(list.map(\.students).reduce(0, +), "student", "students"), Num.count(list.map(\.certifications).reduce(0, +), "certification", "certifications")].filter { !$0.hasPrefix(" ") && !$0.isEmpty }.joined(separator: " · "))
        }.sorted { $0.label < $1.label }
        let timeline = rows.filter { $0.kind == "milestone" }.sorted { ($0.day, $0.id) < ($1.day, $1.id) }
            .map { PrintEntry(title: Day.shown($0.day) + " · " + $0.title, subtitle: $0.place, text: String($0.text.prefix(200))) }
        let top: [PrintBlock] = [PrintBlock(.title, heading: "Instructor record", text: who),
            PrintBlock(.facts, heading: "The numbers", rows: [PrintRow("Students taught", Num.grouped(t.students)), PrintRow("Certifications issued", Num.grouped(t.certifications)), PrintRow("Years teaching", Num.grouped(t.years))]),
            PrintBlock(.facts, heading: "Levels taught", rows: levels)]
        let parts = chunk(timeline, size: 12)
        var pages = [PrintPage(blocks: top + (parts.first.map { [PrintBlock(.entries, heading: "Timeline", entries: $0)] } ?? []))]
        for p in parts.dropFirst() { pages.append(PrintPage(blocks: [PrintBlock(.entries, heading: "Timeline, continued", entries: p)])) }
        return PrintDocument(title: "Instructor record of \(who)", pages: pages)
    }

    /// The document for a request, used by the app.
    public static func document(_ data: AppData, kind: String, id: String = "", year: Int = 0, diverID: String = "") -> PrintDocument {
        switch kind {
        case "dive": return dive(data, id: id)
        case "year": return self.year(data, year: year, diverID: diverID)
        case "logbook": return logbook(data, diverID: diverID)
        case "highlight": return highlight(data, id: id)
        case "certificates": return certificates(data, diverID: diverID)
        case "site": return site(data, id: id)
        default: return career(data, diverID: diverID)
        }
    }
}
