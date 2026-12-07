import SwiftUI
import DiveCore
#if os(iOS)
import PencilKit
#endif

// The drawing page: a signature or a sketch. White paper and dark ink, because that is what reads well when the
// dive is printed. iPhone and iPad: PencilKit (finger and Apple Pencil). Mac: the mouse or the trackpad.

/// A page to draw on with a finger, Apple Pencil or the mouse: a signature or a sketch.
/// `onDone` gets the picture as PNG and, where the device can keep it, the drawing itself to go on drawing later.
struct DrawingSheet: View {
    let title: String
    var startDrawing: Data? = nil
    let onDone: (_ png: Data, _ drawing: Data?) -> Void

    @Environment(\.dismiss) private var dismiss
    @StateObject private var board = LogbookBoard()

    var body: some View {
        NavigationStack {
            VStack(spacing: 6) {
                LogbookCanvas(board: board, start: startDrawing)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Tint.magenta.color, lineWidth: 2))
                    .accessibilityIdentifier("drawing.canvas")
                HStack(spacing: 6) {
                    IconBadge(symbol: "pencil.tip", tint: .magenta, size: 34)
                    Text(hint).font(.footnote).foregroundStyle(Look.quiet)
                    Spacer(minLength: 0)
                    Button { board.clear() } label: { Label("Clear", systemImage: "eraser.fill") }
                        .buttonStyle(SmallButtonStyle())
                        .disabled(!board.hasInk)
                        .accessibilityIdentifier("drawing.clear")
                }
            }
            .padding(.horizontal, 8).padding(.vertical, 6)
            .foregroundStyle(Look.text)
            .part(.magenta)
            .background(Look.bg)
            .navigationTitle(title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("drawing.cancel") }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        if let result = board.result() { onDone(result.png, result.drawing) }
                        dismiss()
                    }
                    .disabled(!board.hasInk)
                    .accessibilityIdentifier("drawing.done")
                }
            }
        }
        .preferredColorScheme(.dark)
        #if os(macOS)
        .frame(minWidth: 640, idealWidth: 720, minHeight: 480, idealHeight: 560)
        #endif
    }

    private var hint: String {
        #if os(iOS)
        "Draw with a finger or Apple Pencil."
        #else
        "Draw with the mouse or the trackpad."
        #endif
    }
}

/// What the canvas holds, so the sheet can ask for the picture.
@MainActor
final class LogbookBoard: ObservableObject {
    @Published var hasInk = false
    #if os(iOS)
    weak var canvas: PKCanvasView?
    func clear() { canvas?.drawing = PKDrawing(); hasInk = false }
    func result() -> (png: Data, drawing: Data?)? {
        guard let canvas, !canvas.drawing.bounds.isEmpty else { return nil }
        // Paper is white and the ink dark, drawn on a white sheet the size of the canvas.
        let size = canvas.bounds.size
        let image = canvas.drawing.image(from: CGRect(origin: .zero, size: size), scale: 2)
        let renderer = UIGraphicsImageRenderer(size: size, format: { let f = UIGraphicsImageRendererFormat(); f.scale = 2; return f }())
        let flat = renderer.image { ctx in
            UIColor.white.setFill(); ctx.fill(CGRect(origin: .zero, size: size))
            image.draw(at: .zero)
        }
        guard let png = flat.pngData() else { return nil }
        return (png, canvas.drawing.dataRepresentation())
    }
    #else
    @Published var strokes: [[CGPoint]] = []
    var size = CGSize(width: 600, height: 360)
    func clear() { strokes = []; hasInk = false }
    func result() -> (png: Data, drawing: Data?)? {
        guard hasInk else { return nil }
        let content = LogbookStrokes(strokes: strokes).frame(width: size.width, height: size.height).background(Color.white)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 2
        guard let cg = renderer.cgImage else { return nil }
        let rep = NSBitmapImageRep(cgImage: cg)
        guard let png = rep.representation(using: .png, properties: [:]) else { return nil }
        return (png, nil)
    }
    #endif
}

#if os(iOS)
private struct LogbookCanvas: UIViewRepresentable {
    let board: LogbookBoard
    let start: Data?
    func makeCoordinator() -> Coordinator { Coordinator(board) }
    func makeUIView(context: Context) -> PKCanvasView {
        let v = PKCanvasView()
        // Light paper whatever the app's look: dark ink must stay dark (PencilKit would otherwise turn it white in the dark look).
        v.overrideUserInterfaceStyle = .light
        v.backgroundColor = .white
        v.isOpaque = true
        v.drawingPolicy = .anyInput
        v.tool = PKInkingTool(.pen, color: .black, width: 3)
        v.delegate = context.coordinator
        if let start, let d = try? PKDrawing(data: start) { v.drawing = d }
        board.canvas = v
        DispatchQueue.main.async { board.hasInk = !v.drawing.bounds.isEmpty }
        return v
    }
    func updateUIView(_ v: PKCanvasView, context: Context) {}
    final class Coordinator: NSObject, PKCanvasViewDelegate {
        let board: LogbookBoard
        init(_ b: LogbookBoard) { board = b }
        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            let has = !canvasView.drawing.bounds.isEmpty
            Task { @MainActor in self.board.hasInk = has }
        }
    }
}
#else
/// The strokes drawn so far, as one picture (also what is saved).
private struct LogbookStrokes: View {
    let strokes: [[CGPoint]]
    var body: some View {
        Canvas { ctx, _ in
            for s in strokes where !s.isEmpty {
                var path = Path()
                path.move(to: s[0])
                if s.count == 1 { path.addLine(to: CGPoint(x: s[0].x + 0.1, y: s[0].y)) }
                for p in s.dropFirst() { path.addLine(to: p) }
                ctx.stroke(path, with: .color(.black), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            }
        }
    }
}

private struct LogbookCanvas: View {
    @ObservedObject var board: LogbookBoard
    let start: Data?
    @State private var active = false
    var body: some View {
        GeometryReader { geo in
            LogbookStrokes(strokes: board.strokes)
                .frame(width: geo.size.width, height: geo.size.height)
                .background(Color.white)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { g in
                        board.size = geo.size
                        if !active { active = true; board.strokes.append([g.location]) }
                        else if !board.strokes.isEmpty { board.strokes[board.strokes.count - 1].append(g.location) }
                        board.hasInk = true
                    }
                    .onEnded { _ in active = false })
        }
        .frame(minHeight: 320)
    }
}
#endif
