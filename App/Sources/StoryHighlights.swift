import SwiftUI
import AVKit
import DiveCore

// Highlights: story pages as large cards, and the dives with a star that join them by themselves.

struct HighlightsScreen: View {
    @EnvironmentObject var store: Store
    @State private var editing: Highlight?

    var body: some View {
        let entries = StoryRules.highlightList(store.data)
        let stories: [Highlight] = entries.compactMap { if case .story(let h) = $0 { h } else { nil } }
        let stars: [(StarReason, Dive)] = entries.compactMap { if case .star(let r, let d) = $0 { (r, d) } else { nil } }
        Page {
            Button { addNew() } label: { Label("Add a highlight", systemImage: "plus") }
                .buttonStyle(MainButtonStyle())
                .keyboardShortcut("n", modifiers: [.command, .option])
                .accessibilityIdentifier("highlights.add")
            if stories.isEmpty && stars.isEmpty {
                EmptyInvite(symbol: "star", title: "Keep the stories of your diving here: a project, a book, a record, a first.")
            }
            if !stories.isEmpty {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 10)], spacing: 10) {
                    ForEach(stories) { h in
                        NavigationLink(value: Route.highlight(h.id)) { HighlightCard(highlight: h) }
                            .buttonStyle(.plain)
                            .draggable(h.id)
                            .dropDestination(for: String.self) { ids, _ in
                                guard let moved = ids.first else { return false }
                                return move(moved, onto: h.id, in: stories)
                            }
                            .accessibilityIdentifier("highlights.card.\(h.id)")
                    }
                }
                if stories.count > 1 {
                    Text("To arrange the stories: press and hold a card, then drag it onto another card.").font(.footnote).foregroundStyle(Look.quiet)
                }
            }
            if !stars.isEmpty {
                Heading("Stars", symbol: "star")
                Text("Dives with a round number or a first join here by themselves.").font(.footnote).foregroundStyle(Look.quiet)
                Card {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(stars.enumerated()), id: \.element.0.id) { i, pair in
                            if i > 0 { Divider().overlay(Look.line) }
                            starRow(pair.0, pair.1)
                        }
                    }
                }
                .accessibilityIdentifier("highlights.stars")
            }
        }
        .sheet(item: $editing) { h in HighlightEditor(initial: h, isNew: true) }
    }

    private func starRow(_ r: StarReason, _ d: Dive) -> some View {
        let place = store.data.placeName(d)
        return NavigationLink(value: Route.dive(d.id)) {
            HStack(spacing: 8) {
                StarMark()
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: r.text).font(.subheadline)
                    Text(verbatim: [d.day.isEmpty ? "" : Day.shown(d.day), place].filter { !$0.isEmpty }.joined(separator: " · ")).font(.footnote).foregroundStyle(Look.quiet)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Look.quiet)
            }
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Star: \(r.text), dive of \(Day.shown(d.day)). Opens the dive.")
    }

    private func addNew() {
        var h = Highlight()
        h.order = (store.data.live(store.data.highlights).map(\.order).max() ?? -1) + 1
        editing = h
    }

    /// Drag and drop: the moved story takes the place of the one it is dropped on.
    private func move(_ movedID: String, onto targetID: String, in stories: [Highlight]) -> Bool {
        var ids = stories.map(\.id)
        guard movedID != targetID, let from = ids.firstIndex(of: movedID), let to = ids.firstIndex(of: targetID) else { return false }
        ids.remove(at: from)
        ids.insert(movedID, at: to)
        var changed: [Highlight] = []
        for (i, id) in ids.enumerated() {
            if var h = stories.first(where: { $0.id == id }), h.order != i { h.order = i; changed.append(h) }
        }
        store.putAll(changed, in: \.highlights, action: "arranged")
        return true
    }
}

/// A story as a large card: the cover photo, the title, the year and the kind.
struct HighlightCard: View {
    let highlight: Highlight
    var body: some View {
        let kind = HighlightKind(rawValue: highlight.kind)
        VStack(alignment: .leading, spacing: 0) {
            if !highlight.coverFileID.isEmpty {
                StoryPicture(id: highlight.coverFileID, height: 170)
            } else {
                ZStack { Look.field; Image(systemName: kind?.symbol ?? "star").font(.largeTitle).foregroundStyle(Look.quiet) }.frame(height: 90)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: highlight.title.isEmpty ? "Untitled" : highlight.title).font(.headline).multilineTextAlignment(.leading)
                if !highlight.subtitle.isEmpty { Text(verbatim: highlight.subtitle).font(.subheadline).foregroundStyle(Look.quiet).multilineTextAlignment(.leading) }
                HStack(spacing: 6) {
                    Image(systemName: kind?.symbol ?? "star")
                    Text(verbatim: [kind?.title ?? "", Day.year(highlight.day)].filter { !$0.isEmpty }.joined(separator: " · "))
                }
                .font(.footnote).foregroundStyle(Look.quiet)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Look.card, in: RoundedRectangle(cornerRadius: 12))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .contentShape(RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(highlight.title), \(kind?.title ?? "story"), \(Day.year(highlight.day))")
    }
}

// MARK: - The story page

struct HighlightPage: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let highlightID: String
    @State private var editing: Highlight?
    @State private var viewing: ViewedFile?

