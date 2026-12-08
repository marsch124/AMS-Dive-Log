import SwiftUI
import DiveCore

// Item 18: sea life tagged on a photo. The photo's menu has "Sea life"; the life list then shows his own picture.

/// A button for the viewer's bar: "Sea life" (with the number tagged). Only on photos.
struct Story010SeaLifeButton: View {
    @EnvironmentObject var store: Store
    let fileID: String
    @State private var open = false

    var body: some View {
        if let f = store.data.file(fileID), f.kind == "photo", !DiveMedia.isVideo(f) {
            Button { open = true } label: { Label(f.speciesIDs.isEmpty ? "Sea life" : "Sea life (\(f.speciesIDs.count))", systemImage: "fish") }
                .accessibilityIdentifier("photo.seaLife")
                .sheet(isPresented: $open) { Story010SeaLifeSheet(fileID: fileID) }
        }
    }
}

/// "Sea life on this photo": pick from the life list or add a new name. Save tags the photo, and puts each new kind
/// on the dive(s) the photo belongs to, saying so in a toast. Cancel changes nothing.
struct Story010SeaLifeSheet: View {
    @EnvironmentObject var store: Store
    @State private var chosen: Set<String> = []
    @State private var newNames: [String] = []
    @State private var typed = ""
    @State private var search = ""
    @State private var loaded = false
    let fileID: String

    var body: some View {
        let all = store.data.live(store.data.species).sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        let shown = search.isEmpty ? all : all.filter { $0.name.localizedCaseInsensitiveContains(search) || $0.latin.localizedCaseInsensitiveContains(search) }
        FormSheet(title: "Sea life on this photo", canSave: true, onSave: save) {
            Card {
                Heading("Sea life on this photo", symbol: "fish")
                Text("Tick what you see. The kinds are added to the dive's sea life too.").font(.footnote).foregroundStyle(Look.quiet)
                if all.count > 12 { TextRow("Search", text: $search, prompt: "Name or Latin name") }
                Flow(spacing: 6) {
                    ForEach(shown) { s in
                        Chip(title: s.name, symbol: LifeLook.of(s.group).symbol, on: chosen.contains(s.id)) {
                            if chosen.contains(s.id) { chosen.remove(s.id) } else { chosen.insert(s.id) }
                        }
                    }
                    ForEach(newNames, id: \.self) { n in
                        Chip(title: n + " (new)", symbol: "plus", on: true) { newNames.removeAll { $0 == n } }
                    }
                }
                if all.isEmpty && newNames.isEmpty { Text("Your life list is empty: type a name below to add the first kind.").font(.footnote).foregroundStyle(Look.quiet) }
            }
            Card {
                Heading("Add a new kind", symbol: "plus.circle")
                TextRow("Name", text: $typed, prompt: "For example Manta ray").accessibilityIdentifier("photo.seaLife.new")
                Button { addTyped() } label: { Label("Add to this photo", systemImage: "plus") }
                    .buttonStyle(SmallButtonStyle()).disabled(typed.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .onAppear { if !loaded { chosen = Set(store.data.file(fileID)?.speciesIDs ?? []); loaded = true } }
        .accessibilityIdentifier("photo.seaLife.sheet")
    }

    private func addTyped() {
        let n = typed.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { return }
        // A name already on the list is just ticked, never doubled.
        if let s = store.data.live(store.data.species).first(where: { $0.name.caseInsensitiveCompare(n) == .orderedSame }) { chosen.insert(s.id) }
        else if !newNames.contains(where: { $0.caseInsensitiveCompare(n) == .orderedSame }) { newNames.append(n) }
        typed = ""
    }

    private func save() {
        guard var f = store.data.file(fileID) else { return }
        let before = Set(f.speciesIDs)
        var ids = f.speciesIDs.filter { chosen.contains($0) }
        for id in chosen where !ids.contains(id) { ids.append(id) }
        for n in newNames {
            var sp = Species(); sp.name = n
            store.put(sp, in: \.species)
            ids.append(sp.id)
        }
        f.speciesIDs = ids
        store.put(f, in: \.files, action: "sea life on photo")
        // Added kinds go on the dive too (nothing asked), so the life list counts the dive.
        let added = ids.filter { !before.contains($0) }
        guard !added.isEmpty else { return }
        var names: [String] = []
        for var d in Story010.dives(holding: fileID, in: store.data) {
            let missing = added.filter { !d.speciesIDs.contains($0) }
            guard !missing.isEmpty else { continue }
            d.speciesIDs += missing
            store.put(d, in: \.dives, action: "sea life from photo")
            names += missing.compactMap { store.data.speciesItem($0)?.name }
        }
        if !names.isEmpty {
            let unique = names.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
            store.showToast("Added to the dive's sea life: " + unique.joined(separator: ", ") + ".")
        }
    }
}

/// "Photos of it": every photo tagged with this kind, small, in a row; tap one to see it big.
struct Story010LifePhotosRow: View {
    let ids: [String]
    let tint: Tint
    @State private var viewing: ViewedFile?
    var body: some View {
        if !ids.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: "Photos of it · \(ids.count)").font(.footnote.weight(.bold)).foregroundStyle(tint.color)
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 4) {
                        ForEach(ids, id: \.self) { id in
                            Button { viewing = ViewedFile(id: id) } label: { FileThumb(id: id, side: 44) }.buttonStyle(.plain)
                                .accessibilityLabel("Photo of it. Opens it big.")
                        }
                    }
                }
            }
            .accessibilityIdentifier("life.photos")
            .sheet(item: $viewing) { FileViewer(id: $0.id) }
        }
    }
}
