import SwiftUI
import PDFKit
import ImageIO
import DiveCore

/// Photos and image maps as pages: loading, cutting, shape.
enum Pages010Image {
    /// The picture, upright, with its long side about `longSide` pixels (the cut part counts when `crop` is set).
    static func load(url: URL, longSide: CGFloat, crop: [Double]) -> CGImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let part = crop.count == 4 ? max(crop[2], crop[3]) : 1
        let px = min(longSide / max(part, 0.2), 9000)
        let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: px]
        return CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary)
    }
    static func cut(_ image: CGImage, _ crop: [Double]) -> CGImage? {
        guard crop.count == 4 else { return image }
        let w = CGFloat(image.width), h = CGFloat(image.height)
        return image.cropping(to: CGRect(x: crop[0] * w, y: crop[1] * h, width: crop[2] * w, height: crop[3] * h).integral)
    }
    /// Turn and cut of a picture that is already loaded whole (a map thumbnail).
    static func looked(_ image: CGImage, _ look: PageLook) -> CGImage {
        var out = image
        if look.crop.count == 4, let c = cut(out, look.crop) { out = c }
        if look.turn != 0, let t = BookPages.turned(out, by: look.turn) { out = t }
        return out
    }
}

/// The shape of a page: height / width of the UNTURNED page (a PDF page counts its own rotation).
enum Pages010Geo {
    static func aspect(url: URL, page n: Int) async -> Double {
        await Task.detached(priority: .utility) { () -> Double in
            if url.pathExtension.lowercased() == "pdf" {
                guard let doc = PDFDocument(url: url), n >= 1, n <= doc.pageCount, let p = doc.page(at: n - 1) else { return 1.4 }
                var b = p.bounds(for: .cropBox).size
                if p.rotation % 180 != 0 { b = CGSize(width: b.height, height: b.width) }
                return b.width > 0 ? Double(b.height / b.width) : 1.4
            }
            guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
                  let w = props[kCGImagePropertyPixelWidth] as? Double, let h = props[kCGImagePropertyPixelHeight] as? Double, w > 0 else { return 1.4 }
            // Upright: a photo stored sideways (EXIF 5…8) swaps width and height.
            let o = (props[kCGImagePropertyOrientation] as? Int) ?? 1
            return o >= 5 ? w / h : h / w
        }.value
    }
}

/// Small page pictures for the row under a long book: made one at a time on a quiet queue, kept in a cache,
/// so a 300-page book stays fast (only the pictures near the screen are ever asked for).
final class Pages010ThumbMaker: @unchecked Sendable {
    static let shared = Pages010ThumbMaker()
    private final class Box { let image: CGImage; init(_ i: CGImage) { image = i } }
    private let cache: NSCache<NSString, Box> = { let c = NSCache<NSString, Box>(); c.countLimit = 500; return c }()
    private let queue = DispatchQueue(label: "pages010.thumbs", qos: .utility)
    private var doc: PDFDocument?
    private var docURL: URL?

    func cached(url: URL, page: Int, turn: Int) -> CGImage? { cache.object(forKey: key(url, page, turn))?.image }
    private func key(_ url: URL, _ page: Int, _ turn: Int) -> NSString { "\(url.path)|\(page)|\(turn)" as NSString }

    func image(url: URL, page: Int, turn: Int) async -> CGImage? {
        if let hit = cached(url: url, page: page, turn: turn) { return hit }
        return await withCheckedContinuation { (k: CheckedContinuation<CGImage?, Never>) in
            queue.async { [self] in
                if let hit = cached(url: url, page: page, turn: turn) { k.resume(returning: hit); return }
                if docURL != url { doc = PDFDocument(url: url); docURL = url }
                guard let doc, page >= 1, page <= doc.pageCount, let p = doc.page(at: page - 1) else { k.resume(returning: nil); return }
                var b = p.bounds(for: .cropBox).size
                if p.rotation % 180 != 0 { b = CGSize(width: b.height, height: b.width) }
                guard b.width > 0, b.height > 0 else { k.resume(returning: nil); return }
                let s = 140 / max(b.width, b.height)
                let size = CGSize(width: (b.width * s).rounded(), height: (b.height * s).rounded())
                guard var img = Pictures.cg(p.thumbnail(of: size, for: .cropBox)) else { k.resume(returning: nil); return }
                if turn != 0, let t = BookPages.turned(img, by: turn) { img = t }
                cache.setObject(Box(img), forKey: key(url, page, turn))
                k.resume(returning: img)
            }
        }
    }
}

