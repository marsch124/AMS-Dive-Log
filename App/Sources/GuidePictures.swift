import SwiftUI

// One picture of the real screen, with numbered circles when there are some. A tap shows it bigger.

struct GuideNumber: View {
    let n: Int
    var size: CGFloat = 20
    /// The colour of the part the circle belongs to.
    var tint: Tint = .royal
    var body: some View {
        Text("\(n)")
            .font(.system(size: size * 0.6, weight: .bold))
            .foregroundStyle(tint.ink)
            .frame(width: size, height: size)
            .background(Circle().fill(tint.color))
            .overlay(Circle().stroke(Look.bg, lineWidth: 1.5))
            .accessibilityHidden(true)
    }
}

enum GuideImages {
    /// The picture of a part, or nil when the asset is not there (then the guide shows no gap).
    static func image(_ part: GuidePart) -> Image? {
        guard let img = PlatformImage(named: part.pictureName) else { return nil }
        #if os(macOS)
        return Image(nsImage: img)
        #else
        return Image(uiImage: img)
        #endif
    }
}

struct GuidePicture: View {
    let part: GuidePart
    let circles: [GuideCircle]
    var zoomed = false
    @State private var showBig = false

    var body: some View {
        if let image = GuideImages.image(part) {
            image.resizable().scaledToFit()
                .overlay { GeometryReader { geo in
                    ForEach(circles) { c in
                        GuideNumber(n: c.n, size: zoomed ? 28 : 20, tint: GuideLook.of(part.key).tint)
                            .position(x: geo.size.width * c.x, y: geo.size.height * c.y)
                    }
                } }
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(GuideLook.of(part.key).tint.color, lineWidth: 1.5))
                .frame(maxHeight: zoomed ? .infinity : 360)
                .contentShape(Rectangle())
                .onTapGesture { if !zoomed { showBig = true } }
                .accessibilityLabel("Picture of \(part.title). Tap to see it bigger.")
                .accessibilityAddTraits(zoomed ? [] : .isButton)
                .accessibilityIdentifier("guide.picture.\(part.key)")
                .sheet(isPresented: $showBig) { GuideViewer(part: part, circles: circles) }
        }
    }
}

struct GuideViewer: View {
    let part: GuidePart
    let circles: [GuideCircle]
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Text(part.title).font(.headline).foregroundStyle(GuideLook.of(part.key).tint.color)
                Spacer()
                Button("Done") { dismiss() }.buttonStyle(SmallButtonStyle()).keyboardShortcut(.cancelAction)
            }
            GuidePicture(part: part, circles: circles, zoomed: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background(Look.bg)
        .foregroundStyle(Look.text)
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 560)
        #endif
    }
}

/// The lines of a part. With circles, a line that has a circle starts with its number.
struct GuideLines: View {
    let lines: [String]
    let numberedCount: Int
    var tint: Tint = .royal
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(lines.enumerated()), id: \.offset) { i, line in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if i < numberedCount { GuideNumber(n: i + 1, size: 18, tint: tint) } else { Image(systemName: "chevron.right").font(.system(size: 9, weight: .bold)).foregroundStyle(tint.color) }
                    Text(line).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
