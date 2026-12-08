import SwiftUI
import PDFKit
import DiveCore

/// A page of a PDF as a picture, turned and cut the way it was set (`PageLook`). The file itself is never changed;
/// brighter and contrast are laid over the picture where it is shown.
enum BookPages {
    private final class Box { let image: CGImage; init(_ i: CGImage) { image = i } }
    private static let cache: NSCache<NSString, Box> = { let c = NSCache<NSString, Box>(); c.countLimit = 4; return c }()

    /// Page `n` (1 = first) with its long side about `longSide` pixels; `cut` false shows the whole page (to draw a cut on).
    static func render(url: URL, page n: Int, turn: Int, crop: [Double], longSide: CGFloat, cut: Bool = true) -> CGImage? {
        let key = "\(url.path)|\(n)|\(turn)|\(cut ? crop.map { String($0) }.joined(separator: ",") : "-")|\(Int(longSide))" as NSString
        if let hit = cache.object(forKey: key) { return hit.image }
        // A photo or an image map (jpg, png, heic …) is one page: same turn and cut as a PDF page.
        if url.pathExtension.lowercased() != "pdf" {
            guard var image = Pages010Image.load(url: url, longSide: longSide, crop: cut ? crop : []) else { return nil }
            if cut, crop.count == 4 { image = Pages010Image.cut(image, crop) ?? image }
            if turn != 0, let t = turned(image, by: turn) { image = t }
            cache.setObject(Box(image), forKey: key)
            return image
        }
        guard let doc = PDFDocument(url: url), n >= 1, n <= doc.pageCount, let page = doc.page(at: n - 1) else { return nil }
        var b = page.bounds(for: .cropBox).size
        if page.rotation % 180 != 0 { b = CGSize(width: b.height, height: b.width) }
        guard b.width > 0, b.height > 0 else { return nil }
        // A cut keeps only part of the page, so draw that part sharper: the long side counts for the part.
        let part = cut && crop.count == 4 ? max(crop[2], crop[3]) : 1
        let scale = min(longSide / max(b.width, b.height) / max(part, 0.2), 9000 / max(b.width, b.height))
        let size = CGSize(width: (b.width * scale).rounded(), height: (b.height * scale).rounded())
        guard var image = Pictures.cg(page.thumbnail(of: size, for: .cropBox)) else { return nil }
        // The thumbnail may come at the screen's scale (2× or 3× the pixels asked for): draw it again at the size meant.
        let ratio = CGFloat(image.width) / max(size.width, 1)
        if ratio > 1.05, let again = Pictures.cg(page.thumbnail(of: CGSize(width: (size.width / ratio).rounded(), height: (size.height / ratio).rounded()), for: .cropBox)) { image = again }
        if cut, crop.count == 4 {
            let w = CGFloat(image.width), h = CGFloat(image.height)
            let r = CGRect(x: crop[0] * w, y: crop[1] * h, width: crop[2] * w, height: crop[3] * h).integral
            if let c = image.cropping(to: r) { image = c }
        }
        if turn != 0, let t = turned(image, by: turn) { image = t }
        cache.setObject(Box(image), forKey: key)
        return image
    }

