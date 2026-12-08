import SwiftUI
import PhotosUI
import PDFKit
import AVKit
import ImageIO
import UniformTypeIdentifiers
import DiveCore

// Photos, scans, sketches and PDFs on a page: a strip of small pictures, a viewer to see one big, and a PDF
// view that can stand beside the fields (for typing an old dive from its logbook page).

#if os(macOS)
typealias PlatformImage = NSImage
#else
typealias PlatformImage = UIImage
#endif

/// A video picked in Photos, handed over as a file (copied to a place of our own before the picker clears it).
struct PickedMovie: Transferable {
    let url: URL
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie) { received in
            let ext = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let copy = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension(ext)
            try FileManager.default.copyItem(at: received.file, to: copy)
            return PickedMovie(url: copy)
        }
    }
}

enum Pictures {
    static let videoExts = DiveMedia.videoEndings
    static func isVideo(_ ref: FileRef?) -> Bool { DiveMedia.isVideo(ref) }
    /// A small picture of a file: an image scaled down, or the first page of a PDF. Nil when it is not a picture
    /// or not on this device yet.
    static func thumbnail(url: URL, ext: String, side: CGFloat) -> CGImage? {
        let px = side * 3
        if Pictures.videoExts.contains(ext.lowercased()) {
            // A video: its first moment as a still.
            let g = AVAssetImageGenerator(asset: AVURLAsset(url: url))
            g.appliesPreferredTrackTransform = true
            g.maximumSize = CGSize(width: px, height: px)
            return try? g.copyCGImage(at: .zero, actualTime: nil)
        }
        if ext == "pdf" {
            guard let doc = PDFDocument(url: url), let page = doc.page(at: 0) else { return nil }
            return cg(page.thumbnail(of: CGSize(width: px, height: px), for: .mediaBox))
        }
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: px]
        return CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary)
    }
    static func cg(_ image: PlatformImage) -> CGImage? {
        #if os(macOS)
        return image.cgImage(forProposedRect: nil, context: nil, hints: nil)
        #else
        return image.cgImage
        #endif
    }
    /// JPEG bytes of a picked photo, turned upright and not larger than 3 000 points on its long side.
    static func jpeg(from data: Data) -> Data? {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 3000]
        guard let img = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { return nil }
        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        // Keep where and when it was taken (GPS and the day), so a site can take its position from the photo.
        // The orientation is left out: the picture is already turned upright.
        var props: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: 0.85]
        if let src = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any] {
            if let gps = src[kCGImagePropertyGPSDictionary] { props[kCGImagePropertyGPSDictionary] = gps }
            if let exif = src[kCGImagePropertyExifDictionary] { props[kCGImagePropertyExifDictionary] = exif }
        }
        CGImageDestinationAddImage(dest, img, props as CFDictionary)
        return CGImageDestinationFinalize(dest) ? out as Data : nil
    }
    /// The day a photo was taken ("2026-08-14"), read from the picture itself; "" when it does not say.
    static func dayTaken(_ data: Data) -> String {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
              let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any],
              let text = exif[kCGImagePropertyExifDateTimeOriginal] as? String, text.count >= 10 else { return "" }
        return text.prefix(10).replacingOccurrences(of: ":", with: "-")
    }
}

/// A small square picture of one file. Shows a symbol while the file is still on its way from iCloud.
struct FileThumb: View {
    @EnvironmentObject var store: Store
    let id: String
    var side: CGFloat = 72
    /// true = the whole picture shown inside a card shape (86 × 54), nothing cut off.
    var wholeCard = false
    @State private var image: CGImage?
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8).fill(Look.field)
            if let image {
                if wholeCard { Image(decorative: image, scale: 1).resizable().scaledToFit() } else { Image(decorative: image, scale: 1).resizable().scaledToFill() }
            } else {
                Image(sign: symbol).font(.title3).foregroundStyle(Look.quiet)
            }
        }
        .frame(width: side, height: wholeCard ? side * 54 / 86 : side)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .task(id: id) { await load() }
        .accessibilityLabel(store.data.file(id)?.caption.isEmpty == false ? store.data.file(id)!.caption : (store.data.file(id)?.kind ?? "file"))
    }
    private var symbol: String {
        switch store.data.file(id)?.kind { case "computer": "waveform.path.ecg"; case "pdf", "scan": "doc"; case "video": "film"; case "signature": "signature"; default: "photo" }
    }
    private func load() async {
        guard let ref = store.data.file(id) else { return }
        let url = store.files.url(ref.fileName), ext = ref.ext, side = side
        if store.files.isWaitingForCloud(ref.fileName) { try? FileManager.default.startDownloadingUbiquitousItem(at: url) }
        image = await Task.detached(priority: .utility) { Pictures.thumbnail(url: url, ext: ext, side: side) }.value
    }
}

