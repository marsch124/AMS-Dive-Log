import SwiftUI
import UniformTypeIdentifiers
import DiveCore

// "Old logbooks": the scanned paper logbooks, grouped by diver, in the order the owner picked.
// The typing desk itself is `BookPage` (BooksDesk.swift).

struct OldBooksScreen: View {
    @EnvironmentObject var store: Store
    @State private var importing = false
    @State private var editing: ScanBook?
    @State private var dragging: String?

    private var books: [ScanBook] { store.data.live(store.data.books) }

    var body: some View {
        Page {
            Card {
                HStack(spacing: 8) {
                    IconBadge(symbol: "books.vertical.fill", tint: .paper, size: 40)
                    Text(BookRules.totalLine(books, in: store.data)).font(.headline).foregroundStyle(Tint.paper.color).accessibilityIdentifier("books.total")
                }
                Button { importing = true } label: { Label("Add a scanned logbook", systemImage: "plus") }
                    .buttonStyle(MainButtonStyle()).accessibilityIdentifier("books.add")
                #if os(macOS)
                Label("You can also drop a PDF on this page.", systemImage: "arrow.down.doc.fill").font(.footnote).foregroundStyle(Tint.paper.color)
                #endif
                if books.count > 1 { Label("Touch and hold a book, then drag it to where it should stand.", systemImage: "hand.draw.fill").font(.footnote).foregroundStyle(Tint.paper.color) }
                // 0.10 (44): the "to check" walk, one dive after another.
                let toCheck = store.data.live(store.data.dives).filter { !$0.meta.toCheck.isEmpty }.count
                if toCheck > 0 {
                    NavigationLink { Numbers010CheckWalk() } label: { Label("Check one after another · \(Num.grouped(toCheck)) to check", systemImage: "questionmark.circle.fill").frame(maxWidth: .infinity) }
                        .buttonStyle(SmallButtonStyle()).part(.amber).accessibilityIdentifier("books.checkWalk")
                }
            }
            if books.isEmpty {
                EmptyInvite(symbol: "books.vertical", title: "Add your first scanned logbook, then type its dives with the page beside the fields.", button: "Add a scanned logbook") { importing = true }
            }
            ForEach(store.data.liveDivers) { diver in
                let list = BookRules.ordered(books, diverID: diver.id)
                if !list.isEmpty {
                    Heading("\(diver.firstName)'s logbooks", symbol: "book.closed")
                    LazyVStack(spacing: 6) { ForEach(list) { row($0) }; lastSpot(list, diverID: diver.id) }
                }
            }
            // Books whose diver is gone or not set: never hidden.
            let known = Set(store.data.liveDivers.map(\.id))
            let loose = books.filter { !known.contains($0.diverID) }
            if !loose.isEmpty {
                Heading("Not given to a diver", symbol: "book.closed")
                LazyVStack(spacing: 6) { ForEach(loose) { row($0) } }
            }
        }
        .navigationTitle("Old logbooks")
        .fileImporter(isPresented: $importing, allowedContentTypes: [.pdf]) { result in
            if case .success(let url) = result { add(url) }
        }
        #if os(macOS)
        .dropDestination(for: URL.self) { urls, _ in
            let pdfs = urls.filter { $0.pathExtension.lowercased() == "pdf" }
            pdfs.forEach(add)
            return !pdfs.isEmpty
        }
        #endif
        .sheet(item: $editing) { BookEditSheet(book: $0) }
    }

    /// A drop place after the last book, so a book can be dragged to the end of the list.
    @ViewBuilder private func lastSpot(_ list: [ScanBook], diverID: String) -> some View {
        if list.count > 1 {
            Label("Drop here to put a book last", systemImage: "arrow.down.to.line").font(.footnote.weight(.semibold)).foregroundStyle(Tint.paper.color)
                .frame(maxWidth: .infinity, minHeight: 32)
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Tint.paper.color.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
                .dropDestination(for: String.self) { ids, _ in
                    guard let id = ids.first, list.contains(where: { $0.id == id }) else { return false }
                    for changed in BookRules.moved(id, before: nil, in: list) { store.put(changed, in: \.books, action: "moved") }
                    return true
                }
                .accessibilityIdentifier("books.dropLast")
        }
    }

