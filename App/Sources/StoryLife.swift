import SwiftUI
import DiveCore

// Sea life: every kind with its first sighting, how many dives it was seen on, and a photo.

struct LifeListScreen: View {
    @EnvironmentObject var store: Store
    @State private var search = ""
    @State private var sort: StoryRules.SpeciesSort = .firstSeen
    @State private var editing: Species?

    var body: some View {
        let rows = StoryRules.lifeList(store.data, search: search, sort: sort)
        let all = store.data.live(store.data.species)
        Page {
            Button { editing = Species() } label: { Label("Add a kind of sea life", systemImage: "plus") }
                .buttonStyle(MainButtonStyle())
                .keyboardShortcut("n", modifiers: [.command, .option])
                .accessibilityIdentifier("life.add")
            if all.isEmpty {
                EmptyInvite(symbol: "fish", title: "Start your life list: add a kind of sea life, then tick it on the dives where you saw it.")
            } else {
                TextRow("Search", text: $search, prompt: "Name, Latin name or group").accessibilityIdentifier("life.search")
                Picker("Sort by", selection: $sort) {
                    ForEach(StoryRules.SpeciesSort.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("life.sort")
                Text("\(Num.count(all.count, "kind", "kinds")) on the list").font(.footnote).foregroundStyle(Look.quiet)
            }
            if !all.isEmpty && rows.isEmpty { Text("Nothing matches.").font(.subheadline).foregroundStyle(Look.quiet) }
            if !rows.isEmpty { Card {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { i, r in
                        if i > 0 { Divider().overlay(Look.line) }
                        row(r)
                    }
                }
            } }
        }
        .sheet(item: $editing) { sp in SpeciesEditor(initial: sp, isNew: !store.data.species.contains { $0.id == sp.id }) }
    }

    private func row(_ r: StoryRules.SpeciesRow) -> some View {
        let sp = r.species
        return HStack(alignment: .top, spacing: 10) {
            if !sp.photoFileID.isEmpty { FileThumb(id: sp.photoFileID, side: 56) }
            else { Image(systemName: "fish").frame(width: 56, height: 56).background(Look.field, in: RoundedRectangle(cornerRadius: 8)).foregroundStyle(Look.quiet) }
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(verbatim: sp.name).font(.body)
                    Text(verbatim: r.seenOn == 0 ? "not seen on a dive yet" : "seen on \(StoryRules.diveWord(r.seenOn))").font(.subheadline).foregroundStyle(Look.quiet)
                }
                if !sp.latin.isEmpty { Text(verbatim: sp.latin).font(.footnote.italic()).foregroundStyle(Look.quiet) }
                if let d = r.first {
                    NavigationLink(value: Route.dive(d.id)) {
                        HStack(spacing: 4) {
                            Text("First seen").foregroundStyle(Look.quiet)
                            Text(verbatim: [Day.shown(d.day), store.data.placeName(d)].filter { !$0.isEmpty }.joined(separator: " · "))
                            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Look.quiet)
                        }
                        .font(.footnote).frame(minHeight: 32, alignment: .leading).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("First seen \(Day.shown(d.day)). Opens that dive.")
                }
            }
            Spacer(minLength: 4)
            Button("Change") { editing = sp }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("life.change.\(sp.id)")
        }
        .padding(.vertical, 4)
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
                TextRow("Name", text: $draft.name).accessibilityIdentifier("life.edit.name")
                TextRow("Latin name", text: $draft.latin)
                ChoiceRow("Group", selection: $draft.group, options: SpeciesEditor.groups.map { ($0, $0) })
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
                    Text("Dives that show it keep their note; Undo puts it back.").font(.footnote).foregroundStyle(Look.quiet)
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
