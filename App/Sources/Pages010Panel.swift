import SwiftUI
import PDFKit
import DiveCore

/// Everything under a page that is new in 0.10: small page pictures, Bookmark, Bookmarks, Find, Measure,
/// pencil notes and Side by side. One panel for the highlight's book box and for "Read it big".
struct Pages010Panel: View {
    @EnvironmentObject var store: Store
    @ObservedObject var kit: Pages010Session
    let fileID: String
    let url: URL
    let count: Int
    /// The page being shown (1 for a photo or an image map).
    @Binding var page: Int
    @Binding var zoom: CGFloat
    @State private var naming = false
    @State private var bookmarkName = ""
    @State private var showMarks = false
    @State private var finding = false
    @State private var sideBySide = false
    @State private var confirmClear = false
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        let ref = store.data.file(fileID) ?? FileRef()
        let isPDF = ref.ext.lowercased() == "pdf"
        let look = ref.pageLook(page)
        VStack(alignment: .leading, spacing: 8) {
            if isPDF && count > 1 && !Pages010Wide.isWide(sizeClass) {
                Pages010Thumbs(url: url, count: count, page: $page, turns: ref.pageLooks, marked: Set(ref.bookmarkList.map(\.page)))
                    .disabled(kit.mode == .draw)
            }
            modeBar(ref, look)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 128), spacing: 8)], spacing: 8) {
                if isPDF && count > 1 {
                    if ref.isBookmarked(page) {
                        Button { store.editFile(fileID, action: "bookmark removed") { $0.removeBookmark(page: page) } } label: { Label("Bookmarked", systemImage: "bookmark.fill").frame(maxWidth: .infinity) }
                            .accessibilityHint("Removes the bookmark from this page.").accessibilityIdentifier("pages.bookmark")
                    } else {
                        Button { bookmarkName = ""; naming = true } label: { Label("Bookmark", systemImage: "bookmark").frame(maxWidth: .infinity) }
                            .accessibilityIdentifier("pages.bookmark")
                    }
                    Button { showMarks = true } label: { Label("Bookmarks · \(ref.bookmarks.count)", systemImage: "list.bullet").frame(maxWidth: .infinity) }
                        .accessibilityIdentifier("pages.bookmarks")
                    Button { finding = true } label: { Label("Find a word", systemImage: "magnifyingglass").frame(maxWidth: .infinity) }
                        .accessibilityIdentifier("pages.find")
                }
                Button { toggle(.measure) } label: { Label("Measure", systemImage: "ruler").frame(maxWidth: .infinity) }
                    .accessibilityIdentifier("pages.measure")
                Button { kit.showNotes.toggle() } label: { Label(kit.showNotes ? "Hide my notes" : "Show my notes", systemImage: kit.showNotes ? "eye.slash" : "eye").frame(maxWidth: .infinity) }
                    .disabled(ref.notesFileID(page) == nil).accessibilityIdentifier("pages.notes")
                #if os(iOS)
                Button { toggle(.draw) } label: { Label("Write notes", systemImage: "pencil.tip").frame(maxWidth: .infinity) }
                    .accessibilityIdentifier("pages.notes.draw")
                #endif
                Button { sideBySide = true } label: { Label("Side by side", systemImage: "rectangle.split.2x1").frame(maxWidth: .infinity) }
                    .accessibilityIdentifier("pages.sideBySide")
            }
            .buttonStyle(SmallButtonStyle())
        }
        .task(id: "\(fileID)|\(page)") {
            kit.aspect = await Pages010Geo.aspect(url: url, page: page)
            kit.clearLine()
        }
        .alert("Bookmark page \(page)", isPresented: $naming) {
            TextField("Name (optional)", text: $bookmarkName)
            Button("Save") { let n = bookmarkName, p = page; store.editFile(fileID, action: "bookmark set") { $0.setBookmark(page: p, name: n) } }
            Button("Cancel", role: .cancel) {}
        } message: { Text("A bookmark keeps this page one tap away in Bookmarks.") }
        .alert("How long is that line?", isPresented: $kit.asking) {
            TextField("Metres, for example 50", text: $kit.typedLength)
            Button("Save the scale") { saveScale(look) }
            Button("Cancel", role: .cancel) { kit.clearLine() }
        } message: { Text("Type the length of the line you drew along the scale bar, in metres.") }
        .confirmationDialog("Clear my notes on this page?", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("Clear my notes", role: .destructive) { store.editFile(fileID, action: "notes cleared") { $0.pageNotes[String(page)] = nil } }
            Button("Cancel", role: .cancel) {}
        } message: { Text("The scan itself is not touched.") }
        .sheet(isPresented: $showMarks) { Pages010BookmarksSheet(fileID: fileID, page: $page) }
        .sheet(isPresented: $finding) { Pages010FindSheet(url: url, page: $page) }
        .sheet(isPresented: $sideBySide) { Pages010SideBySide(startFileID: fileID, startPage: page) }
    }

    private func toggle(_ m: Pages010Mode) {
        zoom = 1
        kit.clearLine()
        kit.mode = kit.mode == m ? .none : m
        if m == .draw && kit.mode == .draw { kit.showNotes = true }
    }

    @ViewBuilder private func modeBar(_ ref: FileRef, _ look: PageLook) -> some View {
        switch kit.mode {
        case .none: EmptyView()
        case .measure:
            VStack(alignment: .leading, spacing: 6) {
                if let s = ref.mapScale(page) {
                    let m = kit.hasLine ? Pages010Measure.metres(kit: kit, look: look, scale: s) : nil
                    Label(m.map { "Line: \(MapScale.text($0))" } ?? "Drag a line on the map. It shows metres.", systemImage: "ruler")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Tint.orange.color)
                        .accessibilityIdentifier("pages.measure.result")
                    Text("This map is \(MapScale.text(s)) wide (the scale you set).").font(.footnote).foregroundStyle(Look.quiet)
                    HStack(spacing: 8) {
                        Button { kit.clearLine(); kit.mode = .setScale } label: { Label("Change the scale", systemImage: "ruler") }.accessibilityIdentifier("pages.measure.setScale")
                        Button("Done") { kit.clearLine(); kit.mode = .none }.accessibilityIdentifier("pages.measure.done")
                    }.buttonStyle(SmallButtonStyle())
                } else {
                    Label("Measure needs this map's scale first.", systemImage: "ruler").font(.subheadline.weight(.semibold)).foregroundStyle(Tint.orange.color)
                    Text("Draw a line along the map's scale bar and type how long it is. You do this once for each map.").font(.footnote).foregroundStyle(Look.quiet)
                    HStack(spacing: 8) {
                        Button { kit.clearLine(); kit.mode = .setScale } label: { Label("Set the scale", systemImage: "ruler") }.accessibilityIdentifier("pages.measure.setScale")
                        Button("Cancel") { kit.clearLine(); kit.mode = .none }
                    }.buttonStyle(SmallButtonStyle())
                }
            }
            .padding(8).background(Tint.orange.color.opacity(0.16), in: RoundedRectangle(cornerRadius: 8))
        case .setScale:
            VStack(alignment: .leading, spacing: 6) {
                Label("Set the scale", systemImage: "ruler").font(.subheadline.weight(.semibold)).foregroundStyle(Tint.orange.color)
                Text("Drag a line along the map's scale bar. Then you say how many metres it is.").font(.footnote).foregroundStyle(Look.quiet)
                Button("Cancel") { kit.clearLine(); kit.mode = ref.mapScale(page) == nil ? .none : .measure }.buttonStyle(SmallButtonStyle())
            }
            .padding(8).background(Tint.orange.color.opacity(0.16), in: RoundedRectangle(cornerRadius: 8))
        case .draw:
            VStack(alignment: .leading, spacing: 6) {
                Label("Write on the page", systemImage: "pencil.tip").font(.subheadline.weight(.semibold)).foregroundStyle(Tint.magenta.color)
                #if os(iOS)
                Text("Draw with a finger or Apple Pencil. Your notes lie over the scan; the scan itself is not changed.").font(.footnote).foregroundStyle(Look.quiet)
                #else
                Text("Writing notes is done on the iPhone or iPad.").font(.footnote).foregroundStyle(Look.quiet)
                #endif
                HStack(spacing: 8) {
                    Button { kit.pen() } label: { Label("Pen", systemImage: "pencil.tip") }
                    Button { kit.eraser() } label: { Label("Eraser", systemImage: "eraser") }
                    Button { kit.clearCanvas() } label: { Label("Clear", systemImage: "trash") }.accessibilityIdentifier("pages.notes.clear")
                }.buttonStyle(SmallButtonStyle())
                HStack(spacing: 8) {
                    Button("Cancel") { kit.mode = .none }.accessibilityIdentifier("pages.notes.cancel")
                    Button("Save notes") {
                        if let d = kit.finishedDrawing(look: look) { store.saveNotes(d, fileID: fileID, page: page) }
                        kit.mode = .none
                    }.accessibilityIdentifier("pages.notes.save")
                }.buttonStyle(SmallButtonStyle())
            }
            .padding(8).background(Tint.magenta.color.opacity(0.16), in: RoundedRectangle(cornerRadius: 8))
        }
        if kit.mode == .none, ref.notesFileID(page) != nil {
            Button("Clear my notes on this page") { confirmClear = true }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("pages.notes.clearAll")
        }
    }

    private func saveScale(_ look: PageLook) {
        guard let m = MapScale.parse(kit.typedLength) else { store.showToast("Type the length in metres, for example 50."); kit.clearLine(); return }
        guard let units = Pages010Measure.units(kit: kit, look: look), let s = MapScale.scale(metres: m, lineWidthUnits: units) else {
            store.showToast("That line is too short. Draw it along the whole scale bar."); kit.clearLine(); return
        }
        let p = page
        store.editFile(fileID, action: "map scale set") { $0.setMapScale(s, page: p) }
        kit.clearLine()
        kit.mode = .measure
    }
}

