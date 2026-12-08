import SwiftUI
import DiveCore

// The freediving section: its own part, separate from scuba. A small switch on top leads to the four
// lists: sessions, personal bests, competitions, training plans. The pages and editors are in the Free*.swift files.

enum FreeSection: String, CaseIterable, Identifiable {
    case sessions, bests, competitions, plans
    var id: String { rawValue }
    var title: String { switch self { case .sessions: "Sessions"; case .bests: "Personal bests"; case .competitions: "Competitions"; case .plans: "Training plans" } }
    var symbol: String { switch self { case .sessions: "lungs.fill"; case .bests: "trophy.fill"; case .competitions: "flag.checkered"; case .plans: "calendar" } }
    /// Each section has its own colour (the part itself is hot pink).
    var tint: Tint { switch self { case .sessions: .pink; case .bests: .marigold; case .competitions: .coral; case .plans: .green } }
}

// MARK: - Colours and small pieces shared by the freediving screens

extension SessionKind {
    /// The kind of session in colour: depth royal, pool lime, static violet, dry coral.
    var tint: Tint { switch self { case .depth: .royal; case .pool: .lime; case .staticHold: .violet; case .dry: .coral } }
}
extension Discipline {
    /// Every discipline has its own colour and a symbol that says what is measured.
    var tint: Tint {
        switch self {
        case .STA: .violet; case .DYN: .lime; case .DYNB: .green; case .DNF: .marigold
        case .CWT: .royal; case .CWTB: .periwinkle; case .CNF: .sky; case .FIM: .magenta; case .VWT: .orange
        }
    }
    var symbol: String { switch measure { case .seconds: "timer"; case .distance: "arrow.right.to.line"; case .depth: "arrow.down.to.line" } }
}

/// A coloured panel for things that are not a plain `Card` (a dive, a start, a week): padding 8, own colour.
extension View {
    func freePanel(_ tint: Tint) -> some View {
        self.padding(8).frame(maxWidth: .infinity, alignment: .leading).background(CardPaint(tint: tint))
    }
}

/// A progress bar in colour.
struct FreeBar: View {
    let fraction: Double
    let tint: Tint
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(tint.color.opacity(0.22))
                Capsule().fill(tint.color).frame(width: max(fraction > 0 ? 10 : 0, g.size.width * min(1, max(0, fraction))))
            }
        }
        .frame(height: 10)
        .accessibilityHidden(true)
    }
}

/// A line that leads somewhere: a 30-pt badge, the words, a chevron.
struct FreeLinkRow: View {
    let symbol: String
    let tint: Tint
    let text: String
    var body: some View {
        HStack(spacing: 8) {
            IconBadge(symbol: symbol, tint: tint, size: 30)
            Text(text).font(.subheadline.weight(.medium)).foregroundStyle(Look.text)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(tint.color)
        }
        .frame(minHeight: 36).contentShape(Rectangle())
    }
}

private struct FreeSwitchButton: View {
    let section: FreeSection
    let on: Bool
    let action: () -> Void
    var body: some View {
        let t = section.tint
        Button(action: action) {
            HStack(spacing: 6) {
                if on {
                    // chosen: the whole button is the colour, the symbol sits in a square of its ink
                    Image(sign: section.symbol).font(.system(size: 18, weight: .semibold)).foregroundStyle(t.color)
                        .frame(width: 34, height: 34).background(t.ink, in: RoundedRectangle(cornerRadius: 10)).accessibilityHidden(true)
                } else {
                    IconBadge(symbol: section.symbol, tint: t, size: 34)
                }
                Text(section.title).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.75)
                    .foregroundStyle(on ? t.ink : Look.text)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 5).padding(.vertical, 3)
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(on ? t.color : t.color.opacity(0.16), in: RoundedRectangle(cornerRadius: 11))
            .overlay(RoundedRectangle(cornerRadius: 11).stroke(t.color, lineWidth: on ? 0 : 1.5))
            .contentShape(RoundedRectangle(cornerRadius: 11))
        }
        .buttonStyle(.plain)
    }
}

/// A text id that can drive a sheet.
struct FreeTarget: Identifiable { let id: String }

struct FreeLogScreen: View {
    @EnvironmentObject var store: Store
    @Environment(\.horizontalSizeClass) private var width
    @State private var section: FreeSection = {
        switch RunMode.showKey { case "freeBests": .bests; case "freeComps": .competitions; case "freePlans": .plans; default: .sessions }
    }()
    @State private var kind = ""
    @State private var who: FreeRules.Who = .me
    @State private var logging = false
    @State private var addingCompetition = false
    @State private var addingPlan = false

