import SwiftUI
import DiveCore

// Sea life: every kind with its first sighting, how many dives it was seen on, and a photo.

/// A kind's group as a symbol and a colour: fish orange, rays and sharks royal, reptiles green, mammals amber, invertebrates magenta, corals and plants lime.
enum LifeLook {
    static func of(_ group: String) -> (symbol: String, tint: Tint) {
        let g = group.lowercased()
        if g.contains("ray") || g.contains("shark") { return ("fish.fill", .royal) }
        if g.contains("reptile") || g.contains("turtle") { return ("tortoise.fill", .green) }
        if g.contains("mammal") { return ("pawprint.fill", .amber) }
        if g.contains("invertebrate") { return ("circle.hexagongrid.fill", .magenta) }
        if g.contains("coral") || g.contains("plant") { return ("leaf.fill", .lime) }
        if g.contains("fish") { return ("fish.fill", .orange) }
        return ("water.waves", .coral)
    }
}

struct LifeListScreen: View {
    @EnvironmentObject var store: Store
    @State private var search = ""
    @State private var sort: StoryRules.SpeciesSort = .firstSeen
    @State private var editing: Species?

    var body: some View {
        let rows = StoryRules.lifeList(store.data, search: search, sort: sort)
        let all = store.data.live(store.data.species)
        let tagged = Story010.taggedMap(store.data)   // 0.10: photos tagged with each kind
        Page {
            Button { editing = Species() } label: { Label("Add a kind of sea life", systemImage: "plus.circle.fill") }
                .buttonStyle(MainButtonStyle())
                .keyboardShortcut("n", modifiers: [.command, .option])
                .accessibilityIdentifier("life.add")
            if all.isEmpty {
                EmptyInvite(symbol: "fish.fill", title: "Start your life list: add a kind of sea life, then tick it on the dives where you saw it.")
            } else {
                TextRow("Search", text: $search, prompt: "Name, Latin name or group").accessibilityIdentifier("life.search")
                Flow(spacing: 6) {
                    ForEach(StoryRules.SpeciesSort.allCases) { o in Chip(title: o.title, symbol: "arrow.up.arrow.down", on: sort == o) { sort = o } }
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("life.sort")
                Label("\(Num.count(all.count, "kind", "kinds")) on the list", systemImage: "fish.fill").font(.footnote.weight(.bold)).foregroundStyle(Tint.coral.color)
            }
            if !all.isEmpty && rows.isEmpty { Label("Nothing matches.", systemImage: "magnifyingglass").font(.subheadline).foregroundStyle(Tint.coral.color) }
            if !rows.isEmpty { Card {
                LazyVStack(alignment: .leading, spacing: 4) {
                    ForEach(rows) { r in row(r, tagged: tagged[r.species.id] ?? []) }
                }
            } }
        }
        .sheet(item: $editing) { sp in SpeciesEditor(initial: sp, isNew: !store.data.species.contains { $0.id == sp.id }) }
    }

    private func row(_ r: StoryRules.SpeciesRow, tagged: [String]) -> some View {
        let sp = r.species
        let look = LifeLook.of(sp.group)
        return HStack(alignment: .top, spacing: 8) {
            if !sp.photoFileID.isEmpty { FileThumb(id: sp.photoFileID, side: 48).clipShape(RoundedRectangle(cornerRadius: 12)).overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(look.tint.color, lineWidth: 2)) }
            else if let own = tagged.first { FileThumb(id: own, side: 48).clipShape(RoundedRectangle(cornerRadius: 12)).overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(look.tint.color, lineWidth: 2)).accessibilityIdentifier("life.ownPhoto") }
            else { IconBadge(symbol: look.symbol, tint: look.tint, size: 48) }
            VStack(alignment: .leading, spacing: 2) {
                // The figure stands right beside the name; Change sits under the facts so nothing wraps tightly.
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(verbatim: sp.name).font(.body.weight(.semibold))
                    Text(verbatim: r.seenOn == 0 ? "not seen on a dive yet" : "seen on \(StoryRules.diveWord(r.seenOn))").font(.subheadline.weight(r.seenOn == 0 ? .regular : .bold)).foregroundStyle(r.seenOn == 0 ? Look.quiet : look.tint.color)
                }
                if !sp.latin.isEmpty { Text(verbatim: sp.latin).font(.footnote.italic()).foregroundStyle(Look.quiet) }
                Flow(spacing: 8) {
                    if !sp.group.isEmpty {
                        Text(verbatim: sp.group).font(.caption.weight(.bold)).foregroundStyle(look.tint.ink)
                            .padding(.horizontal, 7).frame(minHeight: 22).background(look.tint.color, in: Capsule())
                    }
                    if let d = r.first {
                        NavigationLink(value: Route.dive(d.id)) {
                            HStack(spacing: 4) {
                                Text("First seen").foregroundStyle(look.tint.color)
                                Text(verbatim: [Day.shown(d.day), store.data.placeName(d)].filter { !$0.isEmpty }.joined(separator: " · "))
                                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(look.tint.color)
                            }
                            .font(.footnote).frame(minHeight: 32, alignment: .leading).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("First seen \(Day.shown(d.day)). Opens that dive.")
                    }
                }
                Story010LifePhotosRow(ids: tagged, tint: look.tint)
            }
            Spacer(minLength: 0)
            Button { editing = sp } label: { Label("Change", systemImage: "pencil") }
                .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("life.change.\(sp.id)")
        }
        .accessibilityIdentifier("life.row.\(sp.id)")
    }
}

// MARK: - The editor

struct SpeciesEditor: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let isNew: Bool
    @State private var draft: Species

    init(initial: Species, isNew: Bool) { self.isNew = isNew; _draft = State(initialValue: initial) }

    private static let groups = ["Fish", "Rays and sharks", "Reptiles", "Mammals", "Invertebrates", "Corals and plants", "Other"]

    var body: some View {
        FormSheet(title: isNew ? "New sea life" : "Change sea life", canSave: !draft.name.trimmingCharacters(in: .whitespaces).isEmpty, onSave: save) {
            Card {
                Heading("Sea life", symbol: "fish")
                TextRow("Name", text: $draft.name).accessibilityIdentifier("life.edit.name")
                FieldGrid(minimum: 220) {
                    TextRow("Latin name", text: $draft.latin)
                    ChoiceRow("Kind of sea life", selection: $draft.group, options: SpeciesEditor.groups.map { ($0, $0) })
                }
                NoteRow("Notes", text: $draft.note)
            }
            Card {
                Heading("Photo", symbol: "photo")
                FileStrip(title: "", ids: storySingle($draft.photoFileID))
            }
            if !isNew {
                Card {
                    Button("Remove from the life list") {
                        store.remove(draft.id, in: \.species, undoWord: "Sea life")
                        dismiss()
                    }
                    .buttonStyle(SmallButtonStyle())
                    Label("Dives that show it keep their note; Undo puts it back.", systemImage: "arrow.uturn.backward.circle.fill").font(.footnote).foregroundStyle(Tint.coral.color)
                }
            }
        }
    }

    private func save() {
        var s = draft
        s.name = s.name.trimmingCharacters(in: .whitespaces)
        store.put(s, in: \.species)
    }
}