    /// The picture turned `by` degrees to the right (90, 180, 270).
    static func turned(_ image: CGImage, by: Int) -> CGImage? {
        let w = CGFloat(image.width), h = CGFloat(image.height)
        let side = by == 90 || by == 270
        let out = side ? CGSize(width: h, height: w) : CGSize(width: w, height: h)
        guard let ctx = CGContext(data: nil, width: Int(out.width), height: Int(out.height), bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.interpolationQuality = .high
        switch by {
        case 90: ctx.translateBy(x: 0, y: w); ctx.rotate(by: -.pi / 2)
        case 180: ctx.translateBy(x: w, y: h); ctx.rotate(by: .pi)
        case 270: ctx.translateBy(x: h, y: 0); ctx.rotate(by: .pi / 2)
        default: break
        }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        return ctx.makeImage()
    }

    /// "Read it big": sharp enough to zoom into, lighter on the iPhone and iPad.
    #if os(macOS)
    static let bigSide: CGFloat = 3600
    #else
    static let bigSide: CGFloat = 3000
    #endif

    /// The biggest size of a picture that fits in `box`, keeping its shape.
    static func fit(_ image: CGImage, in box: CGSize) -> CGSize {
        let iw = CGFloat(image.width), ih = CGFloat(image.height)
        guard iw > 0, ih > 0, box.width > 0, box.height > 0 else { return .zero }
        let s = min(box.width / iw, box.height / ih)
        return CGSize(width: iw * s, height: ih * s)
    }
}

/// A picture that zooms: pinch (or the zoom buttons), drag to move around while zoomed (scroll on the Mac), double-tap to switch.
struct ZoomPicture: View {
    let image: CGImage
    @Binding var zoom: CGFloat
    /// Brighter / contrast act on the picture only, never on what is laid over it.
    var bright: Double = 0
    var contrast: Double = 1
    /// Drawn over the picture, sized like it (so notes and lines stay on the same spot while zoomed).
    var overlay: ((CGSize) -> AnyView)? = nil
    /// While a line or a note is drawn the picture does not scroll or zoom.
    var lockScroll = false
    @State private var start: CGFloat?
    var body: some View {
        GeometryReader { g in
            let fit = BookPages.fit(image, in: g.size)
            let shown = CGSize(width: fit.width * zoom, height: fit.height * zoom)
            ScrollView([.horizontal, .vertical], showsIndicators: zoom > 1) {
                Image(decorative: image, scale: 1).resizable().interpolation(.high)
                    .brightness(bright).contrast(contrast)
                    .frame(width: shown.width, height: shown.height)
                    .overlay { if let overlay { overlay(shown).frame(width: shown.width, height: shown.height) } }
                    .frame(minWidth: g.size.width, minHeight: g.size.height)
            }
            .scrollDisabled(zoom <= 1 || lockScroll)
            .simultaneousGesture(MagnifyGesture()
                .onChanged { v in
                    if start == nil { start = zoom }
                    zoom = min(8, max(1, (start ?? 1) * v.magnification))
                }
                .onEnded { _ in start = nil })
            .onTapGesture(count: 2) { if !lockScroll { withAnimation(.easeOut(duration: 0.2)) { zoom = zoom > 1 ? 1 : 2.5 } } }
        }
    }
}

/// One page of a PDF shown with its look (turn, cut, brighter, contrast), zoomable.
struct LookedPage: View {
    let url: URL
    let page: Int
    let look: PageLook
    var longSide: CGFloat = 2200
    @Binding var zoom: CGFloat
    var overlay: ((CGSize) -> AnyView)? = nil
    var lockScroll = false
    @State private var image: CGImage?
    var body: some View {
        Group {
            if let image {
                ZoomPicture(image: image, zoom: $zoom, bright: look.bright, contrast: look.contrast, overlay: overlay, lockScroll: lockScroll)
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task(id: "\(url.path)|\(page)|\(look.turn)|\(look.crop)|\(Int(longSide))") {
            let url = url, page = page, turn = look.turn, crop = look.crop, side = longSide
            let shown = await Task.detached(priority: .userInitiated) { BookPages.render(url: url, page: page, turn: turn, crop: crop, longSide: side) }.value
            guard !Task.isCancelled else { return }
            image = shown
        }
        .accessibilityElement()
        .accessibilityLabel("Page \(page). Pinch or use the zoom buttons to zoom.")
        .accessibilityIdentifier("book.page")
    }
}

extension Store {
    /// Keeps how page `n` of a file is shown. The file itself is never changed.
    func setPageLook(_ look: PageLook, fileID: String, page n: Int, action: String) {
        guard var ref = data.file(fileID), ref.pageLook(n) != look else { return }
        ref.setPageLook(look, page: n)
        put(ref, in: \.files, action: action)
    }
}

/// The tools under a book page: turn, adjust, zoom, read it big. One grid, each button with its word.
struct BookPageTools: View {
    @EnvironmentObject var store: Store
    let fileID: String
    let page: Int
    @Binding var zoom: CGFloat
    var onAdjust: () -> Void
    var onBig: (() -> Void)? = nil
    var body: some View {
        let look = store.data.file(fileID)?.pageLook(page) ?? PageLook()
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 128), spacing: 8)], spacing: 8) {
            Button { store.setPageLook(look.turned(-90), fileID: fileID, page: page, action: "page turned") } label: { Label("Turn left", systemImage: "rotate.left").frame(maxWidth: .infinity) }
                .accessibilityIdentifier("book.turnLeft")
            Button { store.setPageLook(look.turned(90), fileID: fileID, page: page, action: "page turned") } label: { Label("Turn right", systemImage: "rotate.right").frame(maxWidth: .infinity) }
                .accessibilityIdentifier("book.turnRight")
            Button { onAdjust() } label: { Label("Adjust", systemImage: "crop").frame(maxWidth: .infinity) }
                .accessibilityIdentifier("book.adjust")
            Button { withAnimation { zoom = max(1, zoom / 1.5) } } label: { Label("Zoom out", systemImage: "minus.magnifyingglass").frame(maxWidth: .infinity) }
                .disabled(zoom <= 1).accessibilityIdentifier("book.zoomOut")
            Button { withAnimation { zoom = min(8, zoom * 1.5) } } label: { Label("Zoom in", systemImage: "plus.magnifyingglass").frame(maxWidth: .infinity) }
                .accessibilityIdentifier("book.zoomIn")
            Button { withAnimation { zoom = 1 } } label: { Label("Fit", systemImage: "arrow.down.right.and.arrow.up.left").frame(maxWidth: .infinity) }
                .disabled(zoom == 1).accessibilityIdentifier("book.fit")
            if let onBig {
                Button { onBig() } label: { Label("Read it big", systemImage: "arrow.up.left.and.arrow.down.right").frame(maxWidth: .infinity) }
                    .accessibilityIdentifier("book.big")
            }
        }
        .buttonStyle(SmallButtonStyle())
        if !look.isPlain {
            Text("This page is shown turned or adjusted. The scan itself is unchanged; Adjust › Back to the original undoes it.")
                .font(.footnote).foregroundStyle(Look.quiet)
        }
    }
}

