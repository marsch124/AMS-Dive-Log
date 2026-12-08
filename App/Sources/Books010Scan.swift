import SwiftUI
import PDFKit
import Vision
import DiveCore

// 0.10 (42, 43): the scan follows the dive being typed (found by its handwritten number), and the date and depth
// written there are offered as a suggestion. Text recognition runs on this device only; nothing leaves it.

/// Date, depth and time read from the scan for one dive. He presses "Use" to put them in the empty fields.
struct ScanSuggestion: Equatable {
    var day: String
    var depth: Double?
    var minutes: Double?
    var isEmpty: Bool { day.isEmpty && depth == nil && minutes == nil }
}

/// Reads the text lines of one PDF page once and keeps them for the session (reading takes a second or two).
@MainActor enum BookScanText {
    private static var cache: [String: [ScanLine]] = [:]

    static func lines(url: URL, page: Int) async -> [ScanLine] {
        let key = url.path + "#\(page)"
        if let hit = cache[key] { return hit }
        let found = await Task.detached(priority: .userInitiated) { () -> [ScanLine] in
            guard let doc = PDFDocument(url: url), page >= 1, page <= doc.pageCount, let p = doc.page(at: page - 1) else { return [] }
            let box = p.bounds(for: .cropBox)
            let long: CGFloat = 2200
            let scale = long / max(box.width, box.height)
            let picture = p.thumbnail(of: CGSize(width: box.width * scale, height: box.height * scale), for: .cropBox)
            #if os(macOS)
            guard let cg = picture.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return [] }
            #else
            guard let cg = picture.cgImage else { return [] }
            #endif
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = false   // handwriting and numbers: never "correct" 32,4 m into a word
            request.recognitionLanguages = ["sv-SE", "en-US"]
            do { try VNImageRequestHandler(cgImage: cg, options: [:]).perform([request]) } catch { return [] }
            return (request.results ?? []).compactMap { r in
                guard let text = r.topCandidates(1).first?.string else { return nil }
                let b = r.boundingBox   // Vision: fractions from the BOTTOM-left
                return ScanLine(text: text, x: b.minX, y: 1 - b.maxY, w: b.width, h: b.height)
            }
        }.value
        cache[key] = found
        return found
    }
}

/// The scanned page, which zooms to `focus` (x, y, width, height as fractions of the page from its top-left corner)
/// when it is set, and shows the whole page when it is nil. Pinch and scroll work as always.
struct FocusPDFView: View {
    let url: URL
    @Binding var page: Int
    var focus: [Double]?
    var body: some View { FocusPDFRep(url: url, page: page, focus: focus) }
}

#if os(macOS)
private struct FocusPDFRep: NSViewRepresentable {
    let url: URL; let page: Int; let focus: [Double]?
    func makeCoordinator() -> ScanFocusKeeper { ScanFocusKeeper() }
    func makeNSView(context: Context) -> PDFView { ScanFocusKeeper.make(url) }
    func updateNSView(_ v: PDFView, context: Context) { context.coordinator.show(v, url: url, page: page, focus: focus) }
}
#else
private struct FocusPDFRep: UIViewRepresentable {
    let url: URL; let page: Int; let focus: [Double]?
    func makeCoordinator() -> ScanFocusKeeper { ScanFocusKeeper() }
    func makeUIView(context: Context) -> PDFView { ScanFocusKeeper.make(url) }
    func updateUIView(_ v: PDFView, context: Context) { context.coordinator.show(v, url: url, page: page, focus: focus) }
}
#endif

/// Remembers what was last shown, so the view only moves when the page or the dive changes — never while he pinches.
final class ScanFocusKeeper {
    private var shownPage = 0
    private var shownFocus: [Double]? = nil

    static func make(_ url: URL) -> PDFView {
        let v = PDFView()
        v.autoScales = true
        v.displayMode = .singlePage
        v.backgroundColor = .clear
        v.document = PDFDocument(url: url)
        return v
    }

    func show(_ v: PDFView, url: URL, page: Int, focus: [Double]?) {
        if v.document?.documentURL != url { v.document = PDFDocument(url: url); shownPage = 0 }
        guard let doc = v.document, page >= 1, page <= doc.pageCount, let p = doc.page(at: page - 1) else { return }
        guard page != shownPage || focus != shownFocus else { return }
        shownPage = page; shownFocus = focus
        guard let f = focus, f.count == 4, p.rotation == 0, v.bounds.width > 10, v.bounds.height > 10 else {
            v.autoScales = true
            v.go(to: p)
            return
        }
        let box = p.bounds(for: .cropBox)
        // The band in page points (PDF pages count from the bottom-left).
        let rect = CGRect(x: box.minX + f[0] * box.width, y: box.maxY - (f[1] + f[3]) * box.height, width: f[2] * box.width, height: f[3] * box.height)
        v.autoScales = false
        let scale = min(v.bounds.width / rect.width, v.bounds.height / rect.height) * 0.96
        v.scaleFactor = max(v.minScaleFactor, min(v.maxScaleFactor, scale))
        v.go(to: rect, on: p)
    }
}

/// The bar above the scan on the typing desk: "Follow the dive" and, when found, the suggestion with its Use button.
struct BookFollowBar: View {
    @Binding var follow: Bool
    let status: String
    let suggestion: ScanSuggestion?
    let onUse: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle(isOn: $follow) { Label("Follow the dive being typed", systemImage: "scope").font(.subheadline.weight(.semibold)).foregroundStyle(Tint.paper.color) }
                .toggleStyle(.switch).accessibilityIdentifier("book.follow")
            if follow && !status.isEmpty { Text(status).font(.footnote).foregroundStyle(Look.quiet) }
            if let s = suggestion, !s.isEmpty {
                HStack(spacing: 6) {
                    Label(Self.words(s), systemImage: "text.viewfinder").font(.subheadline).foregroundStyle(Tint.amber.color)
                    Spacer(minLength: 4)
                    Button("Use", action: onUse).buttonStyle(SmallButtonStyle()).part(.amber).accessibilityIdentifier("book.suggest.use")
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("book.suggest")
            }
        }
    }
    static func words(_ s: ScanSuggestion) -> String {
        var parts: [String] = []
        if !s.day.isEmpty { parts.append(Day.shown(s.day)) }
        if let d = s.depth { parts.append(Num.text(d) + " m") }
        if let m = s.minutes { parts.append(Num.minutes(m)) }
        return "Read from the scan: " + parts.joined(separator: " · ")
    }
}