    var body: some View {
        if let h = store.data.highlights.first(where: { $0.id == highlightID && !$0.isRemoved }) {
            content(h)
                .navigationTitle(h.title)
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItemGroup(placement: .primaryAction) {
                        Button("Change") { editing = h }.accessibilityIdentifier("highlight.change")
                        PrintButton(.highlight(h.id))
                        Button("Remove") { store.remove(h.id, in: \.highlights, undoWord: "Highlight"); dismiss() }.accessibilityIdentifier("highlight.remove")
                    }
                }
                .sheet(item: $editing) { HighlightEditor(initial: $0, isNew: false) }
                .sheet(item: $viewing) { FileViewer(id: $0.id) }
        } else {
            Page { EmptyInvite(symbol: "star", title: "This highlight is not here any more.") }
        }
    }

    private func content(_ h: Highlight) -> some View {
        let files = h.fileIDs.compactMap { store.data.file($0) }
        let maps = files.filter { StoryRules.fileKind($0) == "map" }
        let books = files.filter { StoryRules.fileKind($0) == "book" }
        let videos = files.filter { StoryRules.fileKind($0) == "video" }
        let photos = files.filter { StoryRules.fileKind($0) == "media" }
        let dives = h.diveIDs.compactMap { store.data.dive($0) }.sorted { DiveOrder.key($0) > DiveOrder.key($1) }
        let people = h.contactIDs.compactMap { store.data.contact($0) }
        let sites = h.siteIDs.compactMap { store.data.site($0) }
        let sessions = h.sessionIDs.compactMap { store.data.session($0) }
        let kind = HighlightKind(rawValue: h.kind)
        let span = storySpan(dives.last?.day ?? "", dives.first?.day ?? "")
        return Page {
            if !h.coverFileID.isEmpty {
                Button { viewing = ViewedFile(id: h.coverFileID) } label: { StoryPicture(id: h.coverFileID, height: 240).clipShape(RoundedRectangle(cornerRadius: 12)) }
                    .buttonStyle(.plain).accessibilityIdentifier("highlight.cover")
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: h.title).font(.title2.weight(.semibold))
                if !h.subtitle.isEmpty { Text(verbatim: h.subtitle).font(.subheadline).foregroundStyle(Look.quiet) }
                Flow(spacing: 12) {
                    if let kind { Label(kind.title, systemImage: kind.symbol).font(.subheadline).foregroundStyle(Look.quiet) }
                    if !h.day.isEmpty { Fact("When", Day.shown(h.day)) }
                    if !span.isEmpty { Fact("Dive days", span) }
                    if !sites.isEmpty { Fact("Place", sites.map(\.name).joined(separator: ", ")) }
                }
            }
            if !h.story.isEmpty {
                Card {
                    // A comfortable line length on wide screens: about 70 letters.
                    Text(verbatim: h.story).font(.body).lineSpacing(3).textSelection(.enabled)
                        .frame(maxWidth: 680, alignment: .leading)
                }
                .accessibilityIdentifier("highlight.story")
            }
            if !maps.isEmpty {
                Card {
                    Heading("Map to zoom into", symbol: "map")
                    ForEach(maps) { m in
                        Button { viewing = ViewedFile(id: m.id) } label: {
                            StoryPicture(id: m.id, height: 280, fit: true).clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain).accessibilityLabel("Map. Opens it big to zoom into.")
                        if !m.caption.isEmpty { Text(verbatim: m.caption).font(.footnote).foregroundStyle(Look.quiet) }
                    }
                    Text("Tap the map to open it big, then pinch, drag or double-tap to zoom.").font(.footnote).foregroundStyle(Look.quiet)
                }
                .accessibilityIdentifier("highlight.map")
            }
            ForEach(books) { b in
                StoryBookReader(fileID: b.id, onBig: { viewing = ViewedFile(id: b.id) })
            }
            if !h.journal.isEmpty {
                Card {
                    Heading("Project journal", symbol: "text.book.closed")
                    ForEach(h.journal.sorted { StoryRules.dayKey($0.day) < StoryRules.dayKey($1.day) }) { e in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: e.day.isEmpty ? "Day not said" : Day.shown(e.day)).font(.subheadline.weight(.semibold))
                            Text(verbatim: e.text).font(.body).textSelection(.enabled).frame(maxWidth: 680, alignment: .leading)
                        }
                        .padding(.vertical, 2)
                    }
                }
                .accessibilityIdentifier("highlight.journal")
            }
            if !photos.isEmpty || !videos.isEmpty {
                Card {
                    Heading("Photos and video", symbol: "photo.on.rectangle")
                    if !photos.isEmpty { FileStrip(title: "", ids: .constant(photos.map(\.id)), editable: false) }
                    ForEach(videos) { v in StoryVideo(fileID: v.id) }
                }
                .accessibilityIdentifier("highlight.media")
            }
            if !dives.isEmpty { StoryDiveList(title: "The project's dives · \(StoryRules.diveWord(dives.count))", symbol: "water.waves", dives: dives, identifier: "highlight.dives") }
            if !sessions.isEmpty {
                Card {
                    Heading("Freediving sessions", symbol: "lungs")
                    ForEach(sessions) { s in
                        StoryLinkRow(route: .session(s.id), title: Day.shown(s.day), line: store.data.placeName(s))
                    }
                }
            }
            if !people.isEmpty {
                Card {
                    Heading("People", symbol: "person.2")
                    ForEach(people) { c in StoryLinkRow(route: .contact(c.id), title: c.name, line: c.roles.compactMap { ContactRole(rawValue: $0)?.title }.joined(separator: ", ")) }
                }
                .accessibilityIdentifier("highlight.people")
            }
            if !h.links.isEmpty {
                Card {
                    Heading("Links", symbol: "link")
                    ForEach(h.links, id: \.self) { l in
                        if let url = URL(string: l), url.scheme?.hasPrefix("http") == true { Link(l, destination: url).font(.subheadline) } else { Text(verbatim: l).font(.subheadline) }
                    }
                }
            }
        }
    }
}

