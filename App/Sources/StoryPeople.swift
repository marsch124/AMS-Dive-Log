import SwiftUI
import DiveCore

// People: buddies, teachers, students, guides, dive centres, clubs, boats — grouped by role, each with a page.

struct PeopleScreen: View {
    @EnvironmentObject var store: Store
    @State private var search = ""
    @State private var editing: Contact?

    var body: some View {
        let contacts = store.data.live(store.data.contacts)
        let groups = StoryRules.peopleByRole(contacts, search: search)
        let counts = StoryRules.togetherCounts(store.data)
        Page {
            Button { editing = Contact() } label: { Label("Add a person", systemImage: "plus") }
                .buttonStyle(MainButtonStyle())
                .keyboardShortcut("n", modifiers: [.command, .option])
                .accessibilityIdentifier("people.add")
            if contacts.isEmpty {
                EmptyInvite(symbol: "person.2", title: "Add the people of your diving: buddies, teachers, guides, dive centres.")
            } else {
                TextRow("Search", text: $search, prompt: "Name, place or note").accessibilityIdentifier("people.search")
                if groups.isEmpty { Text("Nobody matches.").font(.subheadline).foregroundStyle(Look.quiet) }
            }
            ForEach(groups, id: \.title) { g in
                Heading(g.title, symbol: symbol(for: g.title))
                Card {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(g.people.enumerated()), id: \.element.id) { i, c in
                            if i > 0 { Divider().overlay(Look.line) }
                            row(c, counts[c.id] ?? 0)
                        }
                    }
                }
            }
        }
        .sheet(item: $editing) { ContactEditor(initial: $0, isNew: true) }
    }

    private func symbol(for title: String) -> String {
        switch ContactRole.allCases.first(where: { $0.plural == title }) {
        case .some(let r): r.isPlace ? "building.2" : "person.2"
        case .none: "person"
        }
    }

    private func row(_ c: Contact, _ n: Int) -> some View {
        NavigationLink(value: Route.contact(c.id)) {
            HStack(spacing: 8) {
                if !c.photoFileID.isEmpty { FileThumb(id: c.photoFileID, side: 36) }
                VStack(alignment: .leading, spacing: 1) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(verbatim: c.name).font(.body)
                        Text(verbatim: n == 0 ? "no dives yet" : "\(StoryRules.diveWord(n)) together").font(.subheadline).foregroundStyle(Look.quiet)
                    }
                    if !c.place.isEmpty { Text(verbatim: c.place).font(.footnote).foregroundStyle(Look.quiet) }
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Look.quiet)
            }
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(c.name), \(Num.count(n, "dive", "dives")) together")
        .accessibilityIdentifier("people.row.\(c.id)")
    }
}

// MARK: - The page of one person

