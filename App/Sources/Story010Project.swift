import SwiftUI
import DiveCore

// Items 22, 24, 25 on a project highlight: Timeline, Survey, Team. (Item 23, the booklet, is in Story010Booklet.swift.)

/// The three cards of a project highlight, one after the other. Shown only on project highlights.
struct Story010ProjectCards: View {
    @EnvironmentObject var store: Store
    let highlight: Highlight

    var body: some View {
        if Story010.isProject(highlight) {
            Group {
                Story010TimelineCard(highlight: highlight)
                Story010SurveyCard(highlightID: highlight.id)
                Story010TeamCard(highlightID: highlight.id)
            }
        }
    }
}

// MARK: - Timeline (22)

private struct Story010TimelineCard: View {
    @EnvironmentObject var store: Store
    let highlight: Highlight
    @State private var viewing: ViewedFile?

    private func look(_ k: Story010.TimelineItem.Kind) -> (symbol: String, tint: Tint) {
        switch k {
        case .journal: ("text.book.closed.fill", .coral)
        case .dive: ("water.waves", .royal)
        case .map: ("map.fill", .sky)
        case .book: ("book.fill", .paper)
        }
    }

    var body: some View {
        let items = Story010.timeline(highlight, in: store.data)
        if !items.isEmpty {
            Card {
                Heading("Timeline", symbol: "calendar.day.timeline.left")
                Text("Journal entries, dives, maps and books on one line, oldest first.").font(.footnote).foregroundStyle(Look.quiet)
                LazyVStack(alignment: .leading, spacing: 3) {
                    ForEach(items) { it in row(it) }
                }
            }
            .accessibilityIdentifier("highlight.timeline")
            .sheet(item: $viewing) { FileViewer(id: $0.id) }
        }
    }

    @ViewBuilder private func row(_ it: Story010.TimelineItem) -> some View {
        let l = look(it.kind)
        let content = HStack(alignment: .top, spacing: 8) {
            IconBadge(symbol: l.symbol, tint: l.tint, size: 34)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text(verbatim: it.day.isEmpty ? "Day not said" : Day.shown(it.day)).font(.subheadline.weight(.semibold)).foregroundStyle(l.tint.color)
                    Text(verbatim: it.line).font(.caption.weight(.bold)).foregroundStyle(l.tint.color)
                }
                Text(verbatim: it.title).font(.body).lineLimit(it.kind == .journal ? 3 : 1).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(minHeight: 40, alignment: .top).contentShape(Rectangle())
        switch it.kind {
        case .dive: NavigationLink(value: Route.dive(it.id)) { content }.buttonStyle(.plain).accessibilityLabel("\(it.line), \(it.title). Opens the dive.")
        case .map, .book: Button { viewing = ViewedFile(id: it.id) } label: { content }.buttonStyle(.plain).accessibilityLabel("\(it.line), \(it.title). Opens it big.")
        case .journal: content
        }
    }
}

// MARK: - Survey (24)

private struct Story010SurveyCard: View {
    @EnvironmentObject var store: Store
    let highlightID: String
    @State private var editing = false

    var body: some View {
        let st = store.data.highlights.first { $0.id == highlightID }?.survey ?? []
        Card {
            Heading("Survey", symbol: "point.topleft.down.to.point.bottomright.curvepath")
            if st.isEmpty {
                Text("The stations of a cave survey: depth, distance and compass from station to station.").font(.footnote).foregroundStyle(Look.quiet)
            } else {
                FactGrid {
                    Fact("Total penetration", Num.text(Story010.totalPenetration(st)) + " m")
                    Fact("Deepest", Num.text(Story010.deepest(st)) + " m")
                    Fact("Stations", Num.grouped(st.count))
                }
                let run = Story010.running(st)
                Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 3) {
                    GridRow {
                        ForEach(["Station", "Depth", "Distance", "Compass", "Total"], id: \.self) { Text($0).font(.caption.weight(.bold)).foregroundStyle(Look.quiet) }
                    }
                    ForEach(Array(st.enumerated()), id: \.element.id) { i, s in
                        GridRow {
                            Text(verbatim: s.name.isEmpty ? "–" : s.name).font(.subheadline.weight(.semibold))
                            Text(verbatim: Num.text(s.depth) + " m").font(.subheadline)
                            Text(verbatim: Num.text(s.distance) + " m").font(.subheadline)
                            Text(verbatim: String(format: "%.0f°", s.compass)).font(.subheadline)
                            Text(verbatim: Num.text(run[i]) + " m").font(.subheadline.weight(.semibold)).foregroundStyle(Tint.orange.color)
                        }
                    }
                }
                Text("Distance is from the station before; Total adds the distances up.").font(.footnote).foregroundStyle(Look.quiet)
            }
            Button { editing = true } label: { Label(st.isEmpty ? "Add the survey" : "Change the survey", systemImage: st.isEmpty ? "plus.circle.fill" : "pencil") }
                .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("highlight.survey.change")
        }
        .part(.orange)
        .accessibilityIdentifier("highlight.survey")
        .sheet(isPresented: $editing) { Story010SurveyEditor(highlightID: highlightID) }
    }
}