/// "Bookmarks": every bookmarked page; a tap jumps there.
struct Pages010BookmarksSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let fileID: String
    @Binding var page: Int
    var body: some View {
        NavigationStack {
            let list = store.data.file(fileID)?.bookmarkList ?? []
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    if list.isEmpty {
                        EmptyInvite(symbol: "bookmark", title: "No bookmarks yet. Open a page and tap Bookmark.")
                    }
                    ForEach(list, id: \.page) { b in
                        HStack(spacing: 8) {
                            Button { page = b.page; dismiss() } label: {
                                HStack(spacing: 8) {
                                    Image(sign: "bookmark.fill").foregroundStyle(Tint.paper.color)
                                    Text(verbatim: b.name.isEmpty ? "Page \(b.page)" : "Page \(b.page) · \(b.name)").font(.subheadline.weight(.semibold))
                                    Spacer(minLength: 0)
                                }
                                .frame(minHeight: 44).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            Button("Remove") { store.editFile(fileID, action: "bookmark removed") { $0.removeBookmark(page: b.page) } }
                                .buttonStyle(SmallButtonStyle())
                        }
                        .accessibilityIdentifier("pages.bookmarks.row.\(b.page)")
                    }
                }
                .padding(10)
            }
            .background(Look.bg).foregroundStyle(Look.text).part(.marigold)
            .navigationTitle("Bookmarks")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.keyboardShortcut(.cancelAction) } }
        }
        .preferredColorScheme(.dark)
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 420)
        #endif
    }
}

