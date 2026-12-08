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
    // 0.10 (42, 43): the scan follows the number being typed; date and depth read there are offered.
    @AppStorage("bookFollow") private var follow = true
    @State private var typedNumber = ""
    @State private var focus: [Double]?
    @State private var found: ScanSuggestion?
    @State private var handOver: ScanSuggestion?
    @State private var followStatus = ""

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
            VStack(alignment: .leading, spacing: 4) {
                BookFollowBar(follow: $follow, status: followStatus, suggestion: found) { handOver = found; found = nil }
                FocusPDFView(url: url, page: $page, focus: follow ? focus : nil)
                .background(Look.card, in: RoundedRectangle(cornerRadius: 12))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .accessibilityIdentifier("book.scan")
            }
            .task(id: "\(page)#\(typedNumber)#\(follow)") { await findDive(url: url, book: book) }
        } else {
            Card { Label("Still coming from iCloud. The page shows when the file has arrived.", systemImage: "icloud.and.arrow.down.fill").font(.subheadline).foregroundStyle(Tint.sky.color) }
        }
    }

    private func stepper(_ book: ScanBook) -> some View {
        let done = BookRules.doneSet(book).contains(page)
        return VStack(spacing: 6) {
            HStack(spacing: 6) {
                Button { go(page - 1, book) } label: { Label("Previous", systemImage: "chevron.left").frame(maxWidth: .infinity) }
                    .buttonStyle(SmallButtonStyle()).part(.sky).disabled(page <= 1)
                    .keyboardShortcut(.leftArrow, modifiers: [.option, .command]).accessibilityIdentifier("book.prev")
                Text("Page \(page) of \(book.pages)").font(.headline).foregroundStyle(Tint.paper.color).lineLimit(1).minimumScaleFactor(0.8).accessibilityIdentifier("book.pageLabel")
                Button { go(page + 1, book) } label: { Label("Next", systemImage: "chevron.right").frame(maxWidth: .infinity) }
                    .buttonStyle(SmallButtonStyle()).part(.sky).disabled(page >= book.pages)
                    .keyboardShortcut(.rightArrow, modifiers: [.option, .command]).accessibilityIdentifier("book.next")
            }
            HStack(spacing: 6) {
                Button { toggleDone(book) } label: { Label(done ? "Page done" : "Mark page done", systemImage: done ? "checkmark.circle.fill" : "circle").frame(maxWidth: .infinity) }
                    .buttonStyle(SmallButtonStyle()).part(.green).keyboardShortcut(.return, modifiers: [.option, .command]).accessibilityIdentifier("book.done")
                Button { if let n = BookRules.nextPageNotDone(after: page, in: book) { go(n, book) } else { store.showToast("Every page is done") } } label: { Label("Next page not done", systemImage: "forward.end.fill").frame(maxWidth: .infinity) }
                    .buttonStyle(SmallButtonStyle()).part(.orange).keyboardShortcut(.downArrow, modifiers: [.option, .command]).accessibilityIdentifier("book.nextNotDone")
            }
            #if os(macOS)
            Label("Keys: ⌥⌘← previous page, ⌥⌘→ next page, ⌥⌘↓ next page not done, ⌥⌘Return page done.", systemImage: "keyboard.fill").font(.footnote).foregroundStyle(Tint.paper.color)
            #endif
        }
    }

    /// Finds the typed number on the page; zooms to that dive and reads its date and depth. Says plainly when it cannot.
    private func findDive(url: URL, book: ScanBook) async {
        guard follow else { focus = nil; found = nil; followStatus = ""; return }
        let n = typedNumber.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { focus = nil; found = nil; followStatus = "Type the dive number and the page zooms to it."; return }
        followStatus = "Looking for dive \(n) on this page …"
        let lines = await BookScanText.lines(url: url, page: page)
        guard let band = BookScanRules.band(forNumber: n, in: lines) else {
            focus = nil; found = nil
            followStatus = lines.isEmpty ? "No handwriting could be read on this page: the whole page is shown." : "Dive \(n) is not readable on this page: the whole page is shown."
            return
        }
        focus = band
        followStatus = "Showing dive \(n). Pinch to see more."
        let s = BookScanRules.suggest(from: BookScanRules.lines(in: band, of: lines), bookYear: Int(book.firstDay.prefix(4)))
        let suggestion = ScanSuggestion(day: s.day, depth: s.depth, minutes: s.minutes)
        found = suggestion.isEmpty ? nil : suggestion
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
                HStack(spacing: 6) {
                    tabButton("Typing", symbol: "keyboard.fill", tag: 0, tint: .paper)
                    tabButton("To check (\(check.count))", symbol: "questionmark.circle.fill", tag: 1, tint: .amber)
                }
                .accessibilityElement(children: .contain).accessibilityIdentifier("book.tab")
                if tab == 0 { typing(book) } else { toCheckList(book, check) }
            }
            .padding(.vertical, 2)
        }
        .foregroundStyle(Look.text)
    }

    /// The typing / to-check switch: the chosen side is full colour, the other an outline.
    private func tabButton(_ title: String, symbol: String, tag: Int, tint: Tint) -> some View {
        let on = tab == tag
        return Button { tab = tag } label: {
            Label(title, systemImage: symbol).font(.subheadline.weight(.semibold))
                .foregroundStyle(on ? tint.ink : tint.color)
                .frame(maxWidth: .infinity, minHeight: 36)
                .background(on ? tint.color : tint.color.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(tint.color, lineWidth: 1.5))
                .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    @ViewBuilder private func typing(_ book: ScanBook) -> some View {
        let onPage = BookRules.dives(of: book, page: page, in: store.data)
        Card {
            Heading("Dives typed from this page", symbol: "list.number")
            if onPage.isEmpty { Label("None yet. Type the first dive below.", systemImage: "arrow.down.circle.fill").font(.subheadline).foregroundStyle(Tint.paper.color) }
            ForEach(onPage) { d in
                Button { editingID = d.id } label: { diveLine(d, book) }.buttonStyle(.plain).accessibilityIdentifier("book.dive")
            }
            if !onPage.isEmpty { Label("Tap a dive to change it.", systemImage: "hand.tap.fill").font(.footnote).foregroundStyle(Tint.paper.color) }
        }
        if let id = editingID, store.data.dive(id) != nil {
            Card {
                HStack { Heading("Change this dive", symbol: "pencil"); Spacer(); Button { editingID = nil } label: { Label("New dive instead", systemImage: "plus") }.buttonStyle(SmallButtonStyle()) }
            }
            DiveEditor(diveID: id, embedded: true, onSaved: { saved(book, $0) }, typedNumber: $typedNumber, suggestion: $handOver).id("edit-\(id)")
        } else {
            // The editor stays when he steps to another page (typing survives); it saves the dive on the page shown at Save.
            DiveEditor(scan: scanRef(book), forDiverID: book.diverID, embedded: true, onSaved: { saved(book, $0) }, typedNumber: $typedNumber, suggestion: $handOver).id("new-\(book.id)")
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
            IconBadge(symbol: "water.waves", tint: .royal, size: 36)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text("Dive \(part?.number ?? "")").font(.subheadline.bold())
                    WaterDot(water: d.water)
                    if !d.meta.toCheck.isEmpty { ToCheckMark() }
                }
                HStack(spacing: 6) {
                    Text(Day.shown(d.day)).font(.footnote)
                    Text(store.data.placeName(d)).font(.footnote).foregroundStyle(Look.quiet).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            if let m = part?.maxDepth, m > 0 { Text("\(Num.text(m)) m max depth").font(.footnote.weight(.semibold)).foregroundStyle(Tint.sky.color) }
        }
        .frame(minHeight: 40).contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    /// The number a NEW dive typed in this book should start with: the highest number among THIS book's dives plus one;
    /// when the book has none yet, the book's own first dive number, else empty. (Not wired: the shared dive editor picks the
    /// starting number itself — see the report.)
    static func startNumber(for book: ScanBook, in data: AppData) -> String {
        let used = BookRules.dives(of: book, in: data).compactMap { d in data.part(d, book.diverID).flatMap { Int($0.number.trimmingCharacters(in: .whitespaces)) } }
        if let top = used.max() { return String(top + 1) }
        return book.firstNumber.trimmingCharacters(in: .whitespaces)
    }

    private func toCheckList(_ book: ScanBook, _ list: [Dive]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if list.isEmpty {
                EmptyInvite(symbol: "checkmark.circle", title: "Nothing to check in this book.")
            }
            ForEach(list) { d in
                Card {
                    diveLine(d, book)
                    Label("Page \(d.scan.page)", systemImage: "doc.text.image.fill").font(.footnote.weight(.semibold)).foregroundStyle(Tint.paper.color)
                    Flow { ForEach(d.meta.toCheck, id: \.self) { Text($0).font(.footnote).foregroundStyle(Tint.amber.color).padding(.horizontal, 8).padding(.vertical, 3).overlay(Capsule().stroke(Tint.amber.color, lineWidth: 1)) } }
                    HStack(spacing: 6) {
                        Button { page = min(max(d.scan.page, 1), max(book.pages, 1)); editingID = d.id; tab = 0 } label: { Label("Open beside its page", systemImage: "rectangle.split.2x1.fill").frame(maxWidth: .infinity) }
                            .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("book.openCheck")
                        Button { store.markChecked(d.id, in: \.dives) } label: { Label("Checked", systemImage: "checkmark.circle.fill").frame(maxWidth: .infinity) }
                            .buttonStyle(SmallButtonStyle()).part(.green).accessibilityIdentifier("book.checked")
                    }
                }
            }
        }
    }
}
