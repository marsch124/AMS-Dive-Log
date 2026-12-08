import SwiftUI
import DiveCore

// 0.10, numbers lane: the pieces that sit on a dive page, in the editor and on a site page.

// MARK: - 8. The drawn profile (when there is no computer file)

/// Descent, bottom, ascent and the stop, drawn from max depth and time: a soft blue filled shape under a solid outline; its words say it is drawn.
struct Numbers010DrawnProfile: View {
    let dive: Dive
    @EnvironmentObject var store: Store
    var body: some View {
        let part = dive.parts.first { $0.diverID == store.me?.id && $0.maxDepth > 0 && $0.minutes > 0 } ?? dive.parts.first { $0.maxDepth > 0 && $0.minutes > 0 }
        if let part, let pts = DrawnProfile.points(maxDepth: part.maxDepth, minutes: part.minutes) {
            let tint = Tint.royal   // owner pick: soft blue water shape, solid outline
            Card {
                Heading("Drawn profile", symbol: "chart.line.downtrend.xyaxis")
                Text(DrawnProfile.caption).font(.footnote.weight(.semibold)).foregroundStyle(tint.color)
                Numbers010ProfileShape(points: pts, maxDepth: part.maxDepth, minutes: part.minutes, tint: tint)
                    .frame(height: 140)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Drawn profile: down to \(Num.text(part.maxDepth)) metres, \(Num.minutes(part.minutes)). \(DrawnProfile.caption).")
                if part.maxDepth > 10 { Text("The stop of 3 minutes at 5 m is part of the drawing, not something that was logged.").font(.footnote).foregroundStyle(Look.quiet) }
            }
            .accessibilityIdentifier("numbers.profileDrawn")
        }
    }
}

struct Numbers010ProfileShape: View {
    let points: [DrawnPoint]
    let maxDepth: Double
    let minutes: Double
    let tint: Tint
    var body: some View {
        GeometryReader { g in drawing(g.size) }
    }

    private func drawing(_ size: CGSize) -> some View {
        let left: CGFloat = 38, bottom: CGFloat = 18, top: CGFloat = 4
        let w = size.width - left - 4, h = size.height - bottom - top
        let deepest = maxDepth * 1.08
        let at = { (p: DrawnPoint) -> CGPoint in CGPoint(x: left + w * p.minute / minutes, y: top + h * p.depth / deepest) }
        let line = Path { path in
            for (i, p) in points.enumerated() { if i == 0 { path.move(to: at(p)) } else { path.addLine(to: at(p)) } }
        }
        let fill = Path { path in
            path.move(to: CGPoint(x: left, y: top))
            for p in points { path.addLine(to: at(p)) }
            path.addLine(to: CGPoint(x: left + w, y: top))
            path.closeSubpath()
        }
        return ZStack(alignment: .topLeading) {
                Path { p in   // the surface
                    p.move(to: CGPoint(x: left, y: top)); p.addLine(to: CGPoint(x: left + w, y: top))
                }.stroke(Look.line, lineWidth: 1)
                fill.fill(tint.color.opacity(0.30))
                line.stroke(tint.color, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                Text(verbatim: "0").font(.footnote).foregroundStyle(Look.quiet).position(x: 14, y: top + 6)
                Text(verbatim: Num.text(maxDepth) + " m").font(.footnote).foregroundStyle(Look.quiet).position(x: 17, y: top + h * maxDepth / deepest)
                Text(verbatim: "0 min").font(.footnote).foregroundStyle(Look.quiet).position(x: left + 14, y: size.height - 7)
                Text(verbatim: Num.minutes(minutes)).font(.footnote).foregroundStyle(Look.quiet).position(x: left + w - 22, y: size.height - 7)
        }
    }
}

// MARK: - 11. Surface interval

/// "Surface interval 1 h 12 min after dive 1 203" — only when the earlier dive of the day has its time and minutes.
struct Numbers010SurfaceInterval: View {
    let dive: Dive
    @EnvironmentObject var store: Store
    var body: some View {
        if let s = Numbers010Cache.shared.interval(for: dive, diverID: store.me?.id ?? "", data: store.data) {
            Card {
                HStack(spacing: 8) {
                    IconBadge(symbol: "hourglass", tint: .sky, size: 34)
                    NavigationLink(value: Route.dive(s.afterDiveID)) {
                        HStack(spacing: 4) {
                            Text(verbatim: s.sentence).font(.subheadline.weight(.semibold)).foregroundStyle(Look.text).multilineTextAlignment(.leading)
                            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(Tint.sky.color)
                        }
                    }.buttonStyle(.plain)
                    Spacer(minLength: 0)
                    CalculatedMark()
                }
            }
            .accessibilityIdentifier("dive.surfaceInterval")
        }
    }
}

/// Worked out once per change of the data and kept, so a list of 3 000 rows never repeats it.
@MainActor final class Numbers010Cache {
    static let shared = Numbers010Cache()
    private var stamp = Date.distantPast
    private var count = -1
    private var perDiver: [String: [String: SurfaceInterval]] = [:]
    func interval(for dive: Dive, diverID: String, data: AppData) -> SurfaceInterval? {
        if data.savedAt != stamp || data.dives.count != count { stamp = data.savedAt; count = data.dives.count; perDiver = [:] }
        if perDiver[diverID] == nil { perDiver[diverID] = SurfaceIntervalRules.all(data, diverID: diverID) }
        return perDiver[diverID]?[dive.id]
    }
}

// MARK: - 10. "Same as the last dive" in the new-dive form

struct Numbers010SameAsLast: View {
    @Binding var dive: Dive
    let diverID: String
    @EnvironmentObject var store: Store
    @State private var before: Dive?

