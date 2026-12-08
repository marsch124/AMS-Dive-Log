import SwiftUI
import Charts
import MapKit
import DiveCore

// 0.10, numbers lane: the new cards of Numbers and records — air use over the years, hours under water,
// the world map by decade, and the way into the year in review.

/// What the cards need, worked out in the background once per change of the data.
struct Numbers010Figures: Equatable {
    var sac: [SacYear] = []
    var hours = HoursRow(label: "Total", scubaMinutes: 0, freeSeconds: 0)
    var decades: [HoursRow] = []
    var sites: [WorldSite] = []
    var years: [Int] = []
}

struct Numbers010Cards: View {
    let diverID: String
    @EnvironmentObject var store: Store
    @State private var figures = Numbers010Figures()
    @State private var loaded = false

    var body: some View {
        Group {
            if loaded {
                reviewCard
                hoursCard
                sacCard
                if !figures.sites.isEmpty { Numbers010WorldMapCard(sites: figures.sites, diverID: diverID) }
            }
        }
        .task(id: Key(diver: diverID, saved: store.data.savedAt, count: store.data.dives.count)) {
            let d = store.data, id = diverID
            figures = await Task.detached(priority: .userInitiated) {
                var f = Numbers010Figures()
                f.sac = SacTrend.byYear(d, diverID: id)
                let h = HoursRules.rows(d, diverID: id)
                f.hours = h.total; f.decades = h.decades
                f.sites = WorldMapRules.sites(d, diverID: id)
                f.years = YearReviewRules.years(d, diverID: id)
                return f
            }.value
            loaded = true
        }
    }
    private struct Key: Equatable { var diver: String; var saved: Date; var count: Int }

    // MARK: Year in review

    @ViewBuilder private var reviewCard: some View {
        if let latest = figures.years.first {
            Card {
                Heading("Year in review", symbol: "calendar.badge.clock")
                Text("Pick a year and see its dives, hours, deepest dive, new places and more.").font(.footnote).foregroundStyle(Look.quiet)
                NavigationLink { Numbers010YearReviewScreen(diverID: diverID, year: latest) } label: {
                    Label("Open the year in review", systemImage: "chevron.right.circle.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(MainButtonStyle())
                .accessibilityIdentifier("numbers.yearReview")
            }
            .part(.marigold)
        }
    }

    // MARK: Hours under water

    private var hoursCard: some View {
        let maxMinutes = max(1, figures.decades.map(\.scubaMinutes).max() ?? 1)
        return Card {
            Heading("Hours under water", symbol: "clock.fill")
            Text("Scuba is the dive time you logged. Freediving is the breath-hold time of the sessions, counted apart — dry training is left out.").font(.footnote).foregroundStyle(Look.quiet)
            FactGrid(minimum: 150) {
                StatBlock("Scuba in all", HoursRules.text(minutes: figures.hours.scubaMinutes), symbol: "water.waves", tint: .royal)
                StatBlock("Freediving in all", HoursRules.text(seconds: figures.hours.freeSeconds), symbol: "lungs.fill", tint: .pink)
            }
            if !figures.decades.isEmpty {
                ForEach(figures.decades) { r in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(verbatim: r.label).font(.subheadline.weight(.bold))
                            Text("Scuba \(HoursRules.text(minutes: r.scubaMinutes))").font(.footnote).foregroundStyle(Tint.royal.color)
                            Text("Freediving \(HoursRules.text(seconds: r.freeSeconds))").font(.footnote).foregroundStyle(Tint.pink.color)
                        }
                        GeometryReader { g in
                            RoundedRectangle(cornerRadius: 3).fill(Tint.royal.color).frame(width: max(r.scubaMinutes > 0 ? 3 : 0, g.size.width * r.scubaMinutes / maxMinutes))
                        }.frame(height: 6)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(r.label): scuba \(HoursRules.text(minutes: r.scubaMinutes)), freediving \(HoursRules.text(seconds: r.freeSeconds))")
                }
            }
        }
        .part(.marigold)
        .accessibilityIdentifier("numbers.hours")
    }

    // MARK: Air use over the years

    @ViewBuilder private var sacCard: some View {
        if !figures.sac.isEmpty {
            Card {
                Heading("Air use over the years", symbol: "aqi.medium")
                Text(SacTrend.sentence(figures.sac)).font(.footnote).foregroundStyle(Look.quiet)
                CalculatedMark()
                Chart(figures.sac) { y in
                    LineMark(x: .value("Year", y.year), y: .value("Litres per minute", y.median)).foregroundStyle(Look.quiet.opacity(0.6)).lineStyle(StrokeStyle(lineWidth: 1))
                    PointMark(x: .value("Year", y.year), y: .value("Litres per minute", y.median)).foregroundStyle(Tint.lime.color).symbolSize(60)
                        .annotation(position: .top, spacing: 2) { Text(verbatim: Num.text(y.median)).font(.footnote).foregroundStyle(Look.text) }
                }
                .chartXScale(domain: ((figures.sac.first?.year ?? 0) - 1)...((figures.sac.last?.year ?? 0) + 1))
                .chartYScale(domain: 0...((figures.sac.map(\.median).max() ?? 20) * 1.3))
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 6)) { v in
                        AxisGridLine().foregroundStyle(Look.line)
                        AxisValueLabel { if let y = v.as(Int.self) { Text(verbatim: String(y)).foregroundStyle(Look.quiet).lineLimit(1).fixedSize() } }
                    }
                }
                .chartYAxis { AxisMarks { _ in AxisGridLine().foregroundStyle(Look.line); AxisValueLabel().foregroundStyle(Look.quiet) } }
                .chartPlotStyle { $0.padding(.trailing, 14) }
                .frame(height: 170)
                .accessibilityLabel(SacTrend.sentence(figures.sac))
                Text("One dot for each year: the middle air use of its dives, in litres per minute at the surface.").font(.footnote).foregroundStyle(Look.quiet)
            }
            .part(.lime)
            .accessibilityIdentifier("numbers.sacTrend")
        }
    }
}

