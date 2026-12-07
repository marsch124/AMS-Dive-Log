import SwiftUI
import DiveCore

// Trips the owner makes himself: name, days, place, people, notes, photos, and the dives of the trip.

struct TripsScreen: View {
    @EnvironmentObject var store: Store
    @State private var editing: Trip?

    var body: some View {
        let trips = store.data.live(store.data.trips).sorted { StoryRules.dayKey($0.startDay) > StoryRules.dayKey($1.startDay) }
        let me = store.me?.id ?? ""
        Page {
            Button { editing = Trip() } label: { Label("Add a trip", systemImage: "plus") }
                .buttonStyle(MainButtonStyle())
                .keyboardShortcut("n", modifiers: [.command, .option])
                .accessibilityIdentifier("trips.add")
            if trips.isEmpty {
                EmptyInvite(symbol: "airplane", title: "Make a trip: a name, the days, the place. Then add its dives.")
            }
            if !trips.isEmpty { Card {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(trips.enumerated()), id: \.element.id) { i, t in
                        if i > 0 { Divider().overlay(Look.line) }
                        let totals = StoryRules.tripTotals(t.id, diverID: me, in: store.data)
                        NavigationLink(value: Route.trip(t.id)) {
                            HStack(spacing: 8) {
                                if !t.coverFileID.isEmpty { FileThumb(id: t.coverFileID, side: 44) }
                                VStack(alignment: .leading, spacing: 1) {
                                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                                        Text(verbatim: t.name).font(.body)
                                        Text(verbatim: StoryRules.diveWord(totals.dives)).font(.subheadline).foregroundStyle(Look.quiet)
                                    }
                                    Text(verbatim: [storySpan(t.startDay, t.endDay), t.place, t.country].filter { !$0.isEmpty }.joined(separator: " · ")).font(.footnote).foregroundStyle(Look.quiet)
                                }
                                Spacer(minLength: 4)
                                Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Look.quiet)
                            }
                            .frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(t.name), \(StoryRules.diveWord(totals.dives))")
                        .accessibilityIdentifier("trips.row.\(t.id)")
                    }
                }
            } }
        }
        .sheet(item: $editing) { TripEditor(initial: $0, isNew: true) }
    }
}

// MARK: - The page of one trip

struct TripPage: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let tripID: String
    @State private var editing: Trip?

    var body: some View {
        if let t = store.data.trip(tripID) {
            content(t)
                .navigationTitle(t.name)
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItemGroup(placement: .primaryAction) {
                        Button("Change") { editing = t }.accessibilityIdentifier("trip.change")
                        Button("Remove") { remove(t) }.accessibilityIdentifier("trip.remove")
                    }
                }
                .sheet(item: $editing) { TripEditor(initial: $0, isNew: false) }
        } else {
            Page { EmptyInvite(symbol: "airplane", title: "This trip is not here any more.") }
        }
    }

    /// The trip goes with a tombstone; its dives stay in the logbook untouched, so Undo brings everything back.
    private func remove(_ t: Trip) {
        store.remove(t.id, in: \.trips, undoWord: "Trip")
        dismiss()
    }

    private func content(_ t: Trip) -> some View {
        let me = store.me?.id ?? ""
        let totals = StoryRules.tripTotals(t.id, diverID: me, in: store.data)
        let dives = StoryRules.dives(ofTrip: t.id, in: store.data)
        let divers = t.withIDs.compactMap { store.data.diver($0) }.map(\.name)
        let contacts = t.withIDs.compactMap { store.data.contact($0) }
        let centre = store.data.contact(t.centreID)
        return Page {
            if !t.coverFileID.isEmpty { StoryPicture(id: t.coverFileID, height: 200).clipShape(RoundedRectangle(cornerRadius: 12)) }
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: t.name).font(.title2.weight(.semibold))
                Flow(spacing: 12) {
                    if !storySpan(t.startDay, t.endDay).isEmpty { Fact("Days", storySpan(t.startDay, t.endDay)) }
                    if !t.place.isEmpty || !t.country.isEmpty { Fact("Place", [t.place, t.country].filter { !$0.isEmpty }.joined(separator: ", ")) }
                    if !t.boat.isEmpty { Fact("Boat", t.boat) }
                }
            }
            Card {
                Heading("The trip in numbers", symbol: "number")
                if totals.dives > 0 {
                    Flow(spacing: 14) {
                        Fact("Dives", Num.grouped(totals.dives))
                        if totals.deepest > 0 { Fact("Deepest", Num.text(totals.deepest) + " m") }
                        if totals.minutes > 0 { Fact("Total time", Num.minutes(totals.minutes)) }
                    }
                } else {
                    Text("No dive on this trip yet. Change the trip to add the dives between its days.").font(.subheadline).foregroundStyle(Look.quiet)
                }
            }
            .accessibilityIdentifier("trip.totals")
            if !divers.isEmpty || !contacts.isEmpty || centre != nil {
                Card {
                    Heading("People", symbol: "person.2")
                    if !divers.isEmpty { Fact("Divers", divers.joined(separator: ", ")) }
                    if let centre { StoryLinkRow(route: .contact(centre.id), title: centre.name, line: "Dive centre") }
                    ForEach(contacts) { c in StoryLinkRow(route: .contact(c.id), title: c.name, line: c.roles.compactMap { ContactRole(rawValue: $0)?.title }.joined(separator: ", ")) }
                }
            }
            if !t.text.isEmpty {
                Card {
                    Heading("Notes", symbol: "text.alignleft")
                    Text(verbatim: t.text).font(.body).textSelection(.enabled).frame(maxWidth: 680, alignment: .leading)
                }
            }
            if !dives.isEmpty { StoryDiveList(title: "Dives of the trip", symbol: "list.bullet", dives: dives, identifier: "trip.dives") }
            if !t.fileIDs.isEmpty {
                Card { Heading("Photos", symbol: "photo.on.rectangle"); FileStrip(title: "", ids: .constant(t.fileIDs), editable: false) }
            }
        }
    }
}