/// A PDF book, page by page, with its own page buttons and "Read big".
struct StoryBookReader: View {
    @EnvironmentObject var store: Store
    let fileID: String
    let onBig: () -> Void
    @State private var page = 1
    var body: some View {
        Card {
            Heading("Book to read", symbol: "book")
            if let url = store.fileURL(fileID), !store.files.isWaitingForCloud(store.data.file(fileID)?.fileName ?? "") {
                let count = max(1, PDFPageView.pageCount(url))
                PDFPageView(url: url, page: $page, singlePage: true)
                    .frame(height: 440)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                HStack(spacing: 8) {
                    Button { page = max(1, page - 1) } label: { Label("Previous page", systemImage: "chevron.left") }
                        .buttonStyle(SmallButtonStyle()).disabled(page <= 1).accessibilityIdentifier("book.previous")
                    Text("Page \(page) of \(count)").font(.subheadline).frame(maxWidth: .infinity)
                    Button { page = min(count, page + 1) } label: { Label("Next page", systemImage: "chevron.right").labelStyle(.titleAndIcon) }
                        .buttonStyle(SmallButtonStyle()).disabled(page >= count).accessibilityIdentifier("book.next")
                }
                Button("Read it big") { onBig() }.buttonStyle(SmallButtonStyle())
            } else {
                Text("Still coming from iCloud").font(.subheadline).foregroundStyle(Look.quiet)
            }
        }
        .accessibilityIdentifier("highlight.book")
    }
}

/// A video file that plays here.
struct StoryVideo: View {
    @EnvironmentObject var store: Store
    let fileID: String
    @State private var player: AVPlayer?
    var body: some View {
        Group {
            if let player {
                VideoPlayer(player: player).frame(height: 220).clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                Text("Still coming from iCloud").font(.subheadline).foregroundStyle(Look.quiet).frame(maxWidth: .infinity, minHeight: 44)
            }
        }
        .task(id: fileID) {
            guard let ref = store.data.file(fileID) else { return }
            let url = store.files.url(ref.fileName)
            if store.files.isWaitingForCloud(ref.fileName) { try? FileManager.default.startDownloadingUbiquitousItem(at: url); return }
            player = AVPlayer(url: url)
        }
        .onDisappear { player?.pause() }
    }
}

