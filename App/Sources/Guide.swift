import SwiftUI
import DiveCore

// How it works: read in a minute. Each part is one picture of the real screen (when its asset exists)
// and a few short lines. The last part is "Signs in this app".

/// The symbol and colour of a part of the guide: the symbol and colour of the PART of the app it describes.
enum GuideLook {
    static func of(_ key: String) -> (symbol: String, tint: Tint) {
        func part(_ p: Part) -> (symbol: String, tint: Tint) { (FilledSymbol.of(p.symbol), p.tint) }
        switch key {
        case "board": return ("square.grid.2x2.fill", .royal)
        case "logdive", "scubalist", "divepage": return part(.scuba)
        case "logmore": return ("camera.fill", Part.scuba.tint)
        case "books": return part(.oldBooks)
        case "free", "bests": return part(.free)
        case "highlights": return part(.highlights)
        case "sites": return part(.sites)
        case "life": return part(.life)
        case "people": return part(.people)
        case "trips": return part(.trips)
        case "certificates": return part(.certificates)
        case "career": return part(.career)
        case "equipment": return part(.equipment)
        case "planning": return part(.planning)
        case "due": return part(.due)
        case "numbers": return part(.numbers)
        case "print": return ("printer.fill", Part.numbers.tint)
        case "medical": return part(.medical)
        case "import": return ("square.and.arrow.down.fill", .lime)
        case "settings": return part(.settings)
        case "keys": return ("command", .periwinkle)
        case "widget": return ("rectangle.on.rectangle", .royal)
        default: return ("questionmark.circle.fill", .sky)
        }
    }
}

/// A heading that paints its card in the colour it is given (a part's colour), not the colour of its words.
struct TintedHeading: View {
    let title: String
    let symbol: String
    let tint: Tint
    var body: some View {
        HStack(spacing: 6) {
            IconBadge(symbol: symbol, tint: tint, size: 34)
            Text(title).font(.headline).foregroundStyle(tint.color)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .preference(key: CardTintKey.self, value: tint)
    }
}

struct GuideView: View {
    /// The part to open at (a part's How it works button); nil = the top (Settings, the All keys window).
    var start: String? = nil
    var body: some View {
        ScrollViewReader { proxy in
            Page {
                Card {
                    TintedHeading(title: "How it works", symbol: "questionmark.circle.fill", tint: .sky)
                    Text("A short guide to the whole app, part by part.").font(.subheadline).foregroundStyle(Look.quiet)
                    Flow(spacing: 6) {
                        ForEach(GuideParts.all) { part in
                            let look = GuideLook.of(part.key)
                            Button { withAnimation { proxy.scrollTo(part.key, anchor: .top) } } label: {
                                Label(part.title, systemImage: look.symbol)
                            }.buttonStyle(SmallButtonStyle()).part(look.tint)
                        }
                        Button { withAnimation { proxy.scrollTo("signs", anchor: .top) } } label: {
                            Label("Signs in this app", systemImage: "signpost.right.fill")
                        }.buttonStyle(SmallButtonStyle()).part(.orange)
                    }
                }
                ForEach(GuideParts.all) { part in
                    GuidePartCard(part: part).id(part.key)
                }
                GuideSigns().id("signs")
            }
            .task {
                guard let start else { return }
                try? await Task.sleep(for: .milliseconds(250))   // let the page lay out first
                proxy.scrollTo(start, anchor: .top)
            }
        }
        .accessibilityIdentifier("guide.page")
    }
}

struct GuidePartCard: View {
    let part: GuidePart
    var body: some View {
        let shots = GuideImages.shots(part)
        let top = shots.flatMap(\.circles).map(\.n).max() ?? 0
        let look = GuideLook.of(part.key)
        Card {
            TintedHeading(title: part.title, symbol: look.symbol, tint: look.tint)
            if !shots.isEmpty { GuidePictures(part: part, shots: shots) }
            GuideLines(lines: part.lines, numberedCount: min(top, part.lines.count), tint: look.tint)
        }
        .accessibilityIdentifier("guide.part.\(part.key)")
    }
}

struct WhatsNewView: View {
    private static let versionTints: [Tint] = [.marigold, .pink, .sky, .green, .violet, .coral]
    var body: some View {
        Page {
            Card {
                TintedHeading(title: "What's new", symbol: "sparkles", tint: .marigold)
                HStack(spacing: 6) {
                    Image(systemName: "info.circle.fill").foregroundStyle(Tint.silver.color)
                    Text(AppVersion.text).font(.subheadline.weight(.semibold))
                }
            }
            ForEach(Array(WhatsNewList.versions.enumerated()), id: \.element.id) { i, v in
                let tint = Self.versionTints[i % Self.versionTints.count]
                Card {
                    HStack(spacing: 8) {
                        Text(v.number).font(.title3.weight(.heavy)).foregroundStyle(tint.ink).lineLimit(1).minimumScaleFactor(0.6)
                            .frame(minWidth: 52, minHeight: 40).padding(.horizontal, 4)
                            .background(tint.color, in: RoundedRectangle(cornerRadius: 11)).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Version \(v.number)").font(.headline).foregroundStyle(tint.color)
                            Text(v.date).font(.footnote).foregroundStyle(Look.quiet)
                        }
                    }
                    .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
                    .preference(key: CardTintKey.self, value: tint)
                    ForEach(v.groups) { g in
                        let look = Self.groupLook(g.title)
                        HStack(spacing: 6) {
                            IconBadge(symbol: look.symbol, tint: look.tint, size: 28)
                            Text(g.title).font(.subheadline.weight(.bold)).foregroundStyle(look.tint.color)
                        }
                        GuideLines(lines: g.lines, numberedCount: 0, tint: look.tint)
                    }
                }
            }
        }
        .accessibilityIdentifier("whatsnew.page")
    }