// MARK: - The editor

struct TripEditor: View {
    @EnvironmentObject var store: Store
    let isNew: Bool
    @State private var draft: Trip
    @State private var diveIDs: [String] = []
    @State private var originalDiveIDs: [String] = []
    @State private var loaded = false
    @State private var picking = false

    init(initial: Trip, isNew: Bool) { self.isNew = isNew; _draft = State(initialValue: initial) }

    var body: some View {
        let others = store.data.liveDivers.filter { $0.id != store.me?.id }
        let between = StoryRules.divesBetween(draft.startDay, draft.endDay, notOn: draft.id, in: store.data).filter { !diveIDs.contains($0.id) }
        FormSheet(title: isNew ? "New trip" : "Change trip", canSave: !draft.name.trimmingCharacters(in: .whitespaces).isEmpty, onSave: save) {
            Card {
                TextRow("Name", text: $draft.name).accessibilityIdentifier("trip.edit.name")
                DayRow("First day", day: $draft.startDay)
                DayRow("Last day", day: $draft.endDay)
                TextRow("Place", text: $draft.place)
                TextRow("Country", text: $draft.country)
                TextRow("Boat", text: $draft.boat)
                ChoiceRow("Dive centre", selection: $draft.centreID,
                          options: store.data.live(store.data.contacts).filter { $0.roles.contains(ContactRole.centre.rawValue) || $0.id == draft.centreID }
                              .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }.map { ($0.id, $0.name) }, none: "None")
            }
            Card {
                Heading("People", symbol: "person.2")
                if !others.isEmpty {
                    FieldBox(name: "Divers") {
                        Flow {
                            ForEach(others) { d in
                                Chip(title: d.name, on: draft.withIDs.contains(d.id)) {
                                    if let i = draft.withIDs.firstIndex(of: d.id) { draft.withIDs.remove(at: i) } else { draft.withIDs.append(d.id) }
                                }
                            }
                        }
                    }
                }
                ContactsRow(name: "Others", ids: Binding(
                    get: { draft.withIDs.filter { id in !store.data.liveDivers.contains { $0.id == id } } },
                    set: { new in draft.withIDs = draft.withIDs.filter { id in store.data.liveDivers.contains { $0.id == id } } + new }),
                            roles: [.buddy, .guide, .teacher, .student])
            }
            Card {
                Heading("Dives of the trip", symbol: "water.waves")
                Text("\(StoryRules.diveWord(diveIDs.count)) on this trip").font(.subheadline)
                if !between.isEmpty {
                    Button { diveIDs.append(contentsOf: between.map(\.id)) } label: { Label("Add the \(Num.count(between.count, "dive", "dives")) between these days", systemImage: "plus") }
                        .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("trip.edit.addRange")
                }
                Button { picking = true } label: { Label("Pick dives from the list", systemImage: "list.bullet") }
                    .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("trip.edit.pick")
            }
            Card {
                NoteRow("Notes", text: $draft.text, minHeight: 100)
            }
            Card {
                Heading("Cover photo", symbol: "photo")
                FileStrip(title: "", ids: storySingle($draft.coverFileID), day: draft.startDay)
                Heading("More photos", symbol: "photo.on.rectangle")
                FileStrip(title: "", ids: $draft.fileIDs, day: draft.startDay)
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            originalDiveIDs = StoryRules.dives(ofTrip: draft.id, in: store.data).map(\.id)
            diveIDs = originalDiveIDs
        }
        .sheet(isPresented: $picking) { StoryPickSheet(title: "Dives of the trip", items: storyDiveItems(store), selected: $diveIDs) }
    }

    private func save() {
        var t = draft
        t.name = t.name.trimmingCharacters(in: .whitespaces)
        store.put(t, in: \.trips)
        // The dives that joined the trip get its id; the ones taken off lose it. Nothing else on a dive changes.
        let now = Set(diveIDs), before = Set(originalDiveIDs)
        var changed: [Dive] = []
        for id in now.subtracting(before) { if var d = store.data.dive(id) { d.tripID = t.id; changed.append(d) } }
        for id in before.subtracting(now) { if var d = store.data.dive(id), d.tripID == t.id { d.tripID = ""; changed.append(d) } }
        store.putAll(changed, in: \.dives, action: "changed")
    }
}
