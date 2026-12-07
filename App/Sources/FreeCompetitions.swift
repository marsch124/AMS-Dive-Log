import SwiftUI
import DiveCore

struct FreeCompetitionsSection: View {
    @EnvironmentObject var store: Store
    var body: some View {
        let list = FreeRules.competitions(store.data)
        if list.isEmpty {
            EmptyInvite(symbol: "flag.checkered", title: "Add your first competition: as an athlete, an organiser, a judge or safety.")
        } else {
            LazyVStack(spacing: 6) {
                ForEach(list) { c in
                    NavigationLink(value: Route.competition(c.id)) {
                        HStack(alignment: .top, spacing: 8) {
                            IconBadge(symbol: "flag.checkered", tint: .coral, size: 38)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(c.name.isEmpty ? "Competition" : c.name).font(.headline)
                                FactGrid(minimum: 120) {
                                    Fact("Days", FreeRules.daysText(c))
                                    if !c.place.isEmpty { Fact("Place", c.place) }
                                    if !c.rules.isEmpty { Fact("Rules", c.rules) }
                                    if !c.roles.isEmpty { Fact("My role", FreeRules.rolesText(c)) }
                                    Fact("Starts", "\(c.starts.count)")
                                }
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Tint.coral.color).padding(.top, 12)
                        }
                        .freePanel(.coral)
                        .frame(minHeight: 40)
                        .contentShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("comp.row.\(c.id)")
                }
            }
        }
    }
}

/// An event with its starts: announced, reached, card, penalties, points, place.
struct CompetitionPage: View {
    let competitionID: String
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var changing = false

    var body: some View {
        Group {
            if let c = store.data.competitions.first(where: { $0.id == competitionID && !$0.isRemoved }) { content(c) }
            else { Page { EmptyInvite(symbol: "flag.checkered", title: "This competition is not here any more.") } }
        }
        .sheet(isPresented: $changing) { CompetitionEditor(competitionID: competitionID) }
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    @ViewBuilder private func content(_ c: Competition) -> some View {
        Page {
            Card {
                HStack(spacing: 8) {
                    IconBadge(symbol: "flag.checkered", tint: .coral, size: 40)
                    Text(c.name.isEmpty ? "Competition" : c.name).font(.title3.weight(.semibold))
                }
                FactGrid {
                    Fact("Days", FreeRules.daysText(c))
                    if !c.rules.isEmpty { Fact("Rules", c.rules + (c.rulesVersion.isEmpty ? "" : " " + c.rulesVersion)) }
                    if !c.roles.isEmpty { Fact(c.roles.count == 1 ? "My role" : "My roles", FreeRules.rolesText(c)) }
                }
                if let site = store.data.site(c.siteID) {
                    NavigationLink(value: Route.site(site.id)) { FreeLinkRow(symbol: "mappin.and.ellipse", tint: .green, text: site.name) }.buttonStyle(.plain)
                } else if !c.place.isEmpty { Fact("Place", c.place) }
                Button { changing = true } label: { Label("Change", systemImage: "pencil") }
                    .buttonStyle(MainButtonStyle()).accessibilityIdentifier("comp.change")
            }
            Card {
                Heading("Starts", symbol: "flag.checkered")
                if c.starts.isEmpty { Text("No starts yet. Use Change to add them.").font(.subheadline).foregroundStyle(Look.quiet) }
            }
            ForEach(c.starts.sorted { ($0.day, $0.discipline) < ($1.day, $1.discipline) }) { st in startCard(st) }
            let people = c.contactIDs.compactMap { store.data.contact($0) }
            if !people.isEmpty {
                Card {
                    Heading("People", symbol: "person.2")
                    ForEach(people) { p in
                        NavigationLink(value: Route.contact(p.id)) {
                            FreeLinkRow(symbol: "person.fill", tint: .violet, text: p.name)
                        }.buttonStyle(.plain)
                    }
                }
            }
            if !c.notes.isEmpty { Card { Heading("Notes", symbol: "note.text"); Text(c.notes).font(.subheadline) } }
            if !c.fileIDs.isEmpty { Card { FileStrip(title: "Papers and results", ids: .constant(c.fileIDs), kind: "pdf", editable: false, day: c.startDay) } }
            Button("Remove this competition") {
                store.remove(c.id, in: \.competitions, undoWord: "Competition")
                dismiss()
            }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("comp.remove")
        }
        .navigationTitle(c.name.isEmpty ? "Competition" : c.name)
    }

    private func startCard(_ st: CompStart) -> some View {
        let dis = Discipline.of(st.discipline)
        let tint = dis?.tint ?? .coral
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center, spacing: 8) {
                IconBadge(symbol: "trophy.fill", tint: tint, size: 38)
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: st.discipline).font(.headline).foregroundStyle(tint.color)
                    if let dis { Text(dis.title).font(.subheadline).foregroundStyle(Look.quiet).lineLimit(1) }
                }
                Spacer(minLength: 4)
                if !st.day.isEmpty { Fact("Day", Day.shown(st.day)) }
            }
            FactGrid(minimum: 130) {
                if st.announced > 0 { Fact("Announced", FreeFormat.value(st.announced, discipline: st.discipline)) }
                if st.reached > 0 { Fact("Reached", FreeFormat.value(st.reached, discipline: st.discipline)) }
                if let card = Card2.title(st.card) { Fact("Judges card", card) }
                if st.place > 0 { Fact("Placing", "\(st.place)") }
                if store.partner != nil, !st.diverID.isEmpty { Fact("Diver", store.name(of: st.diverID)) }
                if !st.penalties.isEmpty { Fact("Penalties", FreeRules.penaltyText(st)) }
                Fact("Points", Num.text(st.points))
            }
            HStack(spacing: 8) {
                if FreeRules.pointsAreCalculated(st) { CalculatedMark() } else { Text("Points changed by hand").font(.footnote).foregroundStyle(Look.quiet) }
            }
            if !st.note.isEmpty { Text(st.note).font(.subheadline).foregroundStyle(Look.quiet) }
        }
        .freePanel(tint)
    }
}