/// Adjust a page: drag the corners to cut away the edges, make it brighter, give pencil lines more contrast.
struct PageAdjustSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let url: URL
    let fileID: String
    let page: Int
    @State private var draft = PageLook()
    @State private var shown: [Double] = [0, 0, 1, 1]
    @State private var image: CGImage?
    @State private var startRect: [Double]?
    @State private var loaded = false
    @State private var confirmAll = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 8) {
                GeometryReader { g in
                    if let image {
                        let fit = BookPages.fit(image, in: g.size)
                        let origin = CGPoint(x: (g.size.width - fit.width) / 2, y: (g.size.height - fit.height) / 2)
                        let r = CGRect(x: origin.x + shown[0] * fit.width, y: origin.y + shown[1] * fit.height, width: shown[2] * fit.width, height: shown[3] * fit.height)
                        ZStack(alignment: .topLeading) {
                            Image(decorative: image, scale: 1).resizable().interpolation(.high)
                                .frame(width: fit.width, height: fit.height)
                                .brightness(draft.bright).contrast(draft.contrast)
                                .offset(x: origin.x, y: origin.y)
                            // Outside the cut is dimmed; the cut has a white frame and four corner grips.
                            Path { p in p.addRect(CGRect(origin: origin, size: fit)); p.addRect(r) }
                                .fill(.black.opacity(0.55), style: FillStyle(eoFill: true))
                                .allowsHitTesting(false)
                            Rectangle().strokeBorder(Tint.marigold.color, lineWidth: 2.5).frame(width: r.width, height: r.height).offset(x: r.minX, y: r.minY)
                                .allowsHitTesting(false)
                            ForEach(0..<4, id: \.self) { i in
                                let left = i == 0 || i == 2, top = i < 2
                                Circle().fill(.white).frame(width: 26, height: 26)
                                    .overlay(Circle().strokeBorder(Tint.marigold.color, lineWidth: 3))
                                    .shadow(radius: 2)
                                    .frame(width: 44, height: 44).contentShape(Rectangle())
                                    .offset(x: (left ? r.minX : r.maxX) - 22, y: (top ? r.minY : r.maxY) - 22)
                                    .gesture(DragGesture(minimumDistance: 0)
                                        .onChanged { v in drag(corner: i, by: v.translation, in: fit) }
                                        .onEnded { _ in startRect = nil })
                                    .accessibilityLabel("Corner of the cut. Drag it.")
                                    .accessibilityIdentifier("adjust.corner\(i)")
                            }
                        }
                    } else {
                        ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .padding(24)   // room for the corner grips at the page's edges
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                Text("Drag the four corners to cut away the edges.").font(.footnote).foregroundStyle(Look.quiet)
                Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 4) {
                    GridRow {
                        Label("Brighter", systemImage: "sun.max").font(.subheadline.weight(.semibold))
                        Slider(value: $draft.bright, in: -0.5...0.5).accessibilityIdentifier("adjust.bright")
                    }
                    GridRow {
                        Label("Contrast", systemImage: "circle.lefthalf.filled").font(.subheadline.weight(.semibold))
                        Slider(value: $draft.contrast, in: 0.5...2.5).accessibilityIdentifier("adjust.contrast")
                    }
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8)], spacing: 8) {
                    Button { turn(-90) } label: { Label("Turn left", systemImage: "rotate.left").frame(maxWidth: .infinity) }
                    Button { turn(90) } label: { Label("Turn right", systemImage: "rotate.right").frame(maxWidth: .infinity) }
                    Button { shown = [0, 0, 1, 1] } label: { Label("Whole page", systemImage: "rectangle.dashed").frame(maxWidth: .infinity) }
                        .accessibilityIdentifier("adjust.whole")
                    Button { draft = PageLook(); shown = [0, 0, 1, 1] } label: { Label("Back to the original", systemImage: "arrow.uturn.backward").frame(maxWidth: .infinity) }
                        .accessibilityIdentifier("adjust.original")
                    Button { let l = draft.cleanScan(); draft.bright = l.bright; draft.contrast = l.contrast } label: { Label("Clean scan", systemImage: "wand.and.stars").frame(maxWidth: .infinity) }
                        .accessibilityIdentifier("pages.clean")
                    if pageCount > 1 {
                        Button { confirmAll = true } label: { Label("Same for all pages", systemImage: "square.on.square").frame(maxWidth: .infinity) }
                            .accessibilityIdentifier("pages.sameForAll")
                    }
                }
                .buttonStyle(SmallButtonStyle())
                Text("Clean scan: white paper, dark pencil. Same for all pages: gives every page this turn, cut and light.")
                    .font(.footnote).foregroundStyle(Look.quiet)
            }
            .padding(10)
            .background(Look.bg)
            .foregroundStyle(Look.text)
            .part(.marigold)
            .confirmationDialog("All \(pageCount) pages", isPresented: $confirmAll, titleVisibility: .visible) {
                Button("Give all \(pageCount) pages this look") { applyToAll() }.accessibilityIdentifier("pages.sameForAll.confirm")
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Every page gets this turn, cut, brightness and contrast. What you set on single pages is replaced. The scan itself is unchanged, and you get Undo.")
            }
            .navigationTitle(pageCount > 1 ? "Adjust page \(page)" : "Adjust")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction) }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.setPageLook(draft.cut(shown: shown), fileID: fileID, page: page, action: "page adjusted")
                        dismiss()
                    }
                    .accessibilityIdentifier("adjust.save")
                }
            }
            .task {
                guard !loaded else { return }
                loaded = true
                draft = store.data.file(fileID)?.pageLook(page) ?? PageLook()
                shown = draft.shownCrop
            }
            .task(id: draft.turn) { await load() }
        }
        .preferredColorScheme(.dark)
        #if os(macOS)
        .frame(minWidth: 720, minHeight: 680)
        #endif
    }

    private var pageCount: Int { url.pathExtension.lowercased() == "pdf" ? PDFPageView.pageCount(url) : 1 }

    private func applyToAll() {
        let look = draft.cut(shown: shown)
        let n = pageCount
        guard var ref = store.data.file(fileID), n > 0 else { return }
        let before = ref.applyLookToAll(look, pageCount: n)
        store.put(ref, in: \.files, action: "same look for all pages")
        let id = fileID
        store.showToast("All \(n) pages have this look.", undo: {
            guard var now = store.data.file(id) else { return }
            now.pageLooks = before
            store.put(now, in: \.files, action: "same look for all pages undone")
        })
        dismiss()
    }

    /// The whole page, turned, without its cut — the cut is drawn over it.
    private func load() async {
        let url = url, page = page, turn = draft.turn
        image = nil
        let whole = await Task.detached(priority: .userInitiated) { BookPages.render(url: url, page: page, turn: turn, crop: [], longSide: 1800, cut: false) }.value
        guard !Task.isCancelled, turn == draft.turn else { return }
        image = whole
    }

    private func turn(_ by: Int) {
        draft = draft.cut(shown: shown).turned(by)
        shown = draft.shownCrop
    }

    private func drag(corner i: Int, by t: CGSize, in fit: CGSize) {
        guard fit.width > 0, fit.height > 0 else { return }
        if startRect == nil { startRect = shown }
        guard let s = startRect else { return }
        let dx = t.width / fit.width, dy = t.height / fit.height
        var x0 = s[0], y0 = s[1], x1 = s[0] + s[2], y1 = s[1] + s[3]
        let least = 0.05
        if i == 0 || i == 2 { x0 = min(max(0, x0 + dx), x1 - least) } else { x1 = max(min(1, x1 + dx), x0 + least) }
        if i < 2 { y0 = min(max(0, y0 + dy), y1 - least) } else { y1 = max(min(1, y1 + dy), y0 + least) }
        shown = [x0, y0, x1 - x0, y1 - y0]
    }
}

