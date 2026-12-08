import SwiftUI
import DiveCore

// Item 23: "Make a booklet" — a PDF on A4 pages: cover, story, map, photos (two to a page), dives as a table, journal.
// Pages are drawn with SwiftUI and written by ImageRenderer into one PDF context; nothing about the highlight changes.

private struct Booklet010Image: @unchecked Sendable { let image: CGImage? }

private enum Booklet010 {
    static let w: CGFloat = 595, h: CGFloat = 842      // A4 in points
    static let margin: CGFloat = 44
    static let ink = Color(red: 0.08, green: 0.12, blue: 0.2)
    static let accent = Color(red: 0.12, green: 0.32, blue: 0.75)
    static let quiet = Color(red: 0.4, green: 0.45, blue: 0.52)
}

/// One page of the booklet: fixed A4 size, white, a small footer with the title and the page number.
private struct Booklet010Page<Content: View>: View {
    let title: String
    let number: Int
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            content
            Spacer(minLength: 0)
            HStack {
                Text(verbatim: title).lineLimit(1)
                Spacer()
                Text(verbatim: "\(number)")
            }
            .font(.system(size: 9)).foregroundStyle(Booklet010.quiet)
        }
        .padding(Booklet010.margin)
        .frame(width: Booklet010.w, height: Booklet010.h, alignment: .topLeading)
        .background(Color.white)
        .foregroundStyle(Booklet010.ink)
        .environment(\.colorScheme, .light)
    }
}

struct Story010BookletCard: View {
    @EnvironmentObject var store: Store
    let highlightID: String
    @State private var making = false
    @State private var result: URL?
    @State private var note = ""

    var body: some View {
        Card {
            Heading("Booklet", symbol: "doc.richtext")
            Text("A PDF on A4 pages: cover, the story, the map, the photos, the dives as a table and the journal.").font(.footnote).foregroundStyle(Look.quiet)
            if making {
                ProgressView("Making the booklet …").font(.footnote)
            } else {
                Button { Task { await make() } } label: { Label(result == nil ? "Make a booklet" : "Make it again", systemImage: "doc.richtext") }
                    .buttonStyle(MainButtonStyle()).accessibilityIdentifier("highlight.booklet")
            }
            if let result, !making {
                ShareLink(item: result) { Label("Share or save the booklet", systemImage: "square.and.arrow.up") }
                    .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("highlight.booklet.share")
            }
            if !note.isEmpty { Text(verbatim: note).font(.footnote).foregroundStyle(Tint.amber.color) }
        }
        .part(.marigold)
    }

