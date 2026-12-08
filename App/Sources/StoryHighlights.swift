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
            Button { addNew() } label: { Label("Add a highlight", systemImage: "plus.circle.fill") }
                .buttonStyle(MainButtonStyle())
                .keyboardShortcut("n", modifiers: [.command, .option])
                .accessibilityIdentifier("highlights.add")
            if stories.isEmpty && stars.isEmpty {
                EmptyInvite(symbol: "star", title: "Keep the stories of your diving here: a project, a book, a record, a first.")
            }
            // The projects shelf: every exploration with its map, side by side, before the other stories.
            let projects = stories.filter { $0.kind == HighlightKind.exploration.rawValue }
            let others = stories.filter { $0.kind != HighlightKind.exploration.rawValue }
            if !projects.isEmpty {
                Label("Projects · \(projects.count)", systemImage: "map.fill")
                    .font(.headline).foregroundStyle(Tint.sky.color).padding(.top, 2)
                    .accessibilityIdentifier("highlights.projects")
                storyGrid(projects, all: stories)
            }
            if !others.isEmpty {
                if !projects.isEmpty {
                    Label("Stories · \(others.count)", systemImage: "star.fill").font(.headline).foregroundStyle(Tint.marigold.color).padding(.top, 2)
                }
                storyGrid(others, all: stories)
            }
            if stories.count > 1 {
                Label("To arrange the stories: press and hold a card, then drag it onto another card.", systemImage: "hand.draw.fill").font(.footnote).foregroundStyle(Tint.marigold.color)
            }
            if !stars.isEmpty {
                Card {
                    Heading("Stars", symbol: "star")
                    Text("Dives with a round number or a first join here by themselves.").font(.footnote).foregroundStyle(Look.quiet)
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(stars.enumerated()), id: \.element.0.id) { _, pair in starRow(pair.0, pair.1) }
                    }
                }
                .accessibilityIdentifier("highlights.stars")
            }
        }
        .sheet(item: $editing) { h in HighlightEditor(initial: h, isNew: true) }
    }

    private func storyGrid(_ list: [Highlight], all: [Highlight]) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 6)], spacing: 6) {
            ForEach(list) { h in
                NavigationLink(value: Route.highlight(h.id)) { HighlightCard(highlight: h) }
                    .buttonStyle(.plain)
                    .draggable(h.id)
                    .dropDestination(for: String.self) { ids, _ in
                        guard let moved = ids.first else { return false }
                        return move(moved, onto: h.id, in: all)
                    }
                    .accessibilityIdentifier("highlights.card.\(h.id)")
            }
        }
    }

    private func starRow(_ r: StarReason, _ d: Dive) -> some View {
        let place = store.data.placeName(d)
        return NavigationLink(value: Route.dive(d.id)) {
            HStack(spacing: 8) {
                IconBadge(symbol: "star.fill", tint: .marigold, size: 38)
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: r.text).font(.subheadline.weight(.semibold))
                    Text(verbatim: [d.day.isEmpty ? "" : Day.shown(d.day), place].filter { !$0.isEmpty }.joined(separator: " · ")).font(.footnote).foregroundStyle(Look.quiet)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(Tint.marigold.color)
            }
            .frame(minHeight: 40).contentShape(Rectangle())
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

/// How each kind of highlight looks: its own symbol and colour (the golden star is kept for the Stars list).
extension HighlightKind {
    var look: (symbol: String, tint: Tint) {
        switch self {
        case .exploration: ("map.fill", .sky)
        case .book: ("book.fill", .paper)
        case .record: ("medal.fill", .amber)
        case .first: ("flag.fill", .orange)
        case .talk: ("mic.fill", .magenta)
        case .trip: ("airplane", .coral)
        case .teaching: ("graduationcap.fill", .lime)
        case .person: ("person.2.fill", .violet)
        }
    }
}

/// A story as a large card: a full-colour band on top (the cover photo, or a large symbol for its kind), then the title, the year and the kind.
struct HighlightCard: View {
    @EnvironmentObject var store: Store
    let highlight: Highlight
    var body: some View {
        let kind = HighlightKind(rawValue: highlight.kind)
        let look = kind?.look ?? (symbol: "sparkles", tint: Tint.marigold)
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                if !highlight.coverFileID.isEmpty {
                    StoryPicture(id: highlight.coverFileID, height: 150)
                } else {
                    ZStack {
                        LinearGradient(colors: [look.tint.color, look.tint.color.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing)
                        Image(sign: look.symbol).font(.system(size: 52, weight: .semibold)).foregroundStyle(look.tint.ink)
                    }
                    .frame(height: 84)
                }
                if let kind {
                    Label(kind.title, systemImage: look.symbol).font(.footnote.weight(.bold)).foregroundStyle(look.tint.ink)
                        .padding(.horizontal, 8).frame(minHeight: 26)
                        .background(look.tint.color, in: Capsule()).padding(6)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: highlight.title.isEmpty ? "Untitled" : highlight.title).font(.headline).multilineTextAlignment(.leading)
                if !highlight.subtitle.isEmpty { Text(verbatim: highlight.subtitle).font(.subheadline).foregroundStyle(Look.quiet).multilineTextAlignment(.leading) }
                HStack(spacing: 10) {
                    if !highlight.day.isEmpty {
                        Label(Day.year(highlight.day), systemImage: "calendar").font(.footnote.weight(.semibold)).foregroundStyle(look.tint.color)
                    }
                    // A project says what it holds: its dives, and how many of them are on its map.
                    if kind == .exploration && !highlight.diveIDs.isEmpty {
                        Label(StoryRules.diveWord(highlight.diveIDs.count), systemImage: "water.waves").font(.footnote.weight(.semibold)).foregroundStyle(look.tint.color)
                        let pinned = highlight.diveIDs.compactMap { store.data.dive($0) }.filter { MapSpots.spot($0) != nil }.count
                        if pinned > 0 {
                            Label("\(pinned) on the map", systemImage: "mappin.and.ellipse").font(.footnote.weight(.semibold)).foregroundStyle(Tint.rose.color)
                        }
                    }
                }
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(CardPaint(tint: look.tint))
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
            let look = kind?.look ?? (symbol: "sparkles", tint: Tint.marigold)
            if !h.coverFileID.isEmpty {
                Button { viewing = ViewedFile(id: h.coverFileID) } label: { StoryPicture(id: h.coverFileID, height: 220).clipShape(RoundedRectangle(cornerRadius: 12)) }
                    .buttonStyle(.plain).accessibilityIdentifier("highlight.cover")
            }
            // The band says the kind of story; the title is already in the bar above.
            HStack(spacing: 8) {
                Image(sign: look.symbol).font(.system(size: 40, weight: .semibold))
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: kind?.title ?? "Highlight").font(.headline)
                    if !h.subtitle.isEmpty { Text(verbatim: h.subtitle).font(.subheadline) }
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(look.tint.ink)
            .padding(8)
            .background(look.tint.color, in: RoundedRectangle(cornerRadius: 12))
            if !h.day.isEmpty || !span.isEmpty || !sites.isEmpty {
                Card {
                    FactGrid {
                        if !h.day.isEmpty { Fact("When", Day.shown(h.day)) }
                        if !span.isEmpty { Fact("Dive days", span) }
                        if !sites.isEmpty { Fact("Place", sites.map(\.name).joined(separator: ", ")) }
                    }
                }
            }
            if !h.story.isEmpty {
                Card {
                    Heading("The story", symbol: "text.book.closed")
                    // A comfortable line length on wide screens: about 70 letters.
                    Text(verbatim: h.story).font(.body).lineSpacing(3).textSelection(.enabled)
                        .frame(maxWidth: 680, alignment: .leading)
                }
                .accessibilityIdentifier("highlight.story")
            }
            // The first map carries the project's dives as pins; any further maps are shown plain.
            if let first = maps.first {
                StoryMapCard(map: first, dives: dives, onBig: { viewing = ViewedFile(id: first.id) })
            }
            if maps.count > 1 {
                Card {
                    Heading("More maps", symbol: "map")
                    ForEach(maps.dropFirst()) { m in
                        Button { viewing = ViewedFile(id: m.id) } label: {
                            StoryPicture(id: m.id, height: 280, fit: true).clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain).accessibilityLabel("Map. Opens it big to zoom into.")
                        if !m.caption.isEmpty { Text(verbatim: m.caption).font(.footnote).foregroundStyle(Look.quiet) }
                    }
                }
            }
            ForEach(books) { b in
                StoryBookReader(fileID: b.id, onBig: { viewing = ViewedFile(id: b.id) })
            }
            if !h.journal.isEmpty {
                Card {
                    Heading("Project journal", symbol: "text.book.closed")
                    ForEach(h.journal.sorted { StoryRules.dayKey($0.day) < StoryRules.dayKey($1.day) }) { e in
                        HStack(alignment: .top, spacing: 8) {
                            IconBadge(symbol: "calendar", tint: .coral, size: 34)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(verbatim: e.day.isEmpty ? "Day not said" : Day.shown(e.day)).font(.subheadline.weight(.semibold)).foregroundStyle(Tint.coral.color)
                                Text(verbatim: e.text).font(.body).textSelection(.enabled).frame(maxWidth: 680, alignment: .leading)
                            }
                        }
                    }
                }
                .accessibilityIdentifier("highlight.journal")
            }
            Story010ProjectCards(highlight: h)   // 0.10 (story lane): Timeline, Survey, Team on project highlights
            if !photos.isEmpty || !videos.isEmpty {
                Card {
                    Heading("Photos and video", symbol: "photo.on.rectangle")
                    if !photos.isEmpty { FileStrip(title: "", ids: .constant(photos.map(\.id)), editable: false) }
                    ForEach(videos) { v in StoryVideo(fileID: v.id) }
                }
                .accessibilityIdentifier("highlight.media")
            }
            // With a map, every dive is already listed under it (on a pin or "Not on the map yet").
            if !dives.isEmpty && maps.isEmpty { StoryDiveList(title: "The project's dives · \(StoryRules.diveWord(dives.count))", symbol: "water.waves", dives: dives, identifier: "highlight.dives") }
            if !sessions.isEmpty {
                Card {
                    Heading("Freediving sessions", symbol: "lungs")
                    ForEach(sessions) { s in
                        StoryLinkRow(route: .session(s.id), title: Day.shown(s.day), line: store.data.placeName(s), symbol: "lungs.fill", tint: .pink)
                    }
                }
            }
            if !people.isEmpty {
                Card {
                    Heading("People", symbol: "person.2")
                    ForEach(people) { c in
                        StoryLinkRow(route: .contact(c.id), title: c.name, line: c.roles.compactMap { ContactRole(rawValue: $0)?.title }.joined(separator: ", "), symbol: PersonLook.of(c).symbol, tint: PersonLook.of(c).tint)
                    }
                }
                .accessibilityIdentifier("highlight.people")
            }
            if !h.links.isEmpty {
                Card {
                    Heading("Links", symbol: "link")
                    ForEach(h.links, id: \.self) { l in
                        if let url = URL(string: l), url.scheme?.hasPrefix("http") == true { Link(destination: url) { Label(l, systemImage: "link") }.font(.subheadline.weight(.semibold)).frame(minHeight: 40) } else { Label { Text(verbatim: l) } icon: { Image(systemName: "link") }.font(.subheadline) }
                    }
                }
            }
            Story010BookletCard(highlightID: h.id)   // 0.10 (story lane): the PDF booklet
        }
    }
}

