import SwiftUI
import PencilKit
import DiveCore

/// What the tools under a page are doing now.
enum Pages010Mode { case none, measure, setScale, draw }

/// The state shared by the page, the lines laid over it and the tools under it (one per open reader).
@MainActor
final class Pages010Session: ObservableObject {
    @Published var mode: Pages010Mode = .none
    /// Height / width of the unturned page.
    @Published var aspect: Double = 1.4
    /// The line being drawn, as fractions of the SHOWN picture.
    @Published var lineA: CGPoint?
    @Published var lineB: CGPoint?
    @Published var showNotes = true
    @Published var asking = false
    @Published var typedLength = ""
    #if os(iOS)
    weak var canvas: PKCanvasView?
    #endif
    var hasLine: Bool { lineA != nil && lineB != nil }
    func clearLine() { lineA = nil; lineB = nil }
}

/// Pencil notes are kept in a fixed space: the UNTURNED page, 1000 points wide. Turning or cutting the page
/// carries them along; the scan itself is never touched.
enum Pages010Notes {
    static let width: CGFloat = 1000
    /// Takes a drawing from the notes space to a canvas that shows the page with this look.
    static func matrix(look: PageLook, aspect: Double, canvas: CGSize) -> CGAffineTransform {
        let m = look.originalToShown()
        let s0 = CGAffineTransform(scaleX: 1 / width, y: 1 / (width * CGFloat(aspect)))
        let a = CGAffineTransform(a: m[0], b: m[1], c: m[2], d: m[3], tx: m[4], ty: m[5])
        return s0.concatenating(a).concatenating(CGAffineTransform(scaleX: canvas.width, y: canvas.height))
    }
    #if os(iOS)
    static let ink = PKInkingTool(.pen, color: PlatformColor(red: 0.85, green: 0.1, blue: 0.1, alpha: 1), width: 4)
    #endif
}
#if os(macOS)
typealias PlatformColor = NSColor
#else
typealias PlatformColor = UIColor
#endif

extension Store {
    /// Changes one file's record (look, bookmarks, scale, notes). The file's bytes are never touched.
    func editFile(_ id: String, action: String, _ change: (inout FileRef) -> Void) {
        guard var ref = data.file(id) else { return }
        change(&ref)
        put(ref, in: \.files, action: action)
    }
    /// Keeps the pencil notes of a page; an empty drawing takes the notes away.
    func saveNotes(_ drawing: PKDrawing, fileID: String, page: Int) {
        guard let ref = data.file(fileID) else { return }
        if drawing.bounds.isEmpty { editFile(fileID, action: "notes cleared") { $0.pageNotes[String(page)] = nil }; return }
        let bytes = drawing.dataRepresentation()
        if let id = ref.notesFileID(page), data.file(id) != nil { replaceFile(id, with: bytes); return }
        guard let id = addFile(bytes, ext: "drawing", kind: "drawing", name: "Notes page \(page)", day: ref.day) else { return }
        editFile(fileID, action: "notes drawn") { $0.pageNotes[String(page)] = id }
    }
}

/// Laid over the shown page, the same size as the picture: my notes, the line being measured, or the canvas to write on.
struct Pages010Overlay: View {
    @EnvironmentObject var store: Store
    @ObservedObject var kit: Pages010Session
    let fileID: String
    let page: Int
    let look: PageLook
    let size: CGSize
    var body: some View {
        ZStack {
            if kit.mode == .draw {
                Pages010Canvas(kit: kit, start: drawing(transformed: true, size: size))
                    .frame(width: size.width, height: size.height)
            } else if kit.showNotes {
                Pages010NotesImage(drawing: drawing(transformed: true, size: size), size: size)
                    .allowsHitTesting(false)
            }
            if kit.mode == .measure || kit.mode == .setScale { measureLayer }
        }
        .frame(width: size.width, height: size.height)
    }

    /// My notes for this page, moved to fit the page as shown now.
    private func drawing(transformed: Bool, size: CGSize) -> PKDrawing {
        guard let ref = store.data.file(fileID), let id = ref.notesFileID(page), let bytes = store.fileData(id),
              let d = try? PKDrawing(data: bytes), size.width > 1 else { return PKDrawing() }
        return d.transformed(using: Pages010Notes.matrix(look: look, aspect: kit.aspect, canvas: size))
    }

