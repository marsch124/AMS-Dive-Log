import SwiftUI
import DiveCore

/// The typing desk: the scanned page beside the fields. Wide screens put the page left and the fields right;
/// on iPhone the page is on top (about 40 % of the height) and the fields below.
struct BookPage: View {
    let bookID: String
    @EnvironmentObject var store: Store
    @State private var page = 1
    @State private var started = false
    @State private var editingID: String?
    @State private var tab = 0   // 0 typing, 1 to check

    private var book: ScanBook? { store.data.books.first { $0.id == bookID && !$0.isRemoved } }

    var body: some View {
        Group {
            if let book { desk(book) } else { Page { EmptyInvite(symbol: "book.closed", title: "This logbook is gone.") } }
        }
        .background(Look.bg)
        .navigationTitle(book?.title ?? "Logbook")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .onAppear {
            guard !started, let book else { return }
            started = true
            page = BookRules.reopenPage(book)
        }
        .onChange(of: page) { _, new in
            // Remember where he stopped, so the next evening opens on this page.
            guard var b = book, b.lastPage != new else { return }
            b.lastPage = new
            store.put(b, in: \.books, action: "page")
        }
    }

    private func desk(_ book: ScanBook) -> some View {
        GeometryReader { geo in
            if geo.size.width >= 700 {
                HStack(spacing: 8) {
                    VStack(spacing: 6) { stepper(book); scan(book) }.frame(width: geo.size.width * 0.5)
                    fields(book)
                }.padding(8)
            } else {
                VStack(spacing: 6) {
                    stepper(book)
                    scan(book).frame(height: geo.size.height * 0.4)
                    fields(book)
                }.padding(.horizontal, 8)
            }
        }
    }

    // MARK: The scanned page

    @ViewBuilder private func scan(_ book: ScanBook) -> some View {
        if let url = store.fileURL(book.fileID), FileManager.default.fileExists(atPath: url.path) {
            // One PDF view stays alive for the whole book, so the zoom is kept when a dive is saved.
            PDFPageView(url: url, page: $page)
                .background(Look.card, in: RoundedRectangle(cornerRadius: 12))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .accessibilityIdentifier("book.scan")
        } else {
            Card { Text("Still coming from iCloud. The page shows when the file has arrived.").font(.subheadline) }
        }
    }

    private func stepper(_ book: ScanBook) -> some View {
        let done = BookRules.doneSet(book).contains(page)
        return VStack(spacing: 6) {
            HStack(spacing: 6) {
                Button { go(page - 1, book) } label: { Label("Previous", systemImage: "chevron.left") }
                    .buttonStyle(SmallButtonStyle()).disabled(page <= 1)
                    .keyboardShortcut(.leftArrow, modifiers: [.option, .command]).accessibilityIdentifier("book.prev")
                Text("Page \(page) of \(book.pages)").font(.headline).frame(maxWidth: .infinity).accessibilityIdentifier("book.pageLabel")
                Button { go(page + 1, book) } label: { Label("Next", systemImage: "chevron.right") }
                    .buttonStyle(SmallButtonStyle()).disabled(page >= book.pages)
                    .keyboardShortcut(.rightArrow, modifiers: [.option, .command]).accessibilityIdentifier("book.next")
            }
            HStack(spacing: 6) {
                Button { toggleDone(book) } label: { Label(done ? "Page done" : "Mark page done", systemImage: done ? "checkmark.circle.fill" : "circle") }
                    .buttonStyle(SmallButtonStyle()).keyboardShortcut(.return, modifiers: [.option, .command]).accessibilityIdentifier("book.done")
                Button { if let n = BookRules.nextPageNotDone(after: page, in: book) { go(n, book) } else { store.showToast("Every page is done") } } label: { Label("Next page not done", systemImage: "forward.end") }
                    .buttonStyle(SmallButtonStyle()).keyboardShortcut(.downArrow, modifiers: [.option, .command]).accessibilityIdentifier("book.nextNotDone")
            }
            #if os(macOS)
            Text("Keys: ⌥⌘← previous page, ⌥⌘→ next page, ⌥⌘↓ next page not done, ⌥⌘Return page done.").font(.footnote).foregroundStyle(Look.quiet)
            #endif
        }
    }

    private func go(_ p: Int, _ book: ScanBook) { page = min(max(p, 1), max(book.pages, 1)); editingID = nil }

