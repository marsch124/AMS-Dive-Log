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
                Flow(spacing: 14) {
                    Fact("Dives", Num.grouped(scuba.dives))
                    Fact("Under water", NumbersRules.longTime(minutes: scuba.minutes))
                    Fact("Dive sites", Num.grouped(scuba.places))
                    Fact("Countries", Num.grouped(scuba.countries))
                    if scuba.together > 0, let other = (store.partner?.id == diverID ? store.me : store.partner) {
                        Fact("Dives together with \(other.firstName)", Num.grouped(scuba.together))
                    }
                }
            }.accessibilityIdentifier("numbers.totals")
            Card {
                Heading("Records", symbol: "medal")
                Text("Tap a record to open its dive.").font(.footnote).foregroundStyle(Look.quiet)
                ForEach(scuba.records) { r in
                    NavigationLink(value: Route.dive(r.diveID)) {
                        HStack(spacing: 6) {
                            VStack(alignment: .leading, spacing: 0) {
                                HStack(spacing: 4) { Text(r.title).foregroundStyle(Look.quiet); Text(verbatim: r.value).fontWeight(.semibold) }.font(.subheadline)
                                if !r.detail.isEmpty { Text(r.detail).font(.footnote).foregroundStyle(Look.quiet) }
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Look.quiet)
                        }
                        .frame(minHeight: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(r.title) \(r.value), \(r.detail). Opens the dive.")
                    .accessibilityIdentifier("numbers.record.\(r.title)")
                }
            }
            if scuba.perYear.count > 0 {
                Card {
                    Heading("Dives per year", symbol: "calendar")
                    Text(NumbersRules.yearSentence(scuba.perYear, noun: "dives")).font(.footnote).foregroundStyle(Look.quiet)
                    YearChart(years: scuba.perYear).accessibilityIdentifier("numbers.chart.year")
                }
            }
            if !scuba.byWater.isEmpty {
                Card {
                    Heading("By water", symbol: "drop")
                    Text(waterSentence).font(.footnote).foregroundStyle(Look.quiet)
                    Chart(scuba.byWater) { b in
                        BarMark(x: .value("Dives", b.count), y: .value("Water", b.label))
                            .foregroundStyle(Water.of(b.key).map { Look.water($0) } ?? Look.quiet)
                            .annotation(position: .trailing) { Text("\(b.label) · \(Num.grouped(b.count))").font(.footnote).foregroundStyle(Look.text) }
                    }
                    .chartXAxis(.hidden).chartYAxis(.hidden).chartXScale(range: .plotDimension(endPadding: 130))
                    .frame(height: CGFloat(scuba.byWater.count) * 34 + 10)
                    .accessibilityIdentifier("numbers.chart.water")
                }
            }
            if !scuba.byTick.isEmpty {
                Card {
                    Heading("By kind of dive", symbol: "tag")
                    Text("What else applied to the dives: decompression, wreck, cave, night and so on.").font(.footnote).foregroundStyle(Look.quiet)
                    BarList(bars: scuba.byTick).accessibilityIdentifier("numbers.chart.tick")
                }
            }
            Card {
                Heading("Depth", symbol: "arrow.down.to.line")
                Text("How many dives reached each depth, by their deepest point.").font(.footnote).foregroundStyle(Look.quiet)
                BarList(bars: scuba.depthBands).accessibilityIdentifier("numbers.chart.depth")
            }
            if !scuba.topSites.isEmpty {
                Card {
                    Heading("Top dive sites", symbol: Part.sites.symbol)
                    BarList(bars: scuba.topSites)
                    if !scuba.topCountries.isEmpty {
                        Heading("Top countries", symbol: "globe")
                        BarList(bars: scuba.topCountries)
                    }
                }.accessibilityIdentifier("numbers.sites")
            }
            if !scuba.topBuddies.isEmpty {
                Card { Heading("Top buddies", symbol: "person.2"); BarList(bars: scuba.topBuddies) }.accessibilityIdentifier("numbers.buddies")
            }
        }
    }

    private var waterSentence: String {
        guard let top = scuba.byWater.max(by: { $0.count < $1.count }) else { return "" }
        return "Most dives were in \(top.label.lowercased()): \(Num.grouped(top.count)) of \(Num.grouped(scuba.dives)). The colour is the water."
    }

    // MARK: Freediving

    @ViewBuilder private var freeCard: some View {
        if free.sessions > 0 {
            Card {
                Heading("Freediving", symbol: Part.free.symbol)
                Fact("Sessions", Num.grouped(free.sessions))
            }
            if !free.bests.isEmpty {
                Card {
                    Heading("Personal bests", symbol: "medal")
                    Text("Clean training dives only. Tap to open the freediving logbook.").font(.footnote).foregroundStyle(Look.quiet)
                    ForEach(free.bests) { b in
                        NavigationLink(value: Route.part(.free)) {
                            HStack(spacing: 6) {
                                Text(Discipline.of(b.discipline)?.title ?? b.discipline).foregroundStyle(Look.quiet)
                                Text(verbatim: FreeFormat.value(b.value, discipline: b.discipline)).fontWeight(.semibold)
                                Text(Day.shown(b.day)).font(.footnote).foregroundStyle(Look.quiet)
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Look.quiet)
                            }
                            .font(.subheadline).frame(minHeight: 44).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }.accessibilityIdentifier("numbers.bests")
            }
            if !free.perYear.isEmpty {
                Card {
                    Heading("Sessions per year", symbol: "calendar")
                    Text(NumbersRules.yearSentence(free.perYear, noun: "sessions")).font(.footnote).foregroundStyle(Look.quiet)
                    YearChart(years: free.perYear)
                }
            }
        }
    }
}

/// Bars on a true year axis: every year from the first to the last, a year without dives as an empty place.
struct YearChart: View {
    let years: [YearCount]
    var body: some View {
        let span = max(1, years.count)
        Chart(years) { y in
            BarMark(x: .value("Year", y.year), y: .value("Dives", y.count)).foregroundStyle(Look.text.opacity(0.85))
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

/// A short ranked list as plain bars in one quiet colour (never the water colours), the figure beside its name.
struct BarList: View {
    let bars: [CountBar]
    var body: some View {
        let top = max(1, bars.map(\.count).max() ?? 1)
        VStack(alignment: .leading, spacing: 4) {
            ForEach(bars) { b in
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 4) { Text(b.label).foregroundStyle(Look.quiet); Text(verbatim: Num.grouped(b.count)).fontWeight(.semibold) }.font(.subheadline)
                    GeometryReader { g in
                        RoundedRectangle(cornerRadius: 3).fill(Look.text.opacity(0.8)).frame(width: max(b.count > 0 ? 3 : 0, g.size.width * CGFloat(b.count) / CGFloat(top)))
                    }.frame(height: 6)
                }
                .accessibilityElement(children: .ignore).accessibilityLabel("\(b.label): \(b.count)")
            }
        }
    }
}