    private var measureLayer: some View {
        ZStack {
            Color.clear.contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { v in
                        kit.lineA = clamp(v.startLocation); kit.lineB = clamp(v.location)
                    }
                    .onEnded { _ in
                        if kit.mode == .setScale, kit.hasLine, far() { kit.typedLength = ""; kit.asking = true }
                    })
            if let a = kit.lineA, let b = kit.lineB {
                let pa = CGPoint(x: a.x * size.width, y: a.y * size.height), pb = CGPoint(x: b.x * size.width, y: b.y * size.height)
                Path { p in p.move(to: pa); p.addLine(to: pb) }
                    .stroke(Tint.orange.color, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .allowsHitTesting(false)
                ForEach([pa, pb].indices, id: \.self) { i in
                    Circle().fill(.white).frame(width: 12, height: 12).overlay(Circle().strokeBorder(Tint.orange.color, lineWidth: 3))
                        .position([pa, pb][i]).allowsHitTesting(false)
                }
                if kit.mode == .measure, let text = metresText() {
                    Text(verbatim: text).font(.subheadline.weight(.bold)).foregroundStyle(.white)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Tint.orange.color.opacity(0.9), in: Capsule())
                        .position(x: (pa.x + pb.x) / 2, y: max(14, (pa.y + pb.y) / 2 - 18))
                        .allowsHitTesting(false)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("pages.measure.layer")
    }

    private func clamp(_ p: CGPoint) -> CGPoint {
        CGPoint(x: min(1, max(0, p.x / max(size.width, 1))), y: min(1, max(0, p.y / max(size.height, 1))))
    }
    private func far() -> Bool {
        guard let a = kit.lineA, let b = kit.lineB else { return false }
        return hypot((b.x - a.x) * size.width, (b.y - a.y) * size.height) > 12
    }
    private func metresText() -> String? {
        guard let ref = store.data.file(fileID), let s = ref.mapScale(page), let m = Pages010Measure.metres(kit: kit, look: look, scale: s) else { return nil }
        return MapScale.text(m)
    }
}

enum Pages010Measure {
    /// Length of the line drawn on the shown picture, in page widths of the unturned page.
    @MainActor static func units(kit: Pages010Session, look: PageLook) -> Double? {
        guard let a = kit.lineA, let b = kit.lineB else { return nil }
        let oa = look.originalPoint(shownX: a.x, shownY: a.y), ob = look.originalPoint(shownX: b.x, shownY: b.y)
        return MapScale.widthUnits(from: oa, to: ob, aspect: kit.aspect)
    }
    @MainActor static func metres(kit: Pages010Session, look: PageLook, scale: Double) -> Double? {
        units(kit: kit, look: look).map { MapScale.metres(lineWidthUnits: $0, scale: scale) }
    }
}

/// My notes as a picture over the page (shown while not drawing).
private struct Pages010NotesImage: View {
    let drawing: PKDrawing
    let size: CGSize
    var body: some View {
        if drawing.bounds.isEmpty || size.width < 2 { Color.clear }
        else {
            let img = drawing.image(from: CGRect(origin: .zero, size: size), scale: 2)
            #if os(macOS)
            Image(nsImage: img).resizable().frame(width: size.width, height: size.height)
            #else
            Image(uiImage: img).resizable().frame(width: size.width, height: size.height)
            #endif
        }
    }
}

#if os(iOS)
private struct Pages010Canvas: UIViewRepresentable {
    let kit: Pages010Session
    let start: PKDrawing
    func makeUIView(context: Context) -> PKCanvasView {
        let v = PKCanvasView()
        v.overrideUserInterfaceStyle = .light
        v.backgroundColor = .clear
        v.isOpaque = false
        v.drawingPolicy = .anyInput
        v.tool = Pages010Notes.ink
        v.drawing = start
        kit.canvas = v
        return v
    }
    func updateUIView(_ v: PKCanvasView, context: Context) {}
}
#else
/// PencilKit's canvas is not on the Mac: notes drawn on the iPhone or iPad are shown and can be cleared here.
private struct Pages010Canvas: View {
    let kit: Pages010Session
    let start: PKDrawing
    var body: some View { Color.clear }
}
#endif

extension Pages010Session {
    #if os(iOS)
    func pen() { canvas?.tool = Pages010Notes.ink }
    func eraser() { canvas?.tool = PKEraserTool(.vector) }
    func clearCanvas() { canvas?.drawing = PKDrawing() }
    /// The drawing on the canvas, moved back to the notes space of the unturned page.
    func finishedDrawing(look: PageLook) -> PKDrawing? {
        guard let canvas else { return nil }
        let size = canvas.bounds.size
        guard size.width > 1 else { return nil }
        let m = Pages010Notes.matrix(look: look, aspect: aspect, canvas: size)
        return canvas.drawing.transformed(using: m.inverted())
    }
    #else
    func pen() {}
    func eraser() {}
    func clearCanvas() {}
    func finishedDrawing(look: PageLook) -> PKDrawing? { nil }
    #endif
}