    private func toggleDone(_ book: ScanBook) {
        var b = book
        if BookRules.doneSet(b).contains(page) { b.pagesDone.removeAll { $0 == page } } else { b.pagesDone.append(page) }
        store.put(b, in: \.books, action: "page done")
        if BookRules.doneSet(b).contains(page), let n = BookRules.nextPageNotDone(after: page, in: b) { go(n, b) }
    }

    // MARK: The fields side

    private func fields(_ book: ScanBook) -> some View {
        let check = BookRules.toCheck(of: book, in: store.data)
        return ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Picker("", selection: $tab) {
                    Text("Typing").tag(0)
                    Text("To check (\(check.count))").tag(1)
                }.pickerStyle(.segmented).labelsHidden().accessibilityIdentifier("book.tab")
                if tab == 0 { typing(book) } else { toCheckList(book, check) }
            }
            .padding(.vertical, 2)
        }
        .foregroundStyle(Look.text)
    }

    @ViewBuilder private func typing(_ book: ScanBook) -> some View {
        let onPage = BookRules.dives(of: book, page: page, in: store.data)
        Card {
            Heading("Dives typed from this page", symbol: "list.number")
            if onPage.isEmpty { Text("None yet. Type the first dive below.").font(.subheadline).foregroundStyle(Look.quiet) }
            ForEach(onPage) { d in
                Button { editingID = d.id } label: { diveLine(d, book) }.buttonStyle(.plain).accessibilityIdentifier("book.dive")
            }
            if !onPage.isEmpty { Text("Tap a dive to change it.").font(.footnote).foregroundStyle(Look.quiet) }
        }
        if let id = editingID, store.data.dive(id) != nil {
            Card {
                HStack { Heading("Change this dive", symbol: "pencil"); Spacer(); Button("New dive instead") { editingID = nil }.buttonStyle(SmallButtonStyle()) }
            }
            DiveEditor(diveID: id, embedded: true, onSaved: { saved(book, $0) }).id("edit-\(id)")
        } else {
            // The editor stays when he steps to another page (typing survives); it saves the dive on the page shown at Save.
            DiveEditor(scan: scanRef(book), forDiverID: book.diverID, embedded: true, onSaved: { saved(book, $0) }).id("new-\(book.id)")
        }
    }

    private func scanRef(_ book: ScanBook) -> ScanRef { var r = ScanRef(); r.bookID = book.id; r.page = page; return r }

    private func saved(_ book: ScanBook, _ id: String) {
        let number = store.data.dive(id).flatMap { store.data.part($0, book.diverID)?.number } ?? ""
        store.showToast(number.isEmpty ? "Dive saved" : "Dive \(number) saved")
        editingID = nil
    }

    private func diveLine(_ d: Dive, _ book: ScanBook) -> some View {
        let part = store.data.part(d, book.diverID)
        return HStack(spacing: 8) {
            Text("Dive \(part?.number ?? "")").font(.subheadline.bold())
            Text(Day.shown(d.day)).font(.subheadline)
            Text(store.data.placeName(d)).font(.subheadline).foregroundStyle(Look.quiet).lineLimit(1)
            if let m = part?.maxDepth, m > 0 { Text("\(Num.text(m)) m max depth").font(.footnote) }
            if !d.meta.toCheck.isEmpty { ToCheckMark() }
            Spacer(minLength: 0)
        }
        .frame(minHeight: 44).contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func toCheckList(_ book: ScanBook, _ list: [Dive]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if list.isEmpty {
                EmptyInvite(symbol: "checkmark.circle", title: "Nothing to check in this book.")
            }
            ForEach(list) { d in
                Card {
                    diveLine(d, book)
                    Text("Page \(d.scan.page)").font(.footnote).foregroundStyle(Look.quiet)
                    Flow { ForEach(d.meta.toCheck, id: \.self) { Text($0).font(.footnote).padding(.horizontal, 8).padding(.vertical, 3).overlay(Capsule().stroke(Look.line, lineWidth: 1)) } }
                    HStack(spacing: 8) {
                        Button("Open beside its page") { page = min(max(d.scan.page, 1), max(book.pages, 1)); editingID = d.id; tab = 0 }
                            .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("book.openCheck")
                        Button("Checked") { store.markChecked(d.id, in: \.dives) }
                            .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("book.checked")
                    }
                }
            }
        }
    }
}
