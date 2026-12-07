import SwiftUI
import DiveCore

// How it works: read in a minute. Each part is one picture of the real screen (when its asset exists)
// and a few short lines. The last part is "Signs in this app".

struct GuideView: View {
    var body: some View {
        ScrollViewReader { proxy in
            Page {
                Card {
                    Heading("How it works", symbol: "book")
                    Text("A short guide to the whole app, part by part.").font(.subheadline).foregroundStyle(Look.quiet)
                    Flow(spacing: 6) {
                        ForEach(GuideParts.all) { part in
                            Button { withAnimation { proxy.scrollTo(part.key, anchor: .top) } } label: {
                                Label(part.title, systemImage: part.symbol)
                            }.buttonStyle(SmallButtonStyle())
                        }
                        Button { withAnimation { proxy.scrollTo("signs", anchor: .top) } } label: {
                            Label("Signs in this app", systemImage: "questionmark.circle")
                        }.buttonStyle(SmallButtonStyle())
                    }
                }
                ForEach(GuideParts.all) { part in
                    GuidePartCard(part: part).id(part.key)
                }
                GuideSigns().id("signs")
            }
        }
        .accessibilityIdentifier("guide.page")
    }
}

struct GuidePartCard: View {
    let part: GuidePart
    var body: some View {
        let circles = GuideCircles.table[part.key] ?? []
        Card {
            Heading(part.title, symbol: part.symbol)
            GuidePicture(part: part, circles: circles)
            GuideLines(lines: part.lines, numberedCount: GuideImages.image(part) == nil ? 0 : min(circles.count, part.lines.count))
        }
        .accessibilityIdentifier("guide.part.\(part.key)")
    }
}

struct WhatsNewView: View {
    var body: some View {
        Page {
            Card {
                Heading("What's new", symbol: "sparkles")
                Text(AppVersion.text).font(.subheadline).foregroundStyle(Look.quiet)
            }
            ForEach(WhatsNewList.versions) { v in
                Card {
                    Heading("Version \(v.number)", symbol: "tag")
                    Text(v.date).font(.footnote).foregroundStyle(Look.quiet)
                    ForEach(v.groups) { g in
                        Text(g.title).font(.subheadline.weight(.semibold)).padding(.top, 4)
                        GuideLines(lines: g.lines, numberedCount: 0)
                    }
                }
            }
        }
        .accessibilityIdentifier("whatsnew.page")
    }
}

enum AppVersion {
    static var text: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "Version \(v) (\(b))"
    }
}