/// A PDF book (or a scanned map), page by page: turn, adjust (cut, brighter, contrast), zoom, a box that can be
/// made taller by its grip, and "Read it big". How a page is shown is kept on the file, the scan never changes.
struct StoryBookReader: View {
    @EnvironmentObject var store: Store
    let fileID: String
    let onBig: () -> Void
    @State private var page = 1
    @State private var zoom: CGFloat = 1
    @State private var adjusting = false
    @State private var big = false
    @StateObject private var kit = Pages010Session()
    @State private var startHeight: Double?
    @State private var hoveringGrip = false
    /// The box's height, remembered on this device.
    @AppStorage("bookBoxHeight") private var boxHeight: Double = 440
    var body: some View {
        Card {
            Heading("Book to read", symbol: "book")
            if let url = store.fileURL(fileID), !store.files.isWaitingForCloud(store.data.file(fileID)?.fileName ?? "") {
                let count = max(1, PDFPageView.pageCount(url))
                let look = store.data.file(fileID)?.pageLook(page) ?? PageLook()
                HStack(spacing: 6) {
                    Pages010SideThumbs(fileID: fileID, url: url, count: count, page: $page).disabled(kit.mode == .draw)
                    LookedPage(url: url, page: page, look: look, zoom: $zoom,
                               overlay: { size in AnyView(Pages010Overlay(kit: kit, fileID: fileID, page: page, look: look, size: size)) },
                               lockScroll: kit.mode != .none)
                        .background(.black.opacity(0.35))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .frame(height: boxHeight)
                grip
                BookPageRow(page: $page, count: count).disabled(kit.mode == .draw)
                Pages010Panel(kit: kit, fileID: fileID, url: url, count: count, page: $page, zoom: $zoom)
                BookPageTools(fileID: fileID, page: page, zoom: $zoom, onAdjust: { adjusting = true }, onBig: { big = true })
                    .sheet(isPresented: $adjusting) { PageAdjustSheet(url: url, fileID: fileID, page: page) }
                    .sheet(isPresented: $big) { BookBigView(fileID: fileID, page: $page) }
            } else {
                Label("Still coming from iCloud", systemImage: "icloud.and.arrow.down.fill").font(.subheadline).foregroundStyle(Tint.sky.color)
            }
        }
        .onChange(of: page) { zoom = 1; kit.clearLine() }
        .onChange(of: store.data.file(fileID)?.pageLook(page).turn) { zoom = 1; kit.clearLine() }
        .accessibilityIdentifier("highlight.book")
    }

    /// Drag it down for a taller box, up for a lower one.
    private var grip: some View {
        HStack(spacing: 6) {
            Capsule().fill(Look.quiet).frame(width: 48, height: 5)
            Text("Drag to make the box taller or lower").font(.caption).foregroundStyle(Look.quiet)
            Capsule().fill(Look.quiet).frame(width: 48, height: 5)
        }
        .frame(maxWidth: .infinity, minHeight: 22)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 1)
            .onChanged { v in
                if startHeight == nil { startHeight = boxHeight }
                boxHeight = min(1600, max(260, (startHeight ?? 440) + v.translation.height))
            }
            .onEnded { _ in startHeight = nil })
        #if os(macOS)
        // Push and pop in pairs only, and pop when the grip goes away while the pointer is on it.
        .onHover { inside in
            if inside, !hoveringGrip { NSCursor.resizeUpDown.push(); hoveringGrip = true }
            if !inside, hoveringGrip { NSCursor.pop(); hoveringGrip = false }
        }
        .onDisappear { if hoveringGrip { NSCursor.pop(); hoveringGrip = false } }
        #endif
        .accessibilityElement()
        .accessibilityLabel("Box height")
        .accessibilityValue("\(Int(boxHeight)) points")
        .accessibilityAdjustableAction { d in boxHeight = min(1600, max(260, boxHeight + (d == .increment ? 80 : -80))) }
        .accessibilityIdentifier("book.grip")
    }
}

