import SwiftUI

// One or two pictures of the real screen, with numbered circles when there are some. A tap shows a picture bigger.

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

/// One picture of a part: the asset "guide-<key>" or a second one "guide-<key>-2", each with its own circles.
struct GuideShot: Identifiable {
    let key: String
    let circles: [GuideCircle]
    var name: String { "guide-\(key)" }
    var id: String { key }
}

enum GuideImages {
    static func image(named name: String) -> Image? {
        guard let img = PlatformImage(named: name) else { return nil }
        #if os(macOS)
        return Image(nsImage: img)
        #else
        return Image(uiImage: img)
        #endif
    }
    /// The picture of a part, or nil when the asset is not there (then the guide shows no gap).
    static func image(_ part: GuidePart) -> Image? { image(named: part.pictureName) }
    /// The pictures of a part that exist: the first, then the second ("-2") and a third ("-3"). Their circles number on across both.
    static func shots(_ part: GuidePart) -> [GuideShot] {
        [part.key, part.key + "-2", part.key + "-3"].compactMap { k in
            PlatformImage(named: "guide-\(k)") == nil ? nil : GuideShot(key: k, circles: GuideCircles.table[k] ?? [])
        }
    }
}

/// The pictures of a part side by side.
struct GuidePictures: View {
    let part: GuidePart
    let shots: [GuideShot]
    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            ForEach(shots) { GuidePicture(part: part, shot: $0) }
        }
        .frame(maxWidth: .infinity)
    }
}

struct GuidePicture: View {
    let part: GuidePart
    let shot: GuideShot
    var zoomed = false
    @State private var showBig = false

    var body: some View {
        if let image = GuideImages.image(named: shot.name) {
            image.resizable().scaledToFit()
                .overlay { GeometryReader { geo in
                    ForEach(shot.circles) { c in
                        GuideNumber(n: c.n, size: zoomed ? 28 : 20, tint: GuideLook.of(part.key).tint)
                            .position(x: geo.size.width * c.x, y: geo.size.height * c.y)
                    }
                } }
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(GuideLook.of(part.key).tint.color, lineWidth: 1.5))
                .frame(maxHeight: zoomed ? .infinity : 360, alignment: .top)
                .contentShape(Rectangle())
                .onTapGesture { if !zoomed { showBig = true } }
                .accessibilityLabel("Picture of \(part.title). Tap to see it bigger.")
                .accessibilityAddTraits(zoomed ? [] : .isButton)
                .accessibilityIdentifier("guide.picture.\(shot.key)")
                .sheet(isPresented: $showBig) { GuideViewer(part: part, shot: shot) }
        }
    }
}

struct GuideViewer: View {
    let part: GuidePart
    let shot: GuideShot
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Text(part.title).font(.headline).foregroundStyle(GuideLook.of(part.key).tint.color)
                Spacer()
                Button("Done") { dismiss() }.buttonStyle(SmallButtonStyle()).keyboardShortcut(.cancelAction)
            }
            GuidePicture(part: part, shot: shot, zoomed: true)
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
