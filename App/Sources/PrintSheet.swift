import SwiftUI
import PDFKit
import DiveCore
#if os(iOS)
import UIKit
#endif

/// "Logbook page" is a classic paper logbook page (ruled boxes, room for signature and stamp); "Plain" is clean lines.
enum PrintLook: String, CaseIterable, Identifiable {
    case logbook, plain
    /// 0.10: one dive on one classic page (a dive's own print only).
    case classic
    var id: String { rawValue }
    var title: String { switch self { case .logbook: "Logbook page"; case .plain: "Plain"; case .classic: "Classic page for this dive" } }
    var symbol: String { switch self { case .logbook: "book.closed.fill"; case .plain: "doc.plaintext.fill"; case .classic: "signature" } }
    var tint: Tint { switch self { case .logbook: .marigold; case .plain: .sky; case .classic: .paper } }
    var about: String {
        switch self {
        case .logbook: "Ruled boxes like a paper logbook, with room for a signature and a stamp."
        case .plain: "Clean lines of text, no boxes."
        case .classic: "Number, date, place, depth, time, gas, notes and buddy, with a framed box to sign (the buddy's signature is drawn in when there is one)."
        }
    }
}

/// Asks for the look, makes the PDF page by page, shows the preview with Share PDF and Print.
struct PrintSheet: View {
    let what: PrintWhat
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var look: PrintLook = .logbook
    @State private var working = false
    @State private var progress = ""
    @State private var url: URL?
    @State private var page = 1
    @State private var failed = false
    @State private var job: Task<Void, Never>?