/// A video file that plays here.
struct StoryVideo: View {
    @EnvironmentObject var store: Store
    let fileID: String
    /// nil = as tall as there is room (the big viewer).
    var height: CGFloat? = 220
    @State private var player: AVPlayer?
    var body: some View {
        Group {
            if let player {
                VideoPlayer(player: player).frame(height: height).frame(maxHeight: height == nil ? .infinity : nil).clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                Label("Still coming from iCloud", systemImage: "icloud.and.arrow.down.fill").font(.subheadline).foregroundStyle(Tint.sky.color).frame(maxWidth: .infinity, minHeight: 40)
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
                Heading("The story", symbol: "text.book.closed")
                TextRow("Title", text: $draft.title).accessibilityIdentifier("highlight.edit.title")
                TextRow("Under the title", text: $draft.subtitle)
                FieldGrid(minimum: 240) {
                    ChoiceRow("Kind", selection: $draft.kind, options: HighlightKind.allCases.map { ($0.rawValue, $0.title) })
                    DayRow("Day", day: $draft.day, allowPartial: true)
                }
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
                    VStack(alignment: .leading, spacing: 4) {
                        DayRow("Day", day: $e.day, allowPartial: true)
                        NoteRow("Journal entry", text: $e.text)
                        Button("Remove this entry") { draft.journal.removeAll { $0.id == e.id } }.buttonStyle(SmallButtonStyle())
                    }
                    .padding(6).background(Look.field.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
                }
                Button { var e = JournalEntry(); e.day = Day.today; draft.journal.append(e) } label: { Label("Add an entry", systemImage: "plus.circle.fill") }
                    .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("highlight.edit.addEntry")
            }
            Card {
                Heading("Photos and video", symbol: "photo.on.rectangle")
                FileStrip(title: "", ids: $mediaIDs, kind: "photo", day: draft.day)
            }
            Card {
                Heading("Dives, places and people", symbol: "link")
                FieldGrid(minimum: 240) {
                    FieldBox(name: "Project dives") {
                        Button { pickingDives = true } label: { Label("\(draft.diveIDs.count) picked", systemImage: "water.waves") }
                            .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("highlight.edit.dives")
                    }
                    FieldBox(name: "Places") {
                        Button { pickingSites = true } label: { Label("\(draft.siteIDs.count) picked", systemImage: "map") }
                            .buttonStyle(SmallButtonStyle())
                    }
                }
                ContactsRow(name: "People", ids: $draft.contactIDs)
                NoteRow("Web links, one on each line", text: Binding(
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