    private func row(_ b: ScanBook) -> some View {
        let typed = BookRules.dives(of: b, in: store.data).count
        let check = BookRules.toCheck(of: b, in: store.data).count
        let done = BookRules.doneSet(b).count
        let finished = BookRules.isFinished(b)
        return Card {
            HStack(alignment: .top, spacing: 8) {
                NavigationLink(value: Route.book(b.id)) {
                    HStack(alignment: .top, spacing: 8) {
                        IconBadge(symbol: finished ? "checkmark.seal.fill" : "books.vertical.fill", tint: finished ? .green : .paper, size: 40)
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text(b.title.isEmpty ? "Logbook" : b.title).font(.headline).foregroundStyle(Tint.paper.color)
                                if !BookRules.years(b).isEmpty { Text(verbatim: BookRules.years(b)).font(.subheadline).foregroundStyle(Look.quiet) }
                            }
                            BookBar(fraction: b.pages > 0 ? Double(done) / Double(b.pages) : 0, tint: finished ? .green : .paper)
                            FactGrid(minimum: 110) {
                                Fact("Pages done", b.pages > 0 ? "\(done) of \(b.pages)" : "\(done)")
                                Fact("Dives typed", Num.count(typed, "dive", "dives"))
                            }
                            if finished { Label("Finished", systemImage: "checkmark.circle.fill").font(.subheadline.weight(.semibold)).foregroundStyle(Tint.green.color) }
                            if check > 0 { HStack(spacing: 6) { ToCheckMark(); Text("\(check)").font(.footnote.weight(.bold)).foregroundStyle(Tint.amber.color) } }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Button { editing = b } label: { Label("Edit", systemImage: "pencil") }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("books.edit")
            }
        }
        .draggable(b.id) { Text(b.title).padding(8).background(Tint.paper.color.opacity(0.3), in: RoundedRectangle(cornerRadius: 8)) }
        .dropDestination(for: String.self) { ids, _ in
            guard let id = ids.first else { return false }
            let list = BookRules.ordered(books, diverID: b.diverID)
            for changed in BookRules.moved(id, before: b.id, in: list) { store.put(changed, in: \.books, action: "moved") }
            return true
        }
        .contextMenu { Button("Remove", role: .destructive) { store.remove(b.id, in: \.books, undoWord: "Logbook") } }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(b.title), \(BookRules.progress(b)), \(Num.count(typed, "dive", "dives")) typed")
        .accessibilityIdentifier("books.row")
    }

    private func add(_ url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let bytes = try? Data(contentsOf: url), let fid = store.addFile(bytes, ext: "pdf", kind: "scan", name: url.deletingPathExtension().lastPathComponent) else {
            store.showToast("That PDF could not be read."); return
        }
        var b = ScanBook()
        b.diverID = store.me?.id ?? ""
        b.title = url.deletingPathExtension().lastPathComponent
        b.fileID = fid
        b.order = BookRules.nextOrder(books, diverID: b.diverID)
        if let u = store.fileURL(fid) { b.pages = PDFPageView.pageCount(u) }
        store.put(b, in: \.books)
        editing = b   // ask at once whose book it is and which years
    }
}

/// How far a book is typed: a coloured bar (green when every page is done).
private struct BookBar: View {
    let fraction: Double
    let tint: Tint
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Look.field)
                Capsule().fill(tint.color).frame(width: fraction > 0 ? max(8, g.size.width * min(fraction, 1)) : 0)
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }
}

/// Title, years and diver of one book; "Remove" keeps the typed dives.
struct BookEditSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State var book: ScanBook
    init(book: ScanBook) { _book = State(initialValue: book) }
    var body: some View {
        FormSheet(title: "Logbook", canSave: !book.title.trimmingCharacters(in: .whitespaces).isEmpty) {
            var b = book
            if let old = store.data.books.first(where: { $0.id == b.id }), old.diverID != b.diverID { b.order = BookRules.nextOrder(store.data.live(store.data.books), diverID: b.diverID) }
            store.put(b, in: \.books)
        } content: {
            Card {
                TextRow("Title", text: $book.title)
                ChoiceRow("Whose logbook", selection: $book.diverID, options: store.data.liveDivers.map { ($0.id, $0.firstName) }, none: nil)
                FieldGrid(minimum: 260) {
                    DayRow("First dive in it (year is enough)", day: $book.firstDay, allowPartial: true)
                    DayRow("Last dive in it (year is enough)", day: $book.lastDay, allowPartial: true)
                    TextRow("First dive number", text: $book.firstNumber)
                    TextRow("Last dive number", text: $book.lastNumber)
                }
                NoteRow("Notes", text: $book.notes)
            }
            Card {
                Button { store.remove(book.id, in: \.books, undoWord: "Logbook"); dismiss() } label: { Label("Remove this logbook", systemImage: "minus.circle.fill") }
                    .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("books.remove")
                Text("The dives typed from it stay in your logbook.").font(.footnote).foregroundStyle(Look.quiet)
            }
        }
    }
}