    private var document: PrintDocument {
        let d = store.data
        switch what {
        case .dive(let id): return look == .classic ? ClassicLogRules.document(d, diveID: id, diverID: store.me?.id) : PrintPlan.dive(d, id: id)
        case .year(let y, let who): return PrintPlan.year(d, year: y, diverID: who)
        case .logbook(let who): return PrintPlan.logbook(d, diverID: who)
        case .highlight(let id): return PrintPlan.highlight(d, id: id)
        case .certificates(let who): return PrintPlan.certificates(d, diverID: who)
        case .site(let id): return PrintPlan.site(d, id: id)
        case .career(let who): return PrintPlan.career(d, diverID: who)
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if let url {
                    VStack(spacing: 6) {
                        PDFPageView(url: url, page: $page, singlePage: false).accessibilityIdentifier("print.preview")
                        HStack(spacing: 8) {
                            ShareLink(item: url) { Label("Share PDF", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity) }
                                .buttonStyle(MainButtonStyle()).accessibilityIdentifier("print.share")
                            Button { Self.printPDF(url) } label: { Label("Print", systemImage: "printer").frame(maxWidth: .infinity) }
                                .buttonStyle(MainButtonStyle()).part(.marigold).accessibilityIdentifier("print.print")
                        }
                        .padding(.horizontal, 8).padding(.bottom, 4)
                    }
                    .background(Look.bg)
                } else {
                    Page {
                        Card {
                            Heading(document.title, symbol: "printer")
                            Text("\(Num.grouped(document.pages.count)) page\(document.pages.count == 1 ? "" : "s") on A4, white paper with dark ink.").font(.subheadline).foregroundStyle(Look.quiet)
                        }
                        Card {
                            Heading("Which look?", symbol: "doc.richtext.fill")
                            ForEach(PrintLook.allCases.filter { l in l != .classic || { if case .dive = what { return true } else { return false } }() }) { l in
                                let on = look == l
                                Button { look = l } label: {
                                    HStack(spacing: 8) {
                                        IconBadge(symbol: l.symbol, tint: l.tint, size: 40)
                                        VStack(alignment: .leading, spacing: 0) {
                                            Text(l.title).font(.subheadline.weight(.semibold)).foregroundStyle(l.tint.color)
                                            Text(l.about).font(.footnote).foregroundStyle(Look.quiet)
                                        }
                                        Spacer(minLength: 0)
                                        Image(sign: on ? "checkmark.circle.fill" : "circle").font(.title3).foregroundStyle(l.tint.color)
                                    }
                                    .padding(.horizontal, 6).padding(.vertical, 2)
                                    .frame(minHeight: 40).contentShape(Rectangle())
                                    .background(l.tint.color.opacity(on ? 0.22 : 0), in: RoundedRectangle(cornerRadius: 10))
                                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(l.tint.color, lineWidth: on ? 2 : 1))
                                }.buttonStyle(.plain).accessibilityIdentifier(l == .classic ? "print.logbookPage" : "print.look.\(l.rawValue)")
                                    .accessibilityAddTraits(on ? .isSelected : [])
                            }
                        }
                        if working {
                            Card { HStack(spacing: 8) { ProgressView(); Text(progress).font(.subheadline) } }.accessibilityIdentifier("print.progress")
                        } else if document.pages.isEmpty {
                            Text("There is nothing to print here yet.").font(.subheadline).foregroundStyle(Look.quiet)
                        } else {
                            Button("Make the preview") { make() }.buttonStyle(MainButtonStyle()).accessibilityIdentifier("print.make")
                        }
                        if failed { Text("The PDF could not be made. Nothing was changed.").font(.footnote) }
                    }
                }
            }
            .navigationTitle("Print or share")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #else
            .toolbarBackground(Look.bg, for: .windowToolbar)   // no grey system bars on the deep blue
            .background(Look.bg)
            #endif
            #if os(iOS)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { job?.cancel(); dismiss() }.accessibilityIdentifier("print.cancel") }
                if url != nil { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            }
            #else
            .safeAreaInset(edge: .bottom, spacing: 0) {   // the Mac's own grey button bar replaced by one on the blue
                HStack(spacing: 8) {
                    Spacer()
                    Button("Cancel") { job?.cancel(); dismiss() }.buttonStyle(SmallButtonStyle()).keyboardShortcut(.cancelAction).accessibilityIdentifier("print.cancel")
                    if url != nil { Button("Done") { dismiss() }.buttonStyle(SmallButtonStyle()) }
                }
                .padding(.horizontal, 8).padding(.vertical, 4).background(Look.bg)
            }
            #endif
        }
        .preferredColorScheme(.dark)
        #if os(macOS)
        .frame(minWidth: 620, minHeight: 640)
        #endif
        .onDisappear { job?.cancel() }
    }

    private func make() {
        failed = false; working = true
        let doc = document, look = look
        job = Task {
            let out = FileManager.default.temporaryDirectory.appendingPathComponent(PrintRender.fileName(doc.title))
            let ok = await PrintRender.makePDF(doc, look: look, store: store, to: out) { i, n in progress = "Page \(Num.grouped(i)) of \(Num.grouped(n))" }
            working = false
            if ok { url = out } else if !Task.isCancelled { failed = true }
        }
    }

    static func printPDF(_ url: URL) {
        #if os(macOS)
        guard let doc = PDFDocument(url: url) else { return }
        let info = NSPrintInfo.shared
        doc.printOperation(for: info, scalingMode: .pageScaleDownToFit, autoRotate: true)?.run()
        #else
        let c = UIPrintInteractionController.shared
        let i = UIPrintInfo(dictionary: nil); i.outputType = .general; i.jobName = url.deletingPathExtension().lastPathComponent
        c.printInfo = i; c.printingItem = url
        c.present(animated: true)
        #endif
    }
}

enum PrintRender {
    static let pageSize = CGSize(width: 595, height: 842)   // A4 in points

    static func fileName(_ title: String) -> String {
        let safe = title.map { $0.isLetter || $0.isNumber || $0 == " " ? $0 : "-" }
        return "Dive Log - " + String(safe) + ".pdf"
    }

