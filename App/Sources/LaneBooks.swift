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
                Text(BookRules.totalLine(books, in: store.data)).font(.headline).accessibilityIdentifier("books.total")
                Button { importing = true } label: { Label("Add a scanned logbook", systemImage: "plus") }
                    .buttonStyle(MainButtonStyle()).accessibilityIdentifier("books.add")
                #if os(macOS)
                Text("You can also drop a PDF on this page.").font(.footnote).foregroundStyle(Look.quiet)
                #endif
                if books.count > 1 { Text("Touch and hold a book, then drag it to where it should stand.").font(.footnote).foregroundStyle(Look.quiet) }
            }
            if books.isEmpty {
                EmptyInvite(symbol: "books.vertical", title: "Add your first scanned logbook, then type its dives with the page beside the fields.", button: "Add a scanned logbook") { importing = true }
            }
            ForEach(store.data.liveDivers) { diver in
                let list = BookRules.ordered(books, diverID: diver.id)
                if !list.isEmpty {
                    Heading("\(diver.firstName)'s logbooks", symbol: "book.closed")
                    LazyVStack(spacing: 8) { ForEach(list) { row($0) }; lastSpot(list, diverID: diver.id) }
                }
            }
            // Books whose diver is gone or not set: never hidden.
            let known = Set(store.data.liveDivers.map(\.id))
            let loose = books.filter { !known.contains($0.diverID) }
            if !loose.isEmpty {
                Heading("Not given to a diver", symbol: "book.closed")
                LazyVStack(spacing: 8) { ForEach(loose) { row($0) } }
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
            Text("Drop here to put a book last").font(.footnote).foregroundStyle(Look.quiet)
                .frame(maxWidth: .infinity, minHeight: 32)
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
        return Card {
            HStack(alignment: .top, spacing: 8) {
                NavigationLink(value: Route.book(b.id)) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(b.title.isEmpty ? "Logbook" : b.title).font(.headline)
                        if !BookRules.years(b).isEmpty { Text(verbatim: BookRules.years(b)).font(.subheadline).foregroundStyle(Look.quiet) }
                        HStack(spacing: 6) {
                            if BookRules.isFinished(b) { Image(systemName: "checkmark.circle.fill") }
                            Text(BookRules.progress(b))
                        }.font(.subheadline)
                        Text("\(Num.count(typed, "dive", "dives")) typed").font(.subheadline)
                        if check > 0 { HStack(spacing: 4) { ToCheckMark(word: false); Text("\(check) to check") }.font(.footnote) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Button("Edit") { editing = b }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("books.edit")
            }
        }
        .draggable(b.id) { Text(b.title).padding(8).background(Look.field, in: RoundedRectangle(cornerRadius: 8)) }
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
                DayRow("First dive in it (year is enough)", day: $book.firstDay, allowPartial: true)
                DayRow("Last dive in it (year is enough)", day: $book.lastDay, allowPartial: true)
                TextRow("First dive number", text: $book.firstNumber)
                TextRow("Last dive number", text: $book.lastNumber)
                NoteRow("Notes", text: $book.notes)
            }
            Card {
                Button("Remove this logbook") { store.remove(book.id, in: \.books, undoWord: "Logbook"); dismiss() }
                    .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("books.remove")
                Text("The dives typed from it stay in your logbook.").font(.footnote).foregroundStyle(Look.quiet)
            }
        }
    }
}