    var body: some View {
        Page {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: width == .compact ? 2 : 4), spacing: 6) {
                ForEach(FreeSection.allCases) { s in
                    FreeSwitchButton(section: s, on: section == s) { section = s }
                        .accessibilityAddTraits(section == s ? .isSelected : [])
                        .accessibilityIdentifier("free.switch.\(s.rawValue)")
                }
            }
            switch section {
            case .sessions:
                Button { logging = true } label: { Label("Log a session", systemImage: "plus") }
                    .buttonStyle(MainButtonStyle()).accessibilityIdentifier("free.log")
                    .keyboardShortcut("n", modifiers: [.command, .option])
                FreeSessionsSection(kind: $kind, who: $who)
            case .bests:
                FreeBestsSection(who: $who)
            case .competitions:
                Button { addingCompetition = true } label: { Label("Add a competition", systemImage: "plus") }
                    .buttonStyle(MainButtonStyle()).accessibilityIdentifier("free.addCompetition")
                FreeCompetitionsSection()
            case .plans:
                Button { addingPlan = true } label: { Label("Add a training plan", systemImage: "plus") }
                    .buttonStyle(MainButtonStyle()).accessibilityIdentifier("free.addPlan")
                BreathTablesButton()
                FreePlansSection()
            }
        }
        .sheet(isPresented: $logging) { SessionEditor() }
        .sheet(isPresented: $addingCompetition) { CompetitionEditor() }
        .sheet(isPresented: $addingPlan) { PlanEditor() }
        .accessibilityIdentifier("free.screen")
    }
}

// MARK: - Sessions

/// Who is shown: me, the partner, or both. Without a partner there is only one diver.
struct FreeWhoChips: View {
    @EnvironmentObject var store: Store
    @Binding var who: FreeRules.Who
    var includeBoth = true
    var body: some View {
        if let p = store.partner {
            FieldBox(name: "Diver") {
                Flow {
                    Chip(title: store.me?.firstName ?? "Me", symbol: "person", on: who == .me) { who = .me }
                    Chip(title: p.firstName, symbol: "person", on: who == .partner) { who = .partner }
                    if includeBoth { Chip(title: "Both", symbol: "person.2", on: who == .both) { who = .both } }
                }
            }
        }
    }
}

struct FreeSessionsSection: View {
    @EnvironmentObject var store: Store
    @Binding var kind: String
    @Binding var who: FreeRules.Who
    private static let yearColours: [Tint] = [.pink, .marigold, .sky, .lime, .violet, .orange]
    var body: some View {
        let hasPartner = store.partner != nil
        let all = FreeRules.sessions(store.data, kind: kind, who: hasPartner ? who : .both, meID: store.me?.id ?? "", partnerID: store.partner?.id ?? "")
        VStack(alignment: .leading, spacing: 6) {
            FieldBox(name: "Kind of session") {
                Flow {
                    Chip(title: "All", symbol: "line.3.horizontal.decrease", on: kind.isEmpty) { kind = "" }
                    ForEach(SessionKind.allCases) { k in
                        Chip(title: k.title, symbol: k.symbol, on: kind == k.rawValue) { kind = kind == k.rawValue ? "" : k.rawValue }.part(k.tint)
                    }
                }
            }
            FreeWhoChips(who: $who)
            if all.isEmpty {
                EmptyInvite(symbol: "lungs", title: store.data.liveSessions.isEmpty ? "Log your first freediving session" : "No session fits these filters")
            } else {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(FreeRules.byYear(all), id: \.year) { g in
                        let c = Self.yearColours[abs(Int(g.year) ?? 0) % Self.yearColours.count]
                        HStack(spacing: 6) {
                            IconBadge(symbol: "calendar", tint: c, size: 30)
                            Text(verbatim: FreeRules.yearHeading(g)).font(.headline).foregroundStyle(c.color)
                        }
                        .padding(.top, 4).accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
                        ForEach(g.sessions) { s in FreeSessionRow(s: s, showDiver: hasPartner && who == .both) }
                    }
                }
            }
        }
        .task { for id in FreeRules.staleDrafts(store.data) { store.remove(id, in: \.sessions) } }
    }
}

struct FreeSessionRow: View {
    @EnvironmentObject var store: Store
    let s: FreeSession
    var showDiver = false
    var body: some View {
        let place = store.data.placeName(s)
        let k = SessionKind(rawValue: s.kind)
        let kind = k?.title ?? s.kind
        let tint = k?.tint ?? .pink
        let line = FreeRules.rowLine(s)
        let best = FreeRules.bestText(of: s).isEmpty ? FreeRules.dryMinutesText(s) : FreeRules.bestText(of: s)
        NavigationLink(value: Route.session(s.id)) {
            HStack(alignment: .center, spacing: 8) {
                IconBadge(symbol: FilledSymbol.of(k?.symbol ?? "lungs"), tint: tint, size: 38)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text(verbatim: Day.shown(s.day)).font(.headline)
                        if s.starred { StarMark() }
                        if !s.meta.toCheck.isEmpty { ToCheckMark() }
                    }
                    Text(kind + (place.isEmpty ? "" : " · " + place) + (showDiver ? " · " + store.name(of: s.diverID) : ""))
                        .font(.subheadline.weight(.medium)).foregroundStyle(tint.color).lineLimit(2)
                }
                Spacer(minLength: 4)
                if !best.isEmpty { Fact("Best", best) }
                Image(systemName: "chevron.right").font(.footnote).foregroundStyle(tint.color)
            }
            .freePanel(tint)
            .frame(minHeight: 40)
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(Day.shown(s.day)), \(place), \(kind), \(line)")
        .accessibilityIdentifier("free.row.\(s.id)")
    }
}