// MARK: - The editor

struct HighlightEditor: View {
    @EnvironmentObject var store: Store
    let isNew: Bool
    @State private var draft: Highlight
    @State private var mapIDs: [String] = []
    @State private var bookIDs: [String] = []
    @State private var mediaIDs: [String] = []
    @State private var loaded = false
    @State private var pickingDives = false
    @State private var pickingSites = false

    init(initial: Highlight, isNew: Bool) { self.isNew = isNew; _draft = State(initialValue: initial) }

    var body: some View {
        FormSheet(title: isNew ? "New highlight" : "Change highlight", canSave: !draft.title.trimmingCharacters(in: .whitespaces).isEmpty, onSave: save) {
            Card {
                ChoiceRow("Kind", selection: $draft.kind, options: HighlightKind.allCases.map { ($0.rawValue, $0.title) })
                TextRow("Title", text: $draft.title).accessibilityIdentifier("highlight.edit.title")
                TextRow("Under the title", text: $draft.subtitle)
                DayRow("Day", day: $draft.day, allowPartial: true)
                NoteRow("The story", text: $draft.story, minHeight: 160)
            }
            Card {
                Heading("Cover photo", symbol: "photo")
                FileStrip(title: "Shown on the card and on top of the page.", ids: storySingle($draft.coverFileID), day: draft.day)
            }
            Card {
                Heading("Map to zoom into", symbol: "map")
                FileStrip(title: "A picture or a PDF of the map.", ids: $mapIDs, kind: "map", day: draft.day)
            }
            Card {
                Heading("Book to read", symbol: "book")
                FileStrip(title: "A PDF, read page by page.", ids: $bookIDs, kind: "book", day: draft.day)
            }
            Card {
                Heading("Project journal", symbol: "text.book.closed")
                ForEach($draft.journal) { $e in
                    VStack(alignment: .leading, spacing: 6) {
                        DayRow("Day", day: $e.day, allowPartial: true)
                        NoteRow("Entry", text: $e.text)
                        Button("Remove this entry") { draft.journal.removeAll { $0.id == e.id } }.buttonStyle(SmallButtonStyle())
                    }
                    Divider().overlay(Look.line)
                }
                Button { var e = JournalEntry(); e.day = Day.today; draft.journal.append(e) } label: { Label("Add an entry", systemImage: "plus") }
                    .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("highlight.edit.addEntry")
            }
            Card {
                Heading("Photos and video", symbol: "photo.on.rectangle")
                FileStrip(title: "", ids: $mediaIDs, kind: "photo", day: draft.day)
            }
            Card {
                Heading("Dives, places and people", symbol: "link")
                Button { pickingDives = true } label: { Label("The project's dives · \(draft.diveIDs.count) picked", systemImage: "water.waves") }
                    .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("highlight.edit.dives")
                Button { pickingSites = true } label: { Label("Places · \(draft.siteIDs.count) picked", systemImage: "map") }
                    .buttonStyle(SmallButtonStyle())
                ContactsRow(name: "People", ids: $draft.contactIDs)
                NoteRow("Links (one on each line)", text: Binding(
                    get: { draft.links.joined(separator: "\n") },
                    set: { draft.links = $0.split(separator: "\n", omittingEmptySubsequences: true).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty } }), minHeight: 50)
            }
        }
        .onAppear(perform: load)
        .sheet(isPresented: $pickingDives) { StoryPickSheet(title: "The project's dives", items: storyDiveItems(store), selected: $draft.diveIDs) }
        .sheet(isPresented: $pickingSites) {
            StoryPickSheet(title: "Places", items: store.data.live(store.data.sites).sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
                .map { StoryPickItem(id: $0.id, title: $0.name, subtitle: $0.country) }, selected: $draft.siteIDs)
        }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        let files = draft.fileIDs.compactMap { store.data.file($0) }
        mapIDs = files.filter { StoryRules.fileKind($0) == "map" }.map(\.id)
        bookIDs = files.filter { StoryRules.fileKind($0) == "book" }.map(\.id)
        let known = Set(mapIDs + bookIDs)
        // A file that is not on the list of files (not here yet) stays with the photos so it is never lost.
        mediaIDs = draft.fileIDs.filter { !known.contains($0) }
    }

    private func save() {
        var h = draft
        h.title = h.title.trimmingCharacters(in: .whitespaces)
        h.fileIDs = mapIDs + bookIDs + mediaIDs
        store.put(h, in: \.highlights)
    }
}