struct ContactPage: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let contactID: String
    @State private var editing: Contact?

    var body: some View {
        if let c = store.data.contact(contactID) {
            content(c)
                .navigationTitle(c.name)
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItemGroup(placement: .primaryAction) {
                        Button("Change") { editing = c }.accessibilityIdentifier("contact.change")
                        Button("Remove") { store.remove(c.id, in: \.contacts, undoWord: "Person"); dismiss() }.accessibilityIdentifier("contact.remove")
                    }
                }
                .sheet(item: $editing) { ContactEditor(initial: $0, isNew: false) }
        } else {
            Page { EmptyInvite(symbol: "person", title: "This person is not here any more.") }
        }
    }

    private func content(_ c: Contact) -> some View {
        let together = StoryRules.divesTogether(contactID: c.id, in: store.data)
        let facts = StoryRules.togetherFacts(contactID: c.id, in: store.data)
        let certs = StoryRules.certificates(signedBy: c.id, in: store.data)
        let trips = StoryRules.trips(with: c.id, in: store.data)
        let roles = c.roles.compactMap { ContactRole(rawValue: $0)?.title }
        return Page {
            HStack(alignment: .top, spacing: 12) {
                if !c.photoFileID.isEmpty { FileThumb(id: c.photoFileID, side: 96) }
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: c.name).font(.title2.weight(.semibold))
                    if !roles.isEmpty { Text(verbatim: roles.joined(separator: " · ")).font(.subheadline).foregroundStyle(Look.quiet) }
                    if !c.place.isEmpty { Text(verbatim: c.place).font(.subheadline).foregroundStyle(Look.quiet) }
                }
            }
            if !c.phone.isEmpty || !c.email.isEmpty || !c.web.isEmpty {
                Card {
                    Heading("Reach", symbol: "phone")
                    if !c.phone.isEmpty { Fact("Phone", c.phone) }
                    if !c.email.isEmpty { Fact("Email", c.email) }
                    if !c.web.isEmpty {
                        if let url = URL(string: c.web.hasPrefix("http") ? c.web : "https://" + c.web) { Link(c.web, destination: url).font(.subheadline) } else { Fact("Web", c.web) }
                    }
                }
            }
            if !c.note.isEmpty {
                Card {
                    Heading("Notes", symbol: "text.alignleft")
                    Text(verbatim: c.note).font(.body).textSelection(.enabled).frame(maxWidth: 680, alignment: .leading)
                }
            }
            Card {
                Heading("\(StoryRules.diveWord(facts.count)) together", symbol: "water.waves")
                if facts.count > 0 {
                    Flow(spacing: 14) {
                        Fact("First", Day.shown(facts.first))
                        Fact("Last", Day.shown(facts.last))
                    }
                } else {
                    Text("No dive is linked to this person yet. Pick them as buddy, guide or dive centre on a dive.").font(.subheadline).foregroundStyle(Look.quiet)
                }
            }
            .accessibilityIdentifier("contact.summary")
            if !together.isEmpty { StoryDiveList(title: "Dives together", symbol: "list.bullet", dives: together, identifier: "contact.dives") }
            if !certs.isEmpty {
                Card {
                    Heading("Certificates they signed", symbol: "person.text.rectangle")
                    ForEach(certs) { cert in
                        StoryLinkRow(route: .certificate(cert.id), title: cert.title.isEmpty ? (PaperKind(rawValue: cert.kind)?.title ?? "Certificate") : cert.title,
                                     line: [cert.agency, Day.shown(cert.issueDay), store.name(of: cert.diverID)].filter { !$0.isEmpty }.joined(separator: " · "))
                    }
                }
            }
            if !trips.isEmpty {
                Card {
                    Heading("Trips together", symbol: "airplane")
                    ForEach(trips) { t in StoryLinkRow(route: .trip(t.id), title: t.name, line: storySpan(t.startDay, t.endDay)) }
                }
            }
            if !c.fileIDs.isEmpty {
                Card { Heading("Photos and papers", symbol: "photo.on.rectangle"); FileStrip(title: "", ids: .constant(c.fileIDs), editable: false) }
            }
        }
    }
}

// MARK: - The editor

struct ContactEditor: View {
    @EnvironmentObject var store: Store
    let isNew: Bool
    @State private var draft: Contact

    init(initial: Contact, isNew: Bool) { self.isNew = isNew; _draft = State(initialValue: initial) }

    var body: some View {
        FormSheet(title: isNew ? "New person" : "Change person", canSave: !draft.name.trimmingCharacters(in: .whitespaces).isEmpty, onSave: save) {
            Card {
                TextRow("Name", text: $draft.name).accessibilityIdentifier("contact.edit.name")
                FieldBox(name: "Roles") {
                    Flow {
                        ForEach(ContactRole.allCases) { r in
                            Chip(title: r.title, on: draft.roles.contains(r.rawValue)) {
                                if let i = draft.roles.firstIndex(of: r.rawValue) { draft.roles.remove(at: i) } else { draft.roles.append(r.rawValue) }
                            }
                        }
                    }
                }
                TextRow("Place", text: $draft.place)
                TextRow("Phone", text: $draft.phone)
                TextRow("Email", text: $draft.email)
                TextRow("Web", text: $draft.web)
                NoteRow("Notes", text: $draft.note)
            }
            Card {
                Heading("Photo", symbol: "person.crop.square")
                FileStrip(title: "", ids: storySingle($draft.photoFileID))
            }
            Card {
                Heading("More photos and papers", symbol: "photo.on.rectangle")
                FileStrip(title: "", ids: $draft.fileIDs)
            }
        }
    }

    private func save() {
        var c = draft
        c.name = c.name.trimmingCharacters(in: .whitespaces)
        c.isPlace = c.roles.contains { ContactRole(rawValue: $0)?.isPlace == true }
        store.put(c, in: \.contacts)
    }
}