    /// One page at a time, straight to the file, so a book of 1 000 pages never holds more than one page in memory.
    @MainActor static func makePDF(_ doc: PrintDocument, look: PrintLook, store: Store, to url: URL, progress: (Int, Int) -> Void) async -> Bool {
        var box = CGRect(origin: .zero, size: pageSize)
        try? FileManager.default.removeItem(at: url)
        guard let ctx = CGContext(url as CFURL, mediaBox: &box, nil) else { return false }
        let total = doc.pages.count
        for (i, page) in doc.pages.enumerated() {
            if Task.isCancelled { ctx.closePDF(); try? FileManager.default.removeItem(at: url); return false }
            progress(i + 1, total)
            let view = PrintPageView(page: page, number: i + 1, total: total, title: doc.title, look: look, store: store)
            let r = ImageRenderer(content: view)
            r.proposedSize = ProposedViewSize(pageSize)
            ctx.beginPDFPage(nil)
            r.render { _, draw in draw(ctx) }
            ctx.endPDFPage()
            if i % 4 == 3 { await Task.yield() }
        }
        ctx.closePDF()
        return total > 0
    }
}

// MARK: - The page on paper: white, dark ink. (The deep-blue look is for screens only.)

private enum Ink {
    static let text = Color(red: 0.1, green: 0.1, blue: 0.12)
    static let quiet = Color(red: 0.38, green: 0.4, blue: 0.45)
    static let rule = Color(red: 0.55, green: 0.58, blue: 0.65)
}

struct PrintPageView: View {
    let page: PrintPage
    let number: Int
    let total: Int
    let title: String
    let look: PrintLook
    let store: Store

    var body: some View {
        if look == .classic { classicBody } else { standardBody }
    }

    /// 0.10: the classic logbook page of one dive (see Numbers010Print.swift).
    private var classicBody: some View {
        VStack(alignment: .leading, spacing: 8) {
            Numbers010ClassicPage(page: page, store: store)
            HStack { Text(title).lineLimit(1); Spacer() }
                .font(.system(size: 8)).foregroundStyle(Ink.quiet)
                .padding(.top, 4).overlay(alignment: .top) { Rectangle().fill(Ink.rule).frame(height: 0.5) }
        }
        .padding(36)
        .frame(width: PrintRender.pageSize.width, height: PrintRender.pageSize.height, alignment: .topLeading)
        .background(Color.white)
        .foregroundStyle(Ink.text)
        .environment(\.colorScheme, .light)
    }

