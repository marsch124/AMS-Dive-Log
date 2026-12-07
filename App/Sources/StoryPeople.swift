import SwiftUI
import DiveCore

// People: buddies, teachers, students, guides, dive centres, clubs, boats — grouped by role, each with a page.

/// What a person looks like in a list: a symbol and a colour from the ROLE (the first role they have).
enum PersonLook {
    static func look(_ r: ContactRole) -> (symbol: String, tint: Tint) {
        switch r {
        case .buddy: ("person.2.fill", .violet)
        case .teacher: ("graduationcap.fill", .magenta)
        case .student: ("person.3.fill", .coral)
        case .centre: ("building.2.fill", .periwinkle)
        case .club: ("flag.2.crossed.fill", .orange)
        case .boat: ("sailboat.fill", .sky)
        case .guide: ("figure.wave", .lime)
        }
    }
    static func tint(_ r: ContactRole) -> Tint { look(r).tint }
    static func of(_ c: Contact) -> (symbol: String, tint: Tint) {
        c.roles.compactMap { ContactRole(rawValue: $0) }.first.map(look) ?? ("person.fill", .silver)
    }
    static func initials(_ name: String) -> String {
        let letters = name.split(separator: " ").prefix(2).compactMap { $0.first }.map { String($0).uppercased() }.joined()
        return letters.isEmpty ? "?" : letters
    }
}

/// The large round badge of a person: their photo, else their initials; a place (centre, club, boat) shows its role symbol instead.
struct PersonBadge: View {
    let contact: Contact
    var size: CGFloat = 40
    var body: some View {
        let look = PersonLook.of(contact)
        let isPlace = contact.isPlace || contact.roles.compactMap { ContactRole(rawValue: $0) }.first?.isPlace == true
        Group {
            if !contact.photoFileID.isEmpty {
                FileThumb(id: contact.photoFileID, side: size).clipShape(Circle())
            } else if isPlace || contact.name.isEmpty {
                Image(systemName: look.symbol).font(.system(size: size * 0.46, weight: .semibold)).foregroundStyle(look.tint.ink)
                    .frame(width: size, height: size).background(look.tint.color, in: Circle())
            } else {
                Text(verbatim: PersonLook.initials(contact.name)).font(.system(size: size * 0.4, weight: .bold, design: .rounded)).foregroundStyle(look.tint.ink)
                    .frame(width: size, height: size).background(look.tint.color, in: Circle())
            }
        }
        .overlay(Circle().strokeBorder(look.tint.color, lineWidth: contact.photoFileID.isEmpty ? 0 : 2))
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// A role as a small full-colour tag.
struct RoleTag: View {
    let role: ContactRole
    var body: some View {
        let look = PersonLook.look(role)
        Label(role.title, systemImage: look.symbol).font(.caption.weight(.bold)).foregroundStyle(look.tint.ink)
            .padding(.horizontal, 7).frame(minHeight: 22)
            .background(look.tint.color, in: Capsule())
    }
}

struct PeopleScreen: View {
    @EnvironmentObject var store: Store
    @State private var search = ""
    @State private var editing: Contact?

    var body: some View {
        let contacts = store.data.live(store.data.contacts)
        let groups = StoryRules.peopleByRole(contacts, search: search)
        let counts = StoryRules.togetherCounts(store.data)
        Page {
            Button { editing = Contact() } label: { Label("Add a person", systemImage: "person.badge.plus") }
                .buttonStyle(MainButtonStyle())
                .keyboardShortcut("n", modifiers: [.command, .option])
                .accessibilityIdentifier("people.add")
            if contacts.isEmpty {
                EmptyInvite(symbol: "person.2.fill", title: "Add the people of your diving: buddies, teachers, guides, dive centres.")
            } else {
                TextRow("Search", text: $search, prompt: "Name, place or note").accessibilityIdentifier("people.search")
                if groups.isEmpty { Label("Nobody matches.", systemImage: "magnifyingglass").font(.subheadline).foregroundStyle(Tint.violet.color) }
            }
            ForEach(groups, id: \.title) { g in
                Card {
                    Heading(g.title, symbol: symbol(for: g.title))
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(g.people) { c in row(c, counts[c.id] ?? 0) }
                    }
                }
            }
        }
        .sheet(item: $editing) { ContactEditor(initial: $0, isNew: true) }
    }

    private func symbol(for title: String) -> String {
        switch ContactRole.allCases.first(where: { $0.plural == title }) {
        case .some(let r): PersonLook.look(r).symbol
        case .none: "person.fill"
        }
    }

    private func row(_ c: Contact, _ n: Int) -> some View {
        let look = PersonLook.of(c)
        let roles = c.roles.compactMap { ContactRole(rawValue: $0) }
        return NavigationLink(value: Route.contact(c.id)) {
            HStack(spacing: 8) {
                PersonBadge(contact: c, size: 40)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(verbatim: c.name).font(.body.weight(.semibold))
                        Text(verbatim: n == 0 ? "no dives yet" : "\(StoryRules.diveWord(n)) together").font(.subheadline.weight(n == 0 ? .regular : .bold)).foregroundStyle(n == 0 ? Look.quiet : look.tint.color)
                    }
                    if !roles.isEmpty || !c.place.isEmpty {
                        Flow(spacing: 4) {
                            ForEach(roles) { RoleTag(role: $0) }
                            if !c.place.isEmpty { Text(verbatim: c.place).font(.footnote).foregroundStyle(Look.quiet) }
                        }
                    }
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(look.tint.color)
            }
            .frame(minHeight: 40).contentShape(Rectangle())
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
            Page { EmptyInvite(symbol: "person.fill", title: "This person is not here any more.") }
        }
    }