/// A strip of files on a page or in a form: tap one to see it big; "Add" brings in photos or files.
/// In a form (`ids` is changed) a file can be taken off the strip again with Remove.
struct FileStrip: View {
    @EnvironmentObject var store: Store
    let title: String
    @Binding var ids: [String]
    /// The kind new files get: "photo", "scan", "sketch", "pdf" …
    var kind = "photo"
    var editable = true
    /// The day of the dive, to keep with the files.
    var day = ""
    /// A dive's photos: "Make it a signature picture" in the picture's menu (it moves to the front).
    var onSignature: ((String) -> Void)? = nil
    /// A dive's photos may also be videos (kept in the same list, as files of kind "video").
    var allowsVideo = false
    @State private var picked: [PhotosPickerItem] = []
    @State private var importing = false
    @State private var taking = false
    @State private var viewing: ViewedFile?
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !title.isEmpty { Text(title).font(.footnote).foregroundStyle(Look.quiet) }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(ids, id: \.self) { id in
                        Button { viewing = ViewedFile(id: id) } label: { FileThumb(id: id) }
                            .buttonStyle(.plain)
                            .contextMenu {
                                if let onSignature, !Pictures.isVideo(store.data.file(id)) { Button { onSignature(id) } label: { Label("Make it a signature picture", systemImage: "star.square.on.square") } }
                                if editable { Button("Remove from here", role: .destructive) { ids.removeAll { $0 == id } } }
                            }
                    }
                    if editable {
                        PhotosPicker(selection: $picked, matching: allowsVideo ? .any(of: [.images, .videos]) : .images) { addLabel(allowsVideo ? "Photos and videos" : "Photos", "photo.on.rectangle") }.buttonStyle(.plain)
                        Button { importing = true } label: { addLabel("Files", "folder") }.buttonStyle(.plain)
                        #if os(iOS)
                        if CameraPicker.isAvailable { Button { taking = true } label: { addLabel("Take a photo", "camera") }.buttonStyle(.plain) }
                        #endif
                    }
                }
            }
            if editable && !ids.isEmpty { Text("Press and hold a picture to remove it from here.").font(.footnote).foregroundStyle(Look.quiet) }
        }
        .onChange(of: picked) { _, items in
            guard !items.isEmpty else { return }
            Task {
                for item in items {
                    if allowsVideo, item.supportedContentTypes.contains(where: { $0.conforms(to: .movie) }) {
                        // Handed over as a file and copied in: a long video never sits in memory whole.
                        guard let movie = try? await item.loadTransferable(type: PickedMovie.self) else { continue }
                        defer { try? FileManager.default.removeItem(at: movie.url) }
                        let ext = movie.url.pathExtension.isEmpty ? "mov" : movie.url.pathExtension.lowercased()
                        if let id = store.addFile(copying: movie.url, ext: ext, kind: "video", day: day) { ids.append(id) }
                        continue
                    }
                    guard let raw = try? await item.loadTransferable(type: Data.self), let jpg = Pictures.jpeg(from: raw) else { continue }
                    let taken = Pictures.dayTaken(raw)
                    if let id = store.addFile(jpg, ext: "jpg", kind: kind, day: taken.isEmpty ? day : taken) { ids.append(id) }
                }
                picked = []
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.image, .pdf, .movie, .data], allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result else { return }
            for url in urls {
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                let ext = url.pathExtension.lowercased()
                if kind == "photo" && Pictures.videoExts.contains(ext) {
                    if let id = store.addFile(copying: url, ext: ext, kind: "video", name: url.lastPathComponent, day: day) { ids.append(id) }
                    continue
                }
                guard let bytes = try? Data(contentsOf: url) else { continue }
                let k = ext == "pdf" ? (kind == "photo" ? "pdf" : kind) : (kind == "photo" && Pictures.videoExts.contains(ext) ? "video" : kind)
                if let id = store.addFile(bytes, ext: ext, kind: k, name: url.lastPathComponent, day: day) { ids.append(id) }
            }
        }
        .sheet(item: $viewing) { v in FileViewer(id: v.id) }
        #if os(iOS)
        .fullScreenCover(isPresented: $taking) {
            CameraPicker { raw in
                if let jpg = Pictures.jpeg(from: raw), let id = store.addFile(jpg, ext: "jpg", kind: kind, day: day.isEmpty ? Day.today : day) { ids.append(id) }
            }.ignoresSafeArea()
        }
        #endif
    }
    private func addLabel(_ word: String, _ symbol: String) -> some View {
        VStack(spacing: 4) { Image(sign: symbol); Text(word).font(.footnote) }
            .foregroundStyle(Look.text)
            .frame(width: 72, height: 72)
            .background(RoundedRectangle(cornerRadius: 8).stroke(Look.line, style: StrokeStyle(lineWidth: 1, dash: [4])))
            .contentShape(Rectangle())
    }
}
struct ViewedFile: Identifiable { let id: String }

