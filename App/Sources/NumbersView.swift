import SwiftUI
import Charts
import DiveCore

/// Numbers and records. Worked out once per change of the data (in the background), never per redraw.
struct NumbersView: View {
    @EnvironmentObject var store: Store
    @State private var whose = ""
    @State private var scuba = ScubaNumbers()
    @State private var free = FreeNumbers()
    @State private var tick = 0
    @State private var ready = false

    private struct Key: Equatable { var whose: String; var tick: Int }
    private var diverID: String { whose.isEmpty ? (store.me?.id ?? "") : whose }
    private var name: String { store.name(of: diverID) }

    var body: some View {
        Page {
            if let partner = store.partner, let me = store.me {
                Picker("Whose numbers", selection: Binding(get: { diverID }, set: { whose = $0 })) {
                    Text(me.firstName).tag(me.id); Text(partner.firstName).tag(partner.id)
                }
                .pickerStyle(.segmented).accessibilityIdentifier("numbers.whose")
            }
            if !ready {
                Card { Text("Counting …").font(.subheadline).foregroundStyle(Look.quiet) }
            } else if scuba.dives == 0 && free.sessions == 0 {
                EmptyInvite(symbol: "chart.bar", title: "Log your first dive and its numbers appear here.")
            } else {
                scubaCards
                Numbers010Cards(diverID: diverID)   // 0.10: year in review, hours, air use, world map
                freeCard
            }
        }
        .task(id: Key(whose: diverID, tick: tick)) {
            let d = store.data, id = diverID, other = store.partner?.id == id ? store.me?.id : store.partner?.id
            let r = await Task.detached(priority: .userInitiated) { (NumbersRules.scuba(d, diverID: id, otherID: other), NumbersRules.free(d, diverID: id)) }.value
            scuba = r.0; free = r.1; ready = true
        }
        .onReceive(store.$data.dropFirst().debounce(for: .milliseconds(500), scheduler: RunLoop.main)) { _ in tick += 1 }
    }

    // MARK: Scuba