    private func content(_ c: Contact) -> some View {
        let together = StoryRules.divesTogether(contactID: c.id, in: store.data)
        let facts = StoryRules.togetherFacts(contactID: c.id, in: store.data)
        let certs = StoryRules.certificates(signedBy: c.id, in: store.data)
        let trips = StoryRules.trips(with: c.id, in: store.data)
        let roles = c.roles.compactMap { ContactRole(rawValue: $0) }
        let look = PersonLook.of(c)
        return Page {
            // The name is already in the bar above: the page opens with the badge, the roles and the place.
            Card {
                HStack(alignment: .center, spacing: 8) {
                    PersonBadge(contact: c, size: c.photoFileID.isEmpty ? 56 : 88)
                    VStack(alignment: .leading, spacing: 4) {
                        if !roles.isEmpty { Flow(spacing: 4) { ForEach(roles) { RoleTag(role: $0) } } }
                        if !c.place.isEmpty { Label(c.place, systemImage: "mappin.and.ellipse").font(.subheadline.weight(.semibold)).foregroundStyle(look.tint.color) }
                    }
                }
            }
            if !c.phone.isEmpty || !c.email.isEmpty || !c.web.isEmpty {
                Card {
                    Heading("Reach", symbol: "phone")
                    FactGrid {
                        if !c.phone.isEmpty { Fact("Phone", c.phone) }
                        if !c.email.isEmpty { Fact("Email", c.email) }
                        if !c.web.isEmpty, URL(string: c.web.hasPrefix("http") ? c.web : "https://" + c.web) == nil { Fact("Web", c.web) }
                    }
                    if !c.web.isEmpty, let url = URL(string: c.web.hasPrefix("http") ? c.web : "https://" + c.web) {
                        HStack(spacing: 5) {
                            IconBadge(symbol: "link", tint: .sky, size: 32)
                            Link(c.web, destination: url).font(.subheadline.weight(.semibold))
                        }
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
                    FactGrid {
                        Fact("First dive", Day.shown(facts.first))
                        Fact("Last dive", Day.shown(facts.last))
                    }
                } else {
                    Label("No dive is linked to this person yet. Pick them as buddy, guide or dive centre on a dive.", systemImage: "water.waves").font(.subheadline).foregroundStyle(Tint.violet.color)
                }
            }
            .accessibilityIdentifier("contact.summary")
            if !together.isEmpty { StoryDiveList(title: "Dives together", symbol: "list.bullet", dives: together, identifier: "contact.dives") }
            if !certs.isEmpty {
                Card {
                    Heading("Certificates they signed", symbol: "person.text.rectangle")
                    ForEach(certs) { cert in
                        StoryLinkRow(route: .certificate(cert.id), title: cert.title.isEmpty ? (PaperKind(rawValue: cert.kind)?.title ?? "Certificate") : cert.title,
                                     line: [cert.agency, Day.shown(cert.issueDay), store.name(of: cert.diverID)].filter { !$0.isEmpty }.joined(separator: " · "), symbol: "person.text.rectangle.fill", tint: .lime)
                    }
                }
            }
            if !trips.isEmpty {
                Card {
                    Heading("Trips together", symbol: "airplane")
                    ForEach(trips) { t in StoryLinkRow(route: .trip(t.id), title: t.name, line: storySpan(t.startDay, t.endDay), symbol: "airplane", tint: .sky) }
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
                Heading("Who", symbol: "person.fill")
                TextRow("Name", text: $draft.name).accessibilityIdentifier("contact.edit.name")
                FieldBox(name: "Roles") {
                    Flow {
                        ForEach(ContactRole.allCases) { r in
                            Chip(title: r.title, symbol: PersonLook.look(r).symbol, on: draft.roles.contains(r.rawValue)) {
                                if let i = draft.roles.firstIndex(of: r.rawValue) { draft.roles.remove(at: i) } else { draft.roles.append(r.rawValue) }
                            }
                            .part(PersonLook.tint(r))
                        }
                    }
                }
                TextRow("Place", text: $draft.place)
            }
            Card {
                Heading("Reach", symbol: "phone")
                FieldGrid(minimum: 220) {
                    TextRow("Phone", text: $draft.phone)
                    TextRow("Email", text: $draft.email)
                    TextRow("Web", text: $draft.web)
                }
            }
            Card {
                Heading("Notes", symbol: "text.alignleft")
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