    @MainActor private func make() async {
        guard let h = store.data.highlights.first(where: { $0.id == highlightID && !$0.isRemoved }) else { return }
        making = true; note = ""; result = nil
        defer { making = false }
        let data = store.data
        let files = h.fileIDs.compactMap { data.file($0) }
        let maps = files.filter { StoryRules.fileKind($0) == "map" }
        let photoRefs = Array(files.filter { StoryRules.fileKind($0) == "media" }.prefix(40))
        let dives = h.diveIDs.compactMap { data.dive($0) }.sorted { DiveOrder.key($0) < DiveOrder.key($1) }
        let journal = h.journal.sorted { StoryRules.dayKey($0.day) < StoryRules.dayKey($1.day) }
        let me = store.me?.id ?? ""

        // Pictures are read off the main thread, scaled down (a booklet is not a print master).
        var wanted: [(id: String, url: URL, ext: String, side: CGFloat)] = []
        var waiting = 0
        for (f, side) in ([h.coverFileID].compactMap { data.file($0) }.map { ($0, CGFloat(500)) }) + maps.prefix(1).map({ ($0, CGFloat(520)) }) + photoRefs.map({ ($0, CGFloat(330)) }) {
            if store.files.isWaitingForCloud(f.fileName) { waiting += 1; continue }
            wanted.append((f.id, store.files.url(f.fileName), f.ext, side))
        }
        let jobs = wanted
        let loaded: [String: Booklet010Image] = await Task.detached(priority: .userInitiated) {
            var out: [String: Booklet010Image] = [:]
            for j in jobs where out[j.id] == nil { out[j.id] = Booklet010Image(image: Pictures.thumbnail(url: j.url, ext: j.ext, side: j.side)) }
            return out
        }.value
        func img(_ id: String) -> CGImage? { loaded[id]?.image }

        // The pages.
        var pages: [AnyView] = []
        let title = h.title.isEmpty ? "Highlight" : h.title
        func add<C: View>(_ c: @escaping () -> C) { let n = pages.count + 1; pages.append(AnyView(Booklet010Page(title: title, number: n, content: c))) }

        let kind = HighlightKind(rawValue: h.kind)?.title ?? "Highlight"
        let when = h.day.isEmpty ? "" : Day.shown(h.day)
        add {
            VStack(alignment: .leading, spacing: 14) {
                if let c = img(h.coverFileID) {
                    Image(decorative: c, scale: 1).resizable().scaledToFill().frame(height: 400).frame(maxWidth: .infinity).clipped().clipShape(RoundedRectangle(cornerRadius: 8))
                } else {
                    RoundedRectangle(cornerRadius: 8).fill(Booklet010.accent).frame(height: 160)
                }
                Text(verbatim: title).font(.system(size: 32, weight: .bold))
                if !h.subtitle.isEmpty { Text(verbatim: h.subtitle).font(.system(size: 16)).foregroundStyle(Booklet010.quiet) }
                Text(verbatim: [kind, when].filter { !$0.isEmpty }.joined(separator: " · ")).font(.system(size: 12, weight: .semibold)).foregroundStyle(Booklet010.accent)
            }
        }
        if !h.story.isEmpty {
            for (i, chunk) in Story010.paginate(h.story, maxChars: 3000).enumerated() {
                add {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(verbatim: i == 0 ? "The story" : "The story, continued").font(.system(size: 18, weight: .bold)).foregroundStyle(Booklet010.accent)
                        Text(verbatim: chunk).font(.system(size: 11)).lineSpacing(3)
                    }
                }
            }
        }
        if let m = maps.first, let c = img(m.id) {
            add {
                VStack(alignment: .leading, spacing: 8) {
                    Text("The map").font(.system(size: 18, weight: .bold)).foregroundStyle(Booklet010.accent)
                    Image(decorative: c, scale: 1).resizable().scaledToFit().frame(maxWidth: .infinity)
                    if !m.caption.isEmpty { Text(verbatim: m.caption).font(.system(size: 10)).foregroundStyle(Booklet010.quiet) }
                }
            }
        }
        let shownPhotos = photoRefs.filter { img($0.id) != nil }
        for (i, pair) in stride(from: 0, to: shownPhotos.count, by: 2).map({ Array(shownPhotos[$0..<min($0 + 2, shownPhotos.count)]) }).enumerated() {
            add {
                VStack(alignment: .leading, spacing: 10) {
                    if i == 0 { Text("Photos").font(.system(size: 18, weight: .bold)).foregroundStyle(Booklet010.accent) }
                    ForEach(pair) { f in
                        VStack(alignment: .leading, spacing: 3) {
                            if let c = img(f.id) { Image(decorative: c, scale: 1).resizable().scaledToFit().frame(maxWidth: .infinity).frame(height: i == 0 ? 330 : 360) }
                            if !f.caption.isEmpty { Text(verbatim: f.caption).font(.system(size: 10)).foregroundStyle(Booklet010.quiet) }
                        }
                    }
                }
            }
        }
        if !dives.isEmpty {
            let rowsPerPage = 32
            for (i, chunk) in stride(from: 0, to: dives.count, by: rowsPerPage).map({ Array(dives[$0..<min($0 + rowsPerPage, dives.count)]) }).enumerated() {
                add {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: i == 0 ? "The dives" : "The dives, continued").font(.system(size: 18, weight: .bold)).foregroundStyle(Booklet010.accent)
                        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 5) {
                            GridRow {
                                ForEach(["Day", "Place", "Max depth", "Time"], id: \.self) { Text($0).font(.system(size: 9, weight: .bold)).foregroundStyle(Booklet010.quiet) }
                            }
                            ForEach(chunk) { d in
                                let part = data.part(d, me) ?? d.parts.first
                                GridRow {
                                    Text(verbatim: d.day.isEmpty ? "–" : Day.shown(d.day))
                                    Text(verbatim: data.placeName(d)).lineLimit(1)
                                    Text(verbatim: (part?.maxDepth ?? 0) > 0 ? Num.text(part!.maxDepth) + " m" : "–")
                                    Text(verbatim: (part?.minutes ?? 0) > 0 ? Num.minutes(part!.minutes) : "–")
                                }
                                .font(.system(size: 10))
                            }
                        }
                    }
                }
            }
        }
        if !journal.isEmpty {
            // Entries fill a page until its budget is used; a long entry carries on the next page.
            var blocks: [(day: String, text: String)] = []
            for e in journal { for p in Story010.paginate(e.text, maxChars: 2400) { blocks.append((e.day, p)) } }
            var groups: [[(day: String, text: String)]] = [], cur: [(day: String, text: String)] = [], used = 0
            for b in blocks {
                let cost = b.text.count + 140
                if used + cost > 2900, !cur.isEmpty { groups.append(cur); cur = []; used = 0 }
                cur.append(b); used += cost
            }
            if !cur.isEmpty { groups.append(cur) }
            for (i, g) in groups.enumerated() {
                add {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(verbatim: i == 0 ? "The journal" : "The journal, continued").font(.system(size: 18, weight: .bold)).foregroundStyle(Booklet010.accent)
                        ForEach(Array(g.enumerated()), id: \.offset) { _, b in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: b.day.isEmpty ? "Day not said" : Day.shown(b.day)).font(.system(size: 10, weight: .bold)).foregroundStyle(Booklet010.accent)
                                Text(verbatim: b.text).font(.system(size: 11)).lineSpacing(2)
                            }
                        }
                    }
                }
            }
        }

        // Written into one PDF, one A4 page after the other.
        let safe = title.components(separatedBy: CharacterSet(charactersIn: "/\\:?*\"<>|")).joined(separator: " ").trimmingCharacters(in: .whitespaces)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Booklet \(safe).pdf")
        try? FileManager.default.removeItem(at: url)
        var box = CGRect(x: 0, y: 0, width: Booklet010.w, height: Booklet010.h)
        guard let pdf = CGContext(url as CFURL, mediaBox: &box, nil) else { note = "The booklet could not be made."; return }
        for p in pages {
            let r = ImageRenderer(content: p)
            r.proposedSize = ProposedViewSize(width: Booklet010.w, height: Booklet010.h)
            r.render { _, draw in
                pdf.beginPDFPage(nil)
                draw(pdf)
                pdf.endPDFPage()
            }
        }
        pdf.closePDF()
        result = url
        var said = [Num.count(pages.count, "page", "pages")]
        if waiting > 0 { said.append("\(Num.count(waiting, "picture", "pictures")) still coming from iCloud left out") }
        if h.fileIDs.compactMap({ data.file($0) }).filter({ StoryRules.fileKind($0) == "media" }).count > 40 { said.append("the first 40 photos") }
        note = "Ready: " + said.joined(separator: ", ") + "."
    }
}