    @ViewBuilder private var scubaCards: some View {
        if scuba.dives > 0 {
            Card {
                Heading("Scuba", symbol: Part.scuba.symbol)
                FactGrid(minimum: 150) {
                    StatBlock("Dives", Num.grouped(scuba.dives), symbol: "water.waves", tint: .royal)
                    StatBlock("Under water", NumbersRules.longTime(minutes: scuba.minutes), symbol: "timer", tint: .marigold)
                    StatBlock("Dive sites", Num.grouped(scuba.places), symbol: "mappin.and.ellipse", tint: .green)
                    StatBlock("Countries", Num.grouped(scuba.countries), symbol: "globe.europe.africa.fill", tint: .magenta)
                    if scuba.together > 0, let other = (store.partner?.id == diverID ? store.me : store.partner) {
                        StatBlock("Together with \(other.firstName)", Num.grouped(scuba.together), symbol: "person.2.fill", tint: .coral)
                    }
                }
            }.accessibilityIdentifier("numbers.totals")
            Card {
                Heading("Records", symbol: "trophy.fill")
                Text("Tap a record to open its dive.").font(.footnote).foregroundStyle(Look.quiet)
                ForEach(scuba.records) { r in
                    let look = Self.recordLook(r.title)
                    NavigationLink(value: Route.dive(r.diveID)) {
                        HStack(spacing: 8) {
                            IconBadge(symbol: look.symbol, tint: look.tint, size: 40)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(r.title).font(.caption.weight(.semibold)).foregroundStyle(look.tint.color)
                                Text(verbatim: r.value).font(.title3.weight(.bold))
                                if !r.detail.isEmpty { Text(r.detail).font(.footnote).foregroundStyle(Look.quiet) }
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(look.tint.color)
                        }
                        .frame(minHeight: 40).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(r.title) \(r.value), \(r.detail). Opens the dive.")
                    .accessibilityIdentifier("numbers.record.\(r.title)")
                }
            }
            if scuba.perYear.count > 0 {
                Card {
                    Heading("Dives per year", symbol: "chart.bar.fill")
                    Text(NumbersRules.yearSentence(scuba.perYear, noun: "dives")).font(.footnote).foregroundStyle(Look.quiet)
                    YearChart(years: scuba.perYear, tint: .royal).accessibilityIdentifier("numbers.chart.year")
                }
            }
            if !scuba.byWater.isEmpty {
                Card {
                    Heading("By water", symbol: "drop.fill")
                    Text(waterSentence).font(.footnote).foregroundStyle(Look.quiet)
                    Chart(scuba.byWater) { b in
                        BarMark(x: .value("Dives", b.count), y: .value("Water", b.label))
                            .foregroundStyle(Water.of(b.key).map { Look.water($0) } ?? Tint.silver.color)
                            .annotation(position: .trailing) { Text("\(b.label) · \(Num.grouped(b.count))").font(.footnote).foregroundStyle(Look.text) }
                    }
                    .chartXAxis(.hidden).chartYAxis(.hidden).chartXScale(range: .plotDimension(endPadding: 130))
                    .frame(height: CGFloat(scuba.byWater.count) * 34 + 10)
                    .accessibilityIdentifier("numbers.chart.water")
                }
            }
            if !scuba.byTick.isEmpty {
                Card {
                    Heading("By kind of dive", symbol: "square.grid.2x2.fill")
                    Text("What else applied to the dives: decompression, wreck, cave, night and so on.").font(.footnote).foregroundStyle(Look.quiet)
                    BarList(bars: scuba.byTick, palette: Self.rainbow).accessibilityIdentifier("numbers.chart.tick")
                }
            }
            Card {
                Heading("Depth", symbol: "arrow.down.to.line")
                Text("How many dives reached each depth, by their deepest point.").font(.footnote).foregroundStyle(Look.quiet)
                BarList(bars: scuba.depthBands, palette: [.sky, .royal, .violet, .magenta, .pink, .red]).accessibilityIdentifier("numbers.chart.depth")
            }
            if !scuba.topSites.isEmpty {
                Card {
                    Heading("Top dive sites", symbol: Part.sites.symbol)
                    BarList(bars: scuba.topSites, ranked: true, palette: [.green])
                    if !scuba.topCountries.isEmpty {
                        Heading("Top countries", symbol: "globe.europe.africa.fill")
                        BarList(bars: scuba.topCountries, ranked: true, palette: [.sky])
                    }
                }.accessibilityIdentifier("numbers.sites")
            }
            if !scuba.topBuddies.isEmpty {
                Card { Heading("Top buddies", symbol: "person.2.fill"); BarList(bars: scuba.topBuddies, ranked: true, palette: [.violet]) }.accessibilityIdentifier("numbers.buddies")
            }
        }
    }

    private var waterSentence: String {
        guard let top = scuba.byWater.max(by: { $0.count < $1.count }) else { return "" }
        return "Most dives were in \(top.label.lowercased()): \(Num.grouped(top.count)) of \(Num.grouped(scuba.dives)). Each bar has the colour of its water."
    }

    static let rainbow: [Tint] = [.pink, .marigold, .green, .coral, .violet, .sky, .lime, .magenta, .orange]

    /// The icon and colour of a record, from its words.
    static func recordLook(_ title: String) -> (symbol: String, tint: Tint) {
        let t = title.lowercased()
        if t.contains("deep") { return ("arrow.down.to.line", .royal) }
        if t.contains("long") { return ("timer", .violet) }
        if t.contains("cold") { return ("thermometer.snowflake", .sky) }
        if t.contains("warm") { return ("thermometer.sun.fill", .orange) }
        return ("medal.fill", .marigold)
    }

    // MARK: Freediving

    @ViewBuilder private var freeCard: some View {
        if free.sessions > 0 {
            Card {
                Heading("Freediving", symbol: Part.free.symbol)
                FactGrid(minimum: 150) { StatBlock("Sessions", Num.grouped(free.sessions), symbol: "lungs.fill", tint: .pink) }
            }
            if !free.bests.isEmpty {
                Card {
                    Heading("Personal bests", symbol: "trophy.fill")
                    Text("Clean training dives only. Tap to open the freediving logbook.").font(.footnote).foregroundStyle(Look.quiet)
                    ForEach(Array(free.bests.enumerated()), id: \.element.id) { i, b in
                        let tint = Self.rainbow[i % Self.rainbow.count]
                        NavigationLink(value: Route.part(.free)) {
                            HStack(spacing: 8) {
                                IconBadge(symbol: "figure.pool.swim", tint: tint, size: 40)
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(Discipline.of(b.discipline)?.title ?? b.discipline).font(.caption.weight(.semibold)).foregroundStyle(tint.color)
                                    HStack(spacing: 6) {
                                        Text(verbatim: FreeFormat.value(b.value, discipline: b.discipline)).font(.title3.weight(.bold))
                                        Text(Day.shown(b.day)).font(.footnote).foregroundStyle(Look.quiet)
                                    }
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(tint.color)
                            }
                            .frame(minHeight: 40).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }.accessibilityIdentifier("numbers.bests")
            }
            if !free.perYear.isEmpty {
                Card {
                    Heading("Sessions per year", symbol: "chart.bar.fill")
                    Text(NumbersRules.yearSentence(free.perYear, noun: "sessions")).font(.footnote).foregroundStyle(Look.quiet)
                    YearChart(years: free.perYear, tint: .pink)
                }
            }
        }
    }
}

/// A big figure in a full-colour block: a large icon, the name, the figure under it.
struct StatBlock: View {
    let name: String
    let value: String
    let symbol: String
    let tint: Tint
    init(_ name: String, _ value: String, symbol: String, tint: Tint) { self.name = name; self.value = value; self.symbol = symbol; self.tint = tint }
    var body: some View {
        HStack(spacing: 8) {
            Image(sign: symbol).font(.system(size: 20, weight: .bold)).foregroundStyle(tint.ink)
                .frame(width: 38, height: 38).background(tint.ink.opacity(0.16), in: RoundedRectangle(cornerRadius: 11)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(name).font(.caption.weight(.semibold)).lineLimit(2).minimumScaleFactor(0.8)
                Text(verbatim: value).font(.title2.weight(.bold)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(tint.ink)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8).padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.color, in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .combine)
    }
}

/// Bars on a true year axis: every year from the first to the last, a year without dives as an empty place.
struct YearChart: View {
    let years: [YearCount]
    var tint: Tint = .royal
    var body: some View {
        let span = max(1, years.count)
        Chart(years) { y in
            BarMark(x: .value("Year", y.year), y: .value("Dives", y.count)).foregroundStyle(tint.color).cornerRadius(2)
        }
        .chartXScale(domain: ((years.first?.year ?? 0) - 1)...((years.last?.year ?? 0) + 1))
        .chartXAxis {
            AxisMarks(values: .stride(by: span > 14 ? 5 : span > 7 ? 2 : 1)) { v in
                AxisGridLine().foregroundStyle(Look.line)
                AxisValueLabel { if let y = v.as(Int.self) { Text(verbatim: String(y)).foregroundStyle(Look.quiet).lineLimit(1).fixedSize() } }
            }
        }
        .chartYAxis { AxisMarks { _ in AxisGridLine().foregroundStyle(Look.line); AxisValueLabel().foregroundStyle(Look.quiet) } }
        .chartPlotStyle { $0.padding(.trailing, 14) }
        .frame(height: 170)
        .accessibilityLabel(NumbersRules.yearSentence(years, noun: "dives"))
    }
}

/// A short ranked list. `ranked` gives each row a numbered badge (1, 2, 3 …); otherwise each row is a plain coloured bar.
/// Colours come from `palette`, one after the other; the figure stands beside its name.
struct BarList: View {
    let bars: [CountBar]
    var ranked = false
    var palette: [Tint] = [.royal]
    private func tint(_ i: Int) -> Tint { palette[i % palette.count] }
    var body: some View {
        let top = max(1, bars.map(\.count).max() ?? 1)
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(bars.enumerated()), id: \.element.id) { i, b in
                let t = tint(i)
                HStack(spacing: 8) {
                    if ranked {
                        Text("\(i + 1)").font(.headline.weight(.bold)).foregroundStyle(t.ink)
                            .frame(width: 34, height: 34).background(t.color, in: RoundedRectangle(cornerRadius: 10)).accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 4) { Text(b.label); Text(verbatim: Num.grouped(b.count)).fontWeight(.bold).foregroundStyle(t.color) }.font(.subheadline)
                        GeometryReader { g in
                            RoundedRectangle(cornerRadius: 3).fill(t.color).frame(width: max(b.count > 0 ? 3 : 0, g.size.width * CGFloat(b.count) / CGFloat(top)))
                        }.frame(height: 6)
                    }
                }
                .accessibilityElement(children: .ignore).accessibilityLabel("\(ranked ? "Number \(i + 1), " : "")\(b.label): \(b.count)")
            }
        }
    }
}
