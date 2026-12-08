import SwiftUI

/// The page behind the cards: deep water, very faint — light patterns from the sun on the water, the surface
/// shimmering at the top and a few small bubbles. A picture the app made itself (his pick of 8 Dec: 1 + 3 + 7 of ten),
/// in the asset "Water". It never takes over: the cards stay solid on top of it.
struct PageBackdrop: View {
    var body: some View {
        ZStack {
            Look.bg
            #if os(iOS)
            // Picture runs only: another background picture from a file, to compare versions.
            if RunMode.isUITest, let f = RunMode.value("backdropFile"), let im = UIImage(contentsOfFile: f) {
                Image(uiImage: im).resizable().scaledToFill()
            } else { water }
            #else
            water
            #endif
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
    private var water: some View {
        GeometryReader { g in
            // Fills the page from the top, so the surface shimmer is always at the top edge.
            Image("Water").resizable().scaledToFill()
                .frame(width: g.size.width, height: g.size.height, alignment: .top).clipped()
        }
    }
}
