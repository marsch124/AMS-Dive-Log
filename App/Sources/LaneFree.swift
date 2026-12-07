import SwiftUI
import DiveCore

// The freediving section: its own part, separate from scuba. A small switch on top leads to the four
// lists: sessions, personal bests, competitions, training plans. The pages and editors are in the Free*.swift files.

enum FreeSection: String, CaseIterable, Identifiable {
    case sessions, bests, competitions, plans
    var id: String { rawValue }
    var title: String { switch self { case .sessions: "Sessions"; case .bests: "Personal bests"; case .competitions: "Competitions"; case .plans: "Training plans" } }
    var symbol: String { switch self { case .sessions: "lungs"; case .bests: "medal"; case .competitions: "flag.checkered"; case .plans: "calendar" } }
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
                    Button { section = s } label: {
                        HStack(spacing: 6) { Image(systemName: s.symbol); Text(s.title).lineLimit(1).minimumScaleFactor(0.8) }
                            .font(.subheadline.weight(.medium))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(section == s ? Look.action : Look.field, in: RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Look.line, lineWidth: section == s ? 0 : 1))
                            .contentShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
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
    var body: some View {
        let hasPartner = store.partner != nil
        let all = FreeRules.sessions(store.data, kind: kind, who: hasPartner ? who : .both, meID: store.me?.id ?? "", partnerID: store.partner?.id ?? "")
        VStack(alignment: .leading, spacing: 8) {
            FieldBox(name: "Kind of session") {
                Flow {
                    Chip(title: "All", symbol: "line.3.horizontal.decrease", on: kind.isEmpty) { kind = "" }
                    ForEach(SessionKind.allCases) { k in Chip(title: k.title, symbol: k.symbol, on: kind == k.rawValue) { kind = kind == k.rawValue ? "" : k.rawValue } }
                }
            }
            FreeWhoChips(who: $who)
            if all.isEmpty {
                EmptyInvite(symbol: "lungs", title: store.data.liveSessions.isEmpty ? "Log your first freediving session" : "No session fits these filters")
            } else {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(FreeRules.byYear(all), id: \.year) { g in
                        Text(verbatim: FreeRules.yearHeading(g)).font(.headline).padding(.top, 6).accessibilityAddTraits(.isHeader)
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
        let kind = SessionKind(rawValue: s.kind)?.title ?? s.kind
        let line = FreeRules.rowLine(s)
        NavigationLink(value: Route.session(s.id)) {
            HStack(alignment: .top, spacing: 10) {
                WaterDot(water: s.water).padding(.top, 6)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(verbatim: Day.shown(s.day)).font(.headline)
                        if s.starred { StarMark() }
                        if !place.isEmpty { Text(place).font(.subheadline).foregroundStyle(Look.quiet) }
                    }
                    Flow(spacing: 8) {
                        Text(kind).font(.subheadline)
                        Text(verbatim: line).font(.subheadline).foregroundStyle(Look.quiet)
                        if showDiver { Text(store.name(of: s.diverID)).font(.subheadline).foregroundStyle(Look.quiet) }
                        if !s.meta.toCheck.isEmpty { ToCheckMark() }
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Look.quiet).padding(.top, 6)
            }
            .padding(10)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background(Look.card, in: RoundedRectangle(cornerRadius: 12))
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
        VStack(alignment: .leading, spacing: 8) {
            FreeWhoChips(who: $who, includeBoth: false)
            if width == .compact {
                column("Every dive", "medal", "Blackouts and shaky surfacings never count.", PersonalBests.everyDive(d, diverID: id), "every", competition: false)
                column("Clean training dives", "checkmark.seal", "Training dives that were not marked \"not clean\".", PersonalBests.cleanTraining(d, diverID: id), "clean", competition: false)
                column("Competition", "flag.checkered", "Starts that got a white card.", PersonalBests.competition(d, diverID: id), "competition", competition: true)
            } else {
                HStack(alignment: .top, spacing: 10) {
                    column("Every dive", "medal", "Blackouts and shaky surfacings never count.", PersonalBests.everyDive(d, diverID: id), "every", competition: false)
                    column("Clean training dives", "checkmark.seal", "Training dives that were not marked \"not clean\".", PersonalBests.cleanTraining(d, diverID: id), "clean", competition: false)
                    column("Competition", "flag.checkered", "Starts that got a white card.", PersonalBests.competition(d, diverID: id), "competition", competition: true)
                }
            }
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
                    NavigationLink(value: competition ? Route.competition(b.sourceID) : Route.session(b.sourceID)) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            VStack(alignment: .leading, spacing: 0) {
                                HStack(alignment: .firstTextBaseline, spacing: 6) {
                                    Text(verbatim: b.discipline).font(.headline)
                                    Text(verbatim: FreeFormat.value(b.value, discipline: b.discipline)).font(.headline)
                                }
                                Text(verbatim: Day.shown(b.day)).font(.footnote).foregroundStyle(Look.quiet)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Look.quiet)
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(Discipline.of(b.discipline)?.title ?? b.discipline) \(FreeFormat.value(b.value, discipline: b.discipline)), \(Day.shown(b.day))")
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