/// Words for the judges' card ("" = none said).
enum Card2 {
    static func title(_ raw: String) -> String? { DiveCore.Card(rawValue: raw)?.title }
}

// MARK: - Editor

struct CompetitionEditor: View {
    var competitionID: String? = nil
    @EnvironmentObject var store: Store
    @State private var c = Competition()
    @State private var loaded = false
    @State private var isNew = true

    var body: some View {
        FormSheet(title: isNew ? "Add a competition" : "Change competition", canSave: !c.name.trimmingCharacters(in: .whitespaces).isEmpty, onSave: save) {
            Card {
                Heading("The event", symbol: "flag.checkered")
                TextRow("Competition name", text: $c.name)
                DayRow("First day", day: $c.startDay)
                DayRow("Last day", day: $c.endDay)
                SiteRow(siteID: $c.siteID, siteName: $c.place)
                FieldGrid {
                    ChoiceRow("Rules", selection: $c.rules, options: ["AIDA", "CMAS", "Swedish federation", "Club"].map { ($0, $0) }, none: "Not said")
                    TextRow("Version of the rules", text: $c.rulesVersion, prompt: "17.4")
                }
                FieldBox(name: "My role") {
                    Flow { ForEach(FreeRules.roleWords, id: \.value) { r in
                        Chip(title: r.title, symbol: "circle", on: c.roles.contains(r.value)) {
                            if let i = c.roles.firstIndex(of: r.value) { c.roles.remove(at: i) } else { c.roles.append(r.value) }
                        }
                    } }
                }
            }
            if c.starts.isEmpty {
                Card {
                    Heading("Starts", symbol: "flag.checkered")
                    Text("Add each start: what was announced, what was reached, the card and the points.").font(.footnote).foregroundStyle(Look.quiet)
                }
            }
            ForEach($c.starts) { $st in
                FreeStartEditor(start: $st, number: (c.starts.firstIndex { $0.id == st.id } ?? 0) + 1) { c.starts.removeAll { $0.id == st.id } }
            }
            Button {
                var st = CompStart(); st.diverID = store.me?.id ?? ""; st.day = c.startDay
                if let last = c.starts.last { st.discipline = last.discipline; st.diverID = last.diverID; st.day = last.day }
                c.starts.append(st)
            } label: { Label("Add a start", systemImage: "plus") }
                .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("comp.editor.addStart")
            Card {
                Heading("People and notes", symbol: "person.2")
                ContactsRow(name: "People (organising team, judges, safety)", ids: $c.contactIDs)
                NoteRow("Notes", text: $c.notes)
                FileStrip(title: "Papers and results", ids: $c.fileIDs, kind: "pdf", day: c.startDay)
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            if let id = competitionID, let found = store.data.competitions.first(where: { $0.id == id && !$0.isRemoved }) { c = found; isNew = false }
            else { c.startDay = Day.today; c.roles = ["athlete"] }
        }
    }
    private func save() { var out = c; if out.endDay.isEmpty { out.endDay = out.startDay }; store.put(out, in: \.competitions) }
}

/// One start. Points are calculated from what was reached, the card and the penalties, and can be changed by hand.
struct FreeStartEditor: View {
    @Binding var start: CompStart
    let number: Int
    let onRemove: () -> Void
    @EnvironmentObject var store: Store
    @State private var byHand = false
    @State private var penaltyName = ""
    @State private var penaltyPoints = 0.0