    var body: some View {
        let last = SameAsLast.lastDive(in: store.data, diverID: diverID, excluding: dive.id)
        if let last {
            Card {
                Heading("Same as the last dive", symbol: "doc.on.doc")
                if let b = before {
                    Text("Filled in from the last dive. Undo puts back what was there.").font(.footnote).foregroundStyle(Look.quiet)
                    Button { dive = b; before = nil } label: { Label("Undo", systemImage: "arrow.uturn.backward") }
                        .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("editor.sameAsLast.undo")
                } else {
                    Text("Fills place, buddies, gas, trip, water, suit and weights from \(Day.shown(last.day).isEmpty ? "your last dive" : "the dive of \(Day.shown(last.day))"), for the next dive of a trip.").font(.footnote).foregroundStyle(Look.quiet)
                    Button {
                        if let d = SameAsLast.applied(to: dive, in: store.data, diverID: diverID) { before = dive; dive = d }
                    } label: { Label("Same as the last dive", systemImage: "doc.on.doc") }
                        .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("editor.sameAsLast")
                }
            }
        }
    }
}

// MARK: - 9. The list behind the "On this day" tile

struct Numbers010OnThisDayList: View {
    @EnvironmentObject var store: Store
    var body: some View {
        let dives = Numbers.onThisDay(store.data)
        Page {
            Card {
                Heading("On this day", symbol: "calendar")
                Text(dives.isEmpty ? "No dive of an earlier year on this day." : OnThisDayRules.line(dives, maxYears: 99)).font(.footnote).foregroundStyle(Look.quiet)
                ForEach(dives) { d in
                    let p = store.data.part(d, store.me?.id ?? "") ?? d.parts.first
                    NavigationLink(value: Route.dive(d.id)) {
                        HStack(spacing: 8) {
                            LogbookWaterMark(water: d.water, size: 34)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(verbatim: Day.shown(d.day)).font(.subheadline.weight(.semibold))
                                Text(verbatim: [store.data.placeName(d), (p?.maxDepth ?? 0) > 0 ? Num.text(p!.maxDepth) + " m" : "", (p?.minutes ?? 0) > 0 ? Num.minutes(p!.minutes) : ""].filter { !$0.isEmpty }.joined(separator: " · "))
                                    .font(.footnote).foregroundStyle(Look.quiet).lineLimit(2)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(Tint.periwinkle.color)
                        }
                        .frame(minHeight: 40).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
            .part(.periwinkle)
        }
        .navigationTitle("On this day")
        .accessibilityIdentifier("board.onThisDay.list")
    }
}

// MARK: - 20. Months dived at a site

struct Numbers010SiteMonths: View {
    let siteID: String
    @EnvironmentObject var store: Store
    var body: some View {
        let months = SiteMonthsRules.months(siteID: siteID, in: store.data)
        let top = max(1, months.map(\.dives).max() ?? 1)
        if months.contains(where: { $0.dives > 0 }) {
            Card {
                Heading("Months dived here", symbol: "calendar")
                HStack(alignment: .bottom, spacing: 3) {
                    ForEach(months) { m in
                        VStack(spacing: 2) {
                            Text(verbatim: m.dives > 0 ? "\(m.dives)" : " ").font(.footnote.weight(.bold)).foregroundStyle(Tint.green.color).minimumScaleFactor(0.6).lineLimit(1)
                            RoundedRectangle(cornerRadius: 3).fill(m.dives > 0 ? Tint.green.color : Look.line)
                                .frame(height: m.dives > 0 ? max(4, 70 * CGFloat(m.dives) / CGFloat(top)) : 3)
                            Text(verbatim: String(SiteMonthsRules.names[m.month - 1].prefix(1))).font(.footnote).foregroundStyle(Look.quiet)
                        }
                        .frame(maxWidth: .infinity, alignment: .bottom)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(SiteMonthsRules.names[m.month - 1]): \(Num.count(m.dives, "dive", "dives"))")
                    }
                }
                .frame(height: 112, alignment: .bottom)
                let temps = months.filter { !$0.tempText.isEmpty }
                if !temps.isEmpty {
                    Heading("Water temperatures", symbol: "thermometer.medium")
                    Text("Lowest to highest the water was on your dives.").font(.footnote).foregroundStyle(Look.quiet)
                    FactGrid(minimum: 120) { ForEach(temps) { m in Fact(SiteMonthsRules.names[m.month - 1], m.tempText) } }
                }
            }
            .accessibilityIdentifier("site.months")
        }
    }
}