    /// The icon and colour of a group of changes, from its words.
    static func groupLook(_ title: String) -> (symbol: String, tint: Tint) {
        let t = title.lowercased()
        if t.contains("look") { return ("paintpalette.fill", .pink) }
        if t.contains("board") { return ("square.grid.2x2.fill", .royal) }
        if t.contains("scuba") { return ("water.waves", .royal) }
        if t.contains("old logbooks") { return ("books.vertical.fill", .paper) }
        if t.contains("freediving") { return ("lungs.fill", .pink) }
        if t.contains("stories") { return ("star.fill", .marigold) }
        if t.contains("papers") { return ("person.text.rectangle.fill", .lime) }
        if t.contains("equipment") { return ("gauge.open.with.lines.needle.33percent", .orange) }
        if t.contains("numbers") { return ("chart.bar.fill", .ice) }
        if t.contains("import") { return ("square.and.arrow.down.fill", .lime) }
        if t.contains("safety") { return ("externaldrive.fill", .green) }
        if t.contains("mac") { return ("command", .periwinkle) }
        return ("sparkles", .marigold)
    }
}

enum AppVersion {
    /// "0.1 (1)" — the figure that stands beside the word "Version".
    static var number: String { String(text.dropFirst("Version ".count)) }
    static var text: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "Version \(v) (\(b))"
    }
}

/// "How it works" in a part's top bar: opens the guide at that part. On the Mac it shows its word too.
struct GuideButton: View {
    let key: String
    @State private var shown = false
    var body: some View {
        Button { shown = true } label: { Label("How it works", systemImage: "questionmark.circle") }
            #if os(macOS)
            .labelStyle(.titleAndIcon)
            #endif
            .help("How it works: this part of the guide")
            .accessibilityIdentifier("part.guide")
            .sheet(isPresented: $shown) {
                NavigationStack {
                    GuideView(start: key)
                        .navigationTitle("How it works")
                        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { shown = false }.accessibilityIdentifier("part.guide.done") } }
                }
                .preferredColorScheme(.dark)
                #if os(macOS)
                .frame(minWidth: 620, minHeight: 640)
                #endif
            }
    }
}