    var body: some View {
        let dis = Discipline.of(start.discipline)
        let calc = AidaPoints.final(start)
        let tint = dis?.tint ?? .coral
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                IconBadge(symbol: "trophy.fill", tint: tint, size: 38)
                Text("Start \(number)").font(.headline).foregroundStyle(tint.color)
                Spacer(); Button("Remove") { onRemove() }.buttonStyle(SmallButtonStyle())
            }
            DayRow("Day", day: $start.day)
            FieldGrid {
                if store.partner != nil {
                    ChoiceRow("Diver", selection: $start.diverID, options: store.data.liveDivers.map { ($0.id, $0.firstName) }, none: nil)
                }
                ChoiceRow("Discipline", selection: $start.discipline, options: Discipline.allCases.map { ($0.rawValue, "\($0.rawValue) · \($0.title)") }, none: "Pick one")
            }
            if dis?.measure == .seconds {
                FreeTimeRow(name: "Announced", seconds: $start.announced)
                FreeTimeRow(name: "Reached", seconds: $start.reached)
            } else {
                FieldGrid { NumberRow("Announced", value: $start.announced, unit: "m"); NumberRow("Reached", value: $start.reached, unit: "m") }
            }
            ChoiceRow("Judges card", selection: $start.card, options: DiveCore.Card.allCases.map { ($0.rawValue, $0.title) }, none: "Not said")
            VStack(alignment: .leading, spacing: 4) {
                Text("Penalties, as the judges wrote them").font(.footnote).foregroundStyle(Look.quiet)
                ForEach(start.penalties.keys.sorted(), id: \.self) { k in
                    HStack(spacing: 8) {
                        IconBadge(symbol: "exclamationmark.triangle.fill", tint: .orange, size: 30)
                        Text(k).font(.subheadline.weight(.medium))
                        Text("−" + Num.text(start.penalties[k] ?? 0)).font(.subheadline.weight(.semibold)).foregroundStyle(Tint.orange.color)
                        Spacer(minLength: 0)
                        Button("Remove") { start.penalties[k] = nil }.buttonStyle(SmallButtonStyle())
                    }
                }
                FieldGrid {
                    TextRow("Penalty", text: $penaltyName, prompt: "Early start …")
                    NumberRow("Penalty points", value: $penaltyPoints, unit: "points")
                }
                Button("Add the penalty") {
                    let n = penaltyName.trimmingCharacters(in: .whitespaces)
                    guard !n.isEmpty, penaltyPoints > 0 else { return }
                    start.penalties[n] = penaltyPoints; penaltyName = ""; penaltyPoints = 0
                }.buttonStyle(SmallButtonStyle())
            }
            HStack(spacing: 8) { Fact("Points", Num.text(byHand ? start.points : calc)); if !byHand { CalculatedMark() } }
            ToggleRow("Change the points by hand", isOn: $byHand)
            FieldGrid {
                if byHand { NumberRow("Points", value: $start.points) }
                IntRow("Placing", value: $start.place)
            }
            TextRow("Note", text: $start.note)
        }
        .freePanel(tint)
        .onAppear { byHand = !FreeRules.pointsAreCalculated(start) }
        .onChange(of: byHand) { _, on in if !on { start.points = AidaPoints.final(start) } }
        .onChange(of: calc) { _, v in if !byHand { start.points = v } }
        .onChange(of: start.reached) { _, _ in if !byHand { start.points = AidaPoints.final(start) } }
    }
}