    private var standardBody: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(page.blocks.enumerated()), id: \.offset) { _, b in block(b) }
            Spacer(minLength: 0)
            HStack {
                Text(title).lineLimit(1)
                Spacer()
                Text("Page \(number) of \(total)")
            }
            .font(.system(size: 8)).foregroundStyle(Ink.quiet)
            .padding(.top, 4).overlay(alignment: .top) { Rectangle().fill(Ink.rule).frame(height: 0.5) }
        }
        .padding(36)
        .frame(width: PrintRender.pageSize.width, height: PrintRender.pageSize.height, alignment: .topLeading)
        .background(Color.white)
        .foregroundStyle(Ink.text)
        .environment(\.colorScheme, .light)
    }

    @ViewBuilder private func block(_ b: PrintBlock) -> some View {
        switch b.kind {
        case .title:
            VStack(alignment: .leading, spacing: 2) {
                Text(b.heading).font(.system(size: 22, weight: .bold)).lineLimit(2)
                if !b.text.isEmpty { Text(b.text).font(.system(size: 12)).foregroundStyle(Ink.quiet).lineLimit(2) }
            }
            .padding(.bottom, 4)
            .overlay(alignment: .bottom) { Rectangle().fill(Ink.text).frame(height: look == .logbook ? 1.5 : 0.5) }
        case .facts: boxed(b.heading) {
            ForEach(Array(b.rows.enumerated()), id: \.offset) { _, r in
                HStack(alignment: .firstTextBaseline, spacing: 6) { Text(r.label).foregroundStyle(Ink.quiet); Text(r.value).lineLimit(2) }
                    .font(.system(size: 10.5))
                    .overlay(alignment: .bottom) { if look == .logbook { Rectangle().fill(Ink.rule.opacity(0.4)).frame(height: 0.5).offset(y: 2) } }
            }
            if !b.text.isEmpty { Text(b.text).font(.system(size: 10.5)).lineLimit(6) }
        }
        case .paragraph: boxed(b.heading) { Text(b.text).font(.system(size: 11)).lineLimit(look == .logbook && b.heading == "Notes" ? 14 : 48) }
        case .photos: images(b, height: b.heading.isEmpty ? 300 : 150)
        case .sketches: images(b, height: 170)
        case .signatures: boxed(b.heading) {
            HStack(spacing: 10) {
                ForEach(b.fileIDs.prefix(2), id: \.self) { id in PrintImage(id: id, store: store, height: 50) }
                if look == .logbook {
                    ForEach(0..<max(0, 2 - b.fileIDs.count), id: \.self) { _ in Rectangle().stroke(Ink.rule, lineWidth: 0.7).frame(height: 50) }
                    Rectangle().stroke(Ink.rule, style: StrokeStyle(lineWidth: 0.7, dash: [3])).frame(width: 90, height: 50).overlay(Text("Stamp").font(.system(size: 8)).foregroundStyle(Ink.quiet))
                }
            }
        }
        case .entries: boxed(b.heading) {
            ForEach(Array(b.entries.enumerated()), id: \.offset) { _, e in entry(e) }
        }
        case .grid: LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ForEach(Array(b.entries.enumerated()), id: \.offset) { _, e in entry(e, card: true) }
        }
        case .heading: Text(b.heading).font(.system(size: 13, weight: .semibold))
        }
    }

    private func boxed<C: View>(_ heading: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            if !heading.isEmpty { Text(look == .logbook ? heading.uppercased() : heading).font(.system(size: look == .logbook ? 8 : 12, weight: .semibold)).foregroundStyle(look == .logbook ? Ink.quiet : Ink.text) }
            content()
        }
        .padding(look == .logbook ? 6 : 0)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay { if look == .logbook { Rectangle().stroke(Ink.rule, lineWidth: 0.7) } }
    }

    private func entry(_ e: PrintEntry, card: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(e.title).font(.system(size: card ? 12 : 11, weight: .semibold)).lineLimit(2)
            if !e.subtitle.isEmpty { Text(e.subtitle).font(.system(size: 10)).foregroundStyle(Ink.quiet).lineLimit(2) }
            ForEach(Array(e.rows.enumerated()), id: \.offset) { _, r in
                HStack(spacing: 4) { Text(r.label).foregroundStyle(Ink.quiet); Text(r.value).lineLimit(1) }.font(.system(size: 9.5))
            }
            if !e.text.isEmpty { Text(e.text).font(.system(size: 9.5)).lineLimit(4).padding(.top, 1) }
        }
        .padding(card || look == .logbook ? 6 : 2)
        .frame(maxWidth: .infinity, minHeight: card ? 70 : 0, alignment: .topLeading)
        .overlay { if card || look == .logbook { Rectangle().stroke(Ink.rule, lineWidth: 0.7) } }
    }

    private func images(_ b: PrintBlock, height: CGFloat) -> some View {
        boxed(b.heading) {
            HStack(spacing: 6) { ForEach(b.fileIDs, id: \.self) { PrintImage(id: $0, store: store, height: height) } }
        }
    }
}

/// A picture from a kept file, drawn for paper; nothing is drawn when the file has not reached this device.
private struct PrintImage: View {
    let id: String
    let store: Store
    let height: CGFloat
    var body: some View {
        if let ref = store.data.file(id), let url = store.fileURL(id), let cg = Pictures.thumbnail(url: url, ext: ref.ext, side: 220) {
            Image(decorative: cg, scale: 1).resizable().scaledToFit().frame(maxWidth: .infinity, maxHeight: height)
        } else {
            Text("Picture not on this device yet").font(.system(size: 8)).foregroundStyle(Ink.quiet).frame(maxWidth: .infinity, minHeight: 20)
        }
    }
}