/// "Find a word": hits as "Page 41 · …words around it…"; a tap jumps there.
struct Pages010FindSheet: View {
    @Environment(\.dismiss) private var dismiss
    let url: URL
    @Binding var page: Int
    @State private var query = ""
    @State private var hits: [Hit] = []
    @State private var state: State_ = .idle
    @State private var searching: Task<Void, Never>?
    enum State_ { case idle, working, none, noText }
    struct Hit: Identifiable { let id = UUID(); let page: Int; let line: String }

    var body: some View {
        NavigationStack {
            VStack(spacing: 8) {
                TextField("Word to find", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { run() }
                    .submitLabel(.search)
                    .accessibilityIdentifier("pages.find.field")
                Button { run() } label: { Label("Find", systemImage: "magnifyingglass").frame(maxWidth: .infinity) }
                    .buttonStyle(MainButtonStyle()).disabled(query.trimmingCharacters(in: .whitespaces).isEmpty)
                    .accessibilityIdentifier("pages.find.go")
                switch state {
                case .idle: Spacer()
                case .working: ProgressView("Looking through the book …").frame(maxWidth: .infinity, maxHeight: .infinity)
                case .noText:
                    EmptyInvite(symbol: "text.magnifyingglass", title: "This book has no readable text yet")
                    Text("A scanned book is only pictures, so there is nothing to search. The page pictures and Bookmarks still work.").font(.footnote).foregroundStyle(Look.quiet)
                    Spacer()
                case .none: EmptyInvite(symbol: "text.magnifyingglass", title: "No page has that word."); Spacer()
                }
                if !hits.isEmpty {
                    Text(verbatim: "\(hits.count) \(hits.count == 1 ? "hit" : "hits")\(hits.count >= 200 ? " (the first 200)" : "")").font(.footnote).foregroundStyle(Look.quiet)
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 4) {
                            ForEach(hits) { h in
                                Button { page = h.page; dismiss() } label: {
                                    Text(verbatim: h.line).font(.subheadline).multilineTextAlignment(.leading)
                                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                Divider()
                            }
                        }
                    }
                    .accessibilityIdentifier("pages.find.hits")
                }
            }
            .padding(10)
            .background(Look.bg).foregroundStyle(Look.text).part(.marigold)
            .navigationTitle("Find a word")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.keyboardShortcut(.cancelAction) } }
        }
        .preferredColorScheme(.dark)
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 520)
        #endif
    }

    private func run() {
        let word = query.trimmingCharacters(in: .whitespaces)
        guard !word.isEmpty else { return }
        searching?.cancel()
        state = .working; hits = []
        let url = url
        searching = Task {
            let result = await Task.detached(priority: .userInitiated) { () -> (hasText: Bool, hits: [(Int, String)]) in
                // A copy of the document of its own: the search never stands in the way of the page on screen.
                guard let doc = PDFDocument(url: url) else { return (false, []) }
                guard let all = doc.string, !all.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return (false, []) }
                var out: [(Int, String)] = []
                for sel in doc.findString(word, withOptions: [.caseInsensitive, .diacriticInsensitive]) {
                    guard let p = sel.pages.first else { continue }
                    let n = doc.index(for: p) + 1
                    let wide = (sel.copy() as? PDFSelection) ?? sel
                    wide.extend(atStart: 28); wide.extend(atEnd: 28)
                    out.append((n, BookFind.snippet(wide.string ?? sel.string ?? word)))
                    if out.count >= 200 { break }
                }
                return (true, out)
            }.value
            guard !Task.isCancelled else { return }
            hits = result.hits.map { Hit(page: $0.0, line: BookFind.line(page: $0.0, snippet: $0.1)) }
            state = !result.hasText ? .noText : (hits.isEmpty ? .none : .idle)
        }
    }
}