// MARK: - Personal bests

/// Three lists side by side on a wide screen, stacked with clear headings on an iPhone.
struct FreeBestsSection: View {
    @EnvironmentObject var store: Store
    @Environment(\.horizontalSizeClass) private var width
    @Binding var who: FreeRules.Who
    var body: some View {
        let id = (who == .partner ? store.partner?.id : store.me?.id) ?? ""
        let d = store.data
        VStack(alignment: .leading, spacing: 6) {
            FreeWhoChips(who: $who, includeBoth: false)
            if width == .compact {
                column("Every dive", "trophy", "Blackouts and shaky surfacings never count.", PersonalBests.everyDive(d, diverID: id), "every", competition: false)
                column("Clean training dives", "checkmark.seal", "Training dives that were not marked \"not clean\".", PersonalBests.cleanTraining(d, diverID: id), "clean", competition: false)
                column("Competition", "flag.checkered", "Starts that got a white card.", PersonalBests.competition(d, diverID: id), "competition", competition: true)
            } else {
                HStack(alignment: .top, spacing: 6) {
                    column("Every dive", "trophy", "Blackouts and shaky surfacings never count.", PersonalBests.everyDive(d, diverID: id), "every", competition: false)
                    column("Clean training dives", "checkmark.seal", "Training dives that were not marked \"not clean\".", PersonalBests.cleanTraining(d, diverID: id), "clean", competition: false)
                    column("Competition", "flag.checkered", "Starts that got a white card.", PersonalBests.competition(d, diverID: id), "competition", competition: true)
                }
            }
            Numbers010BestCurves(diverID: id)   // 0.10 numbers lane: each discipline's best over time
        }
    }
    private func column(_ title: String, _ symbol: String, _ note: String, _ list: [Best], _ key: String, competition: Bool) -> some View {
        Card {
            Heading(title, symbol: symbol)
            Text(note).font(.footnote).foregroundStyle(Look.quiet)
            if list.isEmpty {
                Text("Nothing here yet.").font(.subheadline).foregroundStyle(Look.quiet)
            } else {
                ForEach(list) { b in
                    let dis = Discipline.of(b.discipline)
                    let t = dis?.tint ?? .marigold
                    NavigationLink(value: competition ? Route.competition(b.sourceID) : Route.session(b.sourceID)) {
                        HStack(alignment: .center, spacing: 8) {
                            IconBadge(symbol: "trophy.fill", tint: t, size: 40)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(verbatim: b.discipline).font(.headline).foregroundStyle(t.color)
                                Text(dis?.title ?? "").font(.footnote).foregroundStyle(Look.quiet).lineLimit(1)
                                Text(verbatim: Day.shown(b.day)).font(.footnote).foregroundStyle(Look.quiet)
                            }
                            Spacer(minLength: 2)
                            Text(verbatim: FreeFormat.value(b.value, discipline: b.discipline)).font(.title2.weight(.bold)).foregroundStyle(t.color)
                                .minimumScaleFactor(0.7).lineLimit(1)
                        }
                        .freePanel(t)
                        .contentShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(dis?.title ?? b.discipline) \(FreeFormat.value(b.value, discipline: b.discipline)), \(Day.shown(b.day))")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .accessibilityIdentifier("free.bests.\(key)")
    }
}

// MARK: - Saving (shared by the editor and the session page)

extension Store {
    /// Saves a session and what hangs on it: ONE follow-up reminder when something happened (neutral words,
    /// nothing medical on a lock screen), and the planned session it was made from ticked as done.
    func saveFreeSession(_ session: FreeSession) {
        var s = session
        if s.meta.origin == "plan-draft" { s.meta.origin = "" }
        put(s, in: \.sessions)
        let rid = FreeRules.reminderID(for: s.id)
        let existing = data.reminders.first { $0.id == rid }
        if FreeRules.hasEvent(s), !s.followUpDay.isEmpty {
            put(FreeRules.followUpReminder(for: s, existing: existing), in: \.reminders)
        } else if let existing, !existing.isRemoved {
            remove(rid, in: \.reminders)
        }
        if !s.planID.isEmpty, let p = FreeRules.markDone(plannedID: s.planID, in: data.live(data.plans)) { put(p, in: \.plans) }
    }
}