#if os(iOS)
import UIKit
/// The camera, for "Take a photo". Only offered where a camera exists (`isAvailable`); the Mac keeps choosing or dropping a file.
struct CameraPicker: UIViewControllerRepresentable {
    static var isAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }
    let onPicked: (Data) -> Void
    @Environment(\.dismiss) private var dismiss
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let c = UIImagePickerController(); c.sourceType = .camera; c.delegate = context.coordinator; return c
    }
    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage, let data = image.jpegData(compressionQuality: 0.9) { parent.onPicked(data) }
            parent.dismiss()
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}
#endif

/// One file, big: a picture to zoom into, or a PDF to page through. Done closes it.
struct FileViewer: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let id: String
    @State private var zoom: CGFloat = 1
    @State private var page = 1
    var body: some View {
        NavigationStack {
            Group {
                if let ref = store.data.file(id) {
                    let url = store.files.url(ref.fileName)
                    if store.files.isWaitingForCloud(ref.fileName) {
                        VStack(spacing: 8) { ProgressView(); Text("Coming from iCloud …").font(.subheadline) }
                            .onAppear { try? FileManager.default.startDownloadingUbiquitousItem(at: url) }
                    } else if Pages010.opensInReader(ref) {
                        Pages010Reader(fileID: id, page: $page).padding(10)
                    } else if ref.ext == "pdf" {
                        PDFPageView(url: url, page: $page, singlePage: false)
                    } else if Pictures.isVideo(ref) {
                        StoryVideo(fileID: id, height: nil)
                    } else if let img = PlatformImage(contentsOfFile: url.path), let cg = Pictures.cg(img) {
                        ScrollView([.horizontal, .vertical]) {
                            Image(decorative: cg, scale: 1).resizable().scaledToFit()
                                .containerRelativeFrame([.horizontal, .vertical]) { length, _ in length * zoom }
                        }
                        .gesture(MagnifyGesture().onChanged { zoom = min(6, max(1, $0.magnification)) })
                        .onTapGesture(count: 2) { zoom = zoom > 1 ? 1 : 2.5 }
                    } else {
                        VStack(spacing: 8) { Image(systemName: "doc").font(.largeTitle); Text(ref.name.isEmpty ? ref.fileName : ref.name) }
                    }
                } else { Text("This file is gone.") }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Look.bg)
            .foregroundStyle(Look.text)
            .navigationTitle(store.data.file(id)?.caption ?? "")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                ToolbarItem(placement: .automatic) { Story010SeaLifeButton(fileID: id) }   // 0.10: sea life on a photo
                if let url = store.fileURL(id) { ToolbarItem(placement: .automatic) { ShareLink("Share", item: url) } }
            }
        }
        .preferredColorScheme(.dark)
        #if os(macOS)
        .frame(minWidth: 720, minHeight: 560)
        #endif
    }
}

/// A PDF shown inside a page. `singlePage` shows exactly the page in `page` (1 = first) — the logbook page
/// that stands beside the fields while an old dive is typed; pinch or scroll to zoom.
struct PDFPageView: View {
    let url: URL
    @Binding var page: Int
    var singlePage = true
    var body: some View { PDFRep(url: url, page: $page, singlePage: singlePage) }

    /// How many pages the PDF at this address has (0 when it cannot be opened).
    static func pageCount(_ url: URL) -> Int { PDFDocument(url: url)?.pageCount ?? 0 }
}

#if os(macOS)
private struct PDFRep: NSViewRepresentable {
    let url: URL
    @Binding var page: Int
    let singlePage: Bool
    func makeNSView(context: Context) -> PDFView { PDFRep.make(url: url, singlePage: singlePage) }
    func updateNSView(_ v: PDFView, context: Context) { PDFRep.show(v, url: url, page: page) }
}
#else
private struct PDFRep: UIViewRepresentable {
    let url: URL
    @Binding var page: Int
    let singlePage: Bool
    func makeUIView(context: Context) -> PDFView { PDFRep.make(url: url, singlePage: singlePage) }
    func updateUIView(_ v: PDFView, context: Context) { PDFRep.show(v, url: url, page: page) }
}
#endif
private extension PDFRep {
    static func make(url: URL, singlePage: Bool) -> PDFView {
        let v = PDFView()
        v.autoScales = true
        v.displayMode = singlePage ? .singlePage : .singlePageContinuous
        v.backgroundColor = .clear
        v.document = PDFDocument(url: url)
        return v
    }
    static func show(_ v: PDFView, url: URL, page: Int) {
        if v.document?.documentURL != url { v.document = PDFDocument(url: url) }
        guard let doc = v.document, page >= 1, page <= doc.pageCount, let p = doc.page(at: page - 1), v.currentPage != p else { return }
        v.go(to: p)
    }
}