/// "Read it big": the book (or photo, or map) full screen with the same turn, cut and light as on the highlight.
struct BookBigView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var store: Store
    let fileID: String
    @Binding var page: Int
    var body: some View {
        NavigationStack {
            Pages010Reader(fileID: fileID, page: $page)
                .padding(10)
                .background(Look.bg)
                .foregroundStyle(Look.text)
                .part(.marigold)
                .navigationTitle(store.data.file(fileID)?.caption ?? "")
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.keyboardShortcut(.cancelAction) } }
        }
        .preferredColorScheme(.dark)
        #if os(macOS)
        .frame(minWidth: 820, minHeight: 720)
        #endif
    }
}

/// Previous page · Page n of m · Next page.
struct BookPageRow: View {
    @Binding var page: Int
    let count: Int
    var body: some View {
        HStack(spacing: 8) {
            Button { page = max(1, page - 1) } label: { Label("Previous page", systemImage: "chevron.left").lineLimit(1).fixedSize() }
                .buttonStyle(SmallButtonStyle()).disabled(page <= 1).accessibilityIdentifier("book.previous")
            Text("Page \(page) of \(count)").font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity).layoutPriority(-1)
            Button { page = min(count, page + 1) } label: { Label("Next page", systemImage: "chevron.right").labelStyle(.titleAndIcon).lineLimit(1).fixedSize() }
                .buttonStyle(SmallButtonStyle()).disabled(page >= count).accessibilityIdentifier("book.next")
        }
    }
}