/// The row of small page pictures: tap one to jump to that page; the page you are on has a coloured frame.
struct Pages010Thumbs: View {
    let url: URL
    let count: Int
    @Binding var page: Int
    let turns: [String: PageLook]
    let marked: Set<Int>
    /// His pick (8 Dec): a column beside the page on the Mac and iPad, a row under it on the iPhone.
    var vertical = false
    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(vertical ? .vertical : .horizontal, showsIndicators: false) {
                let items = ForEach(1...max(count, 1), id: \.self) { n in
                    Button { page = n } label: { thumb(n) }
                        .buttonStyle(.plain)
                        .id(n)
                        .accessibilityLabel("Page \(n)\(marked.contains(n) ? ", bookmarked" : "")\(n == page ? ", this page" : "")")
                        .accessibilityIdentifier("pages.thumb.\(n)")
                }
                if vertical { LazyVStack(spacing: 6) { items }.padding(.vertical, 2).padding(.horizontal, 3) }
                else { LazyHStack(spacing: 6) { items }.padding(.vertical, 3).padding(.horizontal, 2) }
            }
            .frame(width: vertical ? 66 : nil, height: vertical ? nil : 96)
            .onChange(of: page) { withAnimation { proxy.scrollTo(page, anchor: .center) } }
            .onAppear { proxy.scrollTo(page, anchor: .center) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("pages.thumbs")
    }

    private func thumb(_ n: Int) -> some View {
        VStack(spacing: 1) {
            Pages010Thumb(url: url, page: n, turn: turns[String(n)]?.turn ?? 0)
                .frame(width: 52, height: 70)
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(n == page ? Tint.marigold.color : Look.line, lineWidth: n == page ? 3 : 1))
                .overlay(alignment: .topTrailing) {
                    if marked.contains(n) { Image(sign: "bookmark.fill").font(.caption).foregroundStyle(Tint.paper.color).padding(2) }
                }
            Text(verbatim: "\(n)").font(.caption2.weight(n == page ? .bold : .regular)).foregroundStyle(n == page ? Tint.marigold.color : Look.quiet)
        }
        .frame(minWidth: 44)
    }
}

private struct Pages010Thumb: View {
    let url: URL, page: Int, turn: Int
    @State private var image: CGImage?
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 4).fill(Look.field)
            if let image { Image(decorative: image, scale: 1).resizable().scaledToFit() }
        }
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .task(id: "\(page)|\(turn)") {
            if let hit = Pages010ThumbMaker.shared.cached(url: url, page: page, turn: turn) { image = hit; return }
            image = await Pages010ThumbMaker.shared.image(url: url, page: page, turn: turn)
        }
    }
}

/// Wide screens (Mac, iPad full width) show the page pictures as a column beside the page.
struct Pages010Wide {
    static func isWide(_ size: UserInterfaceSizeClass?) -> Bool {
        #if os(macOS)
        return true
        #else
        return size == .regular
        #endif
    }
}

/// The column of page pictures beside a book page, on wide screens only (nothing on the iPhone: it has the row).
struct Pages010SideThumbs: View {
    @EnvironmentObject var store: Store
    @Environment(\.horizontalSizeClass) private var size
    let fileID: String
    let url: URL
    let count: Int
    @Binding var page: Int
    var body: some View {
        if Pages010Wide.isWide(size), count > 1, let ref = store.data.file(fileID), ref.ext.lowercased() == "pdf" {
            Pages010Thumbs(url: url, count: count, page: $page, turns: ref.pageLooks, marked: Set(ref.bookmarkList.map(\.page)), vertical: true)
        }
    }
}