// MARK: - 19. The world map

/// The colour of a decade: warm to cool, oldest to newest. Never teal.
enum Numbers010Decade {
    static let tints: [(decade: String, tint: Tint)] = [("1970s", .marigold), ("1980s", .amber), ("1990s", .coral), ("2000s", .magenta), ("2010s", .violet), ("2020s", .royal)]
    static func tint(_ decade: String) -> Tint {
        if let t = tints.first(where: { $0.decade == decade }) { return t.tint }
        return decade < "1970s" && !decade.isEmpty ? .paper : .silver
    }
}

struct Numbers010WorldMapCard: View {
    let sites: [WorldSite]
    let diverID: String
    var body: some View {
        Card {
            Heading("World map", symbol: "globe.europe.africa.fill")
            Text("Each square is a dive site, in the colour of the decade you first dived there.").font(.footnote).foregroundStyle(Look.quiet)
            Numbers010WorldMap(sites: sites).frame(height: 260).clipShape(RoundedRectangle(cornerRadius: 12))
            NavigationLink { Numbers010WorldMapPage(sites: sites) } label: { Label("Open the map full screen", systemImage: "arrow.up.left.and.arrow.down.right").frame(maxWidth: .infinity) }
                .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("numbers.worldMap.full")
        }
        .part(.sky)
        .accessibilityIdentifier("numbers.worldMap")
    }
}

struct Numbers010WorldMapPage: View {
    let sites: [WorldSite]
    var body: some View {
        Numbers010WorldMap(sites: sites, tall: true).ignoresSafeArea(edges: .bottom).navigationTitle("World map")
            .accessibilityIdentifier("numbers.worldMap.page")
    }
}

/// A MapKit map with a small SQUARE mark per site (round dots mean the water), a legend with counts, and a card for the tapped site.
struct Numbers010WorldMap: View {
    let sites: [WorldSite]
    var tall = false
    @State private var picked: String?

    var body: some View {
        let legend = WorldMapRules.legend(sites)
        ZStack(alignment: .bottom) {
            Map {
                ForEach(sites) { s in
                    Annotation("", coordinate: CLLocationCoordinate2D(latitude: s.latitude, longitude: s.longitude), anchor: .center) {
                        Button { picked = s.id } label: {
                            RoundedRectangle(cornerRadius: 2).fill(Numbers010Decade.tint(s.decade).color)
                                .frame(width: picked == s.id ? 16 : 11, height: picked == s.id ? 16 : 11)
                                .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(.white, lineWidth: 1.2))
                                .frame(width: 30, height: 30).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(s.name), \(Num.count(s.dives, "dive", "dives"))")
                    }
                }
            }
            .mapStyle(.standard)
            VStack(spacing: 4) {
                if let s = sites.first(where: { $0.id == picked }) {
                    NavigationLink(value: Route.site(s.id)) {
                        HStack(spacing: 8) {
                            RoundedRectangle(cornerRadius: 3).fill(Numbers010Decade.tint(s.decade).color).frame(width: 16, height: 16)
                            Text(verbatim: s.name).font(.headline).foregroundStyle(Look.text).lineLimit(1)
                            Text(verbatim: Num.count(s.dives, "dive", "dives")).font(.subheadline.weight(.bold)).foregroundStyle(Tint.sky.color)
                            Spacer(minLength: 4)
                            Text("Open").font(.subheadline.weight(.semibold)).foregroundStyle(Tint.sky.color)
                            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(Tint.sky.color)
                        }
                        .padding(6).frame(minHeight: 40).background(CardPaint(tint: .sky)).background(Look.bg, in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("numbers.worldMap.card")
                }
                Flow(spacing: 8) {
                    ForEach(legend, id: \.decade) { l in
                        HStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: 2).fill(Numbers010Decade.tint(l.decade).color).frame(width: 11, height: 11)
                            Text(verbatim: "\(l.decade.isEmpty ? "No year" : l.decade) · \(Num.count(l.sites, "site", "sites"))").font(.footnote.weight(.semibold)).foregroundStyle(Look.text)
                        }
                    }
                }
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(Look.bg.opacity(0.88), in: RoundedRectangle(cornerRadius: 10))
                .accessibilityIdentifier("numbers.worldMap.legend")
            }
            .padding(6)
        }
    }
}