private struct Story010SurveyEditor: View {
    @EnvironmentObject var store: Store
    let highlightID: String
    @State private var stations: [SurveyStation] = []
    @State private var loaded = false

    var body: some View {
        FormSheet(title: "Survey", onSave: save) {
            Card {
                Heading("Stations", symbol: "point.topleft.down.to.point.bottomright.curvepath")
                Text("Total penetration \(Num.text(Story010.totalPenetration(stations))) m · deepest \(Num.text(Story010.deepest(stations))) m").font(.footnote.weight(.bold)).foregroundStyle(Tint.orange.color)
                KitEditableList(items: $stations, addWord: "Add a station", make: { var s = SurveyStation(); s.name = Story010.nextStationName(stations); return s }) { $s in
                    VStack(alignment: .leading, spacing: 4) {
                        TextRow("Station", text: $s.name)
                        FieldGrid(minimum: 130) {
                            NumberRow("Depth", value: $s.depth, unit: "m")
                            NumberRow("Distance from the station before", value: $s.distance, unit: "m")
                            NumberRow("Compass", value: $s.compass, unit: "°")
                        }
                        TextRow("Note", text: $s.note)
                    }
                }
            }
            .part(.orange)
        }
        .part(.orange)
        .accessibilityIdentifier("highlight.survey.editor")
        .onAppear { if !loaded { stations = store.data.highlights.first { $0.id == highlightID }?.survey ?? []; loaded = true } }
    }

    private func save() {
        guard var h = store.data.highlights.first(where: { $0.id == highlightID }) else { return }
        h.survey = stations.map { var s = $0; s.name = s.name.trimmingCharacters(in: .whitespaces); s.compass = (s.compass.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360); s.distance = max(0, s.distance); return s }
        store.put(h, in: \.highlights, action: "survey")
    }
}

// MARK: - Team (25)

private struct Story010TeamCard: View {
    @EnvironmentObject var store: Store
    let highlightID: String
    @State private var editing = false

    var body: some View {
        let team = store.data.highlights.first { $0.id == highlightID }?.team ?? []
        Card {
            Heading("Team", symbol: "person.3.fill")
            if team.isEmpty {
                Text("Who was on the project, and what each one did.").font(.footnote).foregroundStyle(Look.quiet)
            }
            ForEach(team) { m in
                if let c = store.data.contact(m.contactID) {
                    StoryLinkRow(route: .contact(c.id), title: c.name, line: m.role.isEmpty ? "Role not said" : m.role, symbol: PersonLook.of(c).symbol, tint: PersonLook.of(c).tint)
                } else {
                    HStack(spacing: 8) {
                        IconBadge(symbol: "person.fill", tint: .violet, size: 36)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(verbatim: m.name.isEmpty ? "Name not said" : m.name).font(.body.weight(.semibold))
                            Text(verbatim: m.role.isEmpty ? "Role not said" : m.role).font(.footnote).foregroundStyle(Look.quiet)
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: 40)
                }
            }
            Button { editing = true } label: { Label(team.isEmpty ? "Add the team" : "Change the team", systemImage: team.isEmpty ? "plus.circle.fill" : "pencil") }
                .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("highlight.team.change")
        }
        .part(.violet)
        .accessibilityIdentifier("highlight.team")
        .sheet(isPresented: $editing) { Story010TeamEditor(highlightID: highlightID) }
    }
}

private struct Story010TeamEditor: View {
    @EnvironmentObject var store: Store
    let highlightID: String
    @State private var team: [TeamMember] = []
    @State private var loaded = false

    var body: some View {
        let contacts = store.data.live(store.data.contacts).sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        FormSheet(title: "Team", onSave: save) {
            Card {
                Heading("Team", symbol: "person.3.fill")
                KitEditableList(items: $team, addWord: "Add a person", make: { TeamMember() }) { $m in
                    VStack(alignment: .leading, spacing: 4) {
                        ChoiceRow("Person from People", selection: $m.contactID, options: contacts.map { ($0.id, $0.name) }, none: "Someone not in People", details: DivePicks.peopleTwins(contacts))
                        if m.contactID.isEmpty { TextRow("Name", text: $m.name) }
                        FieldBox(name: "Role") {
                            Flow(spacing: 6) {
                                ForEach(Story010.teamRoles, id: \.self) { r in Chip(title: r, on: m.role == r) { m.role = m.role == r ? "" : r } }
                            }
                        }
                        TextRow("Or write another role", text: $m.role)
                    }
                }
            }
            .part(.violet)
        }
        .part(.violet)
        .accessibilityIdentifier("highlight.team.editor")
        .onAppear { if !loaded { team = store.data.highlights.first { $0.id == highlightID }?.team ?? []; loaded = true } }
    }

    private func save() {
        guard var h = store.data.highlights.first(where: { $0.id == highlightID }) else { return }
        // A line with neither a person nor a name says nothing: it is left out.
        h.team = team.filter { !$0.contactID.isEmpty || !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
            .map { var m = $0; m.name = m.contactID.isEmpty ? m.name.trimmingCharacters(in: .whitespaces) : ""; m.role = m.role.trimmingCharacters(in: .whitespaces); return m }
        store.put(h, in: \.highlights, action: "team")
    }
}
