import SwiftUI
import DiveCore

/// The scuba logbook: newest dive first, grouped by year, fast with thousands of dives (rows are built only when they scroll into view).
struct ScubaLogScreen: View {
    @EnvironmentObject var store: Store
    @State private var index: LogbookIndex?
    @State private var filter = LogbookFilter()
    @State private var showFilters = false
    @State private var logging = false
    @State private var printing: ScubaPrintTarget?

    private var ownerID: String { store.me?.id ?? "" }
    private var partnerID: String { store.partner?.id ?? "" }

    var body: some View {
        let rows = index?.rows(filter, ownerID: ownerID, partnerID: partnerID) ?? []
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 6, pinnedViews: []) {
                header(count: rows.count)
                if let index {
                    if index.newest.isEmpty {
                        EmptyInvite(symbol: "water.waves", title: "Log your first dive", button: "Log a dive") { logging = true }
                    } else if rows.isEmpty {
                        EmptyInvite(symbol: "magnifyingglass", title: "No dive fits this. Change the words or the filters.")
                    } else {
                        ForEach(LogbookRules.yearGroups(rows), id: \.year) { group in
                            yearHeading(group.year, group.dives.count)
                            ForEach(group.dives, id: \.id) { d in
                                LogbookRow(dive: d, index: index, filter: filter, ownerID: ownerID, partnerID: partnerID)
                            }
                        }
                    }
                } else {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 8)
                }
            }
            .padding(.horizontal, 8).padding(.vertical, 6)
            .frame(maxWidth: 900, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(PageBackdrop())
        .foregroundStyle(Look.text)
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            // A solid bar of the page's own deep blue, so the last row never shows through under the button.
            Button { logging = true } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus.circle.fill").font(.title2.weight(.bold))
                    Text("Log a dive")
                    Image(sign: FilledSymbol.of(Part.scuba.symbol)).font(.title3.weight(.semibold))
                }
            }
            .buttonStyle(MainButtonStyle())
            .frame(maxWidth: 420)
            .keyboardShortcut("n", modifiers: [.command, .option])
            .accessibilityIdentifier("scuba.log")
            .padding(.horizontal, 8).padding(.top, 6).padding(.bottom, 4)
            .frame(maxWidth: .infinity)
            .background(alignment: .top) { Look.bg.overlay(alignment: .top) { Rectangle().fill(Look.line).frame(height: 1) } }
        }
        .sheet(isPresented: $logging) { DiveEditor() }
        .sheet(item: $printing) { PrintSheet(what: $0.what) }
        .toolbar { ToolbarItem(placement: .primaryAction) { printMenu } }
        .task(id: store.data.savedAt) { index = LogbookIndex(store.data) }
        .onAppear { if RunMode.showKey == "scubaFilters" { showFilters = true } }
        .accessibilityIdentifier("scuba.screen")
    }

    // MARK: Print

    /// The diver shown: the partner's logbook when only the partner is chosen, otherwise the owner's.
    private var shownDiverID: String { filter.who == .partner && !partnerID.isEmpty ? partnerID : ownerID }

    private var printMenu: some View {
        let who = shownDiverID
        let years = Set(store.data.live(store.data.dives).filter { d in d.parts.contains { $0.diverID == who } }.compactMap { Int(Day.year($0.day)) }).sorted(by: >)
        return Menu {
            Button("Whole logbook of \(store.name(of: who))") { printing = ScubaPrintTarget(what: .logbook(diverID: who)) }
            ForEach(years, id: \.self) { y in
                Button { printing = ScubaPrintTarget(what: .year(y, diverID: who)) } label: { Text(verbatim: "Year book \(y)") }
            }
        } label: { Label("Print or share", systemImage: "printer") }
        .accessibilityIdentifier("print.button")
    }

    // MARK: Top of the list

    @ViewBuilder private func header(count: Int) -> some View {
        let d = store.data
        let mine = d.diveCount(of: ownerID)
        VStack(alignment: .leading, spacing: 6) {
            if let partner = store.partner {
                Picker("Whose dives", selection: $filter.who) {
                    Text(store.me?.firstName ?? "Me").tag(LogbookWho.owner)
                    Text(partner.firstName).tag(LogbookWho.partner)
                    Text("Both").tag(LogbookWho.both)
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("scuba.who")
            }
            HStack(spacing: 6) {
                IconBadge(symbol: "magnifyingglass", tint: .sky, size: 34)
                TextField("Search place, buddy or notes", text: $filter.query)
                    .textFieldStyle(.plain)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("scuba.search")
                if !filter.query.isEmpty {
                    Button { filter.query = "" } label: { Image(systemName: "xmark.circle.fill").font(.title3).frame(width: 44, height: 36) }
                        .buttonStyle(.plain).foregroundStyle(Tint.coral.color).accessibilityLabel("Clear the search")
                }
            }
            .padding(.horizontal, 4).frame(minHeight: 40).background(Look.field, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Tint.sky.color.opacity(0.7), lineWidth: 1.5))
            HStack(spacing: 6) {
                Button { withAnimation { showFilters.toggle() } } label: {
                    Label(filterWord, systemImage: "line.3.horizontal.decrease.circle")
                }
                .buttonStyle(SmallButtonStyle())
                .accessibilityIdentifier("scuba.filters")
                if !filter.waters.isEmpty || !filter.ticks.isEmpty {
                    Button("Clear filters") { filter.waters = []; filter.ticks = [] }.buttonStyle(SmallButtonStyle())
                }
                Spacer(minLength: 0)
                Fact(filter.isNarrowed ? "Shown" : "Dives", Num.grouped(count))
                    .accessibilityIdentifier("scuba.count")
                if !filter.isNarrowed && filter.who == .both && mine > 0 { Fact("Mine", Num.grouped(mine)) }
            }
            if showFilters { filters }
        }
    }

    private var filterWord: String {
        let n = filter.waters.count + filter.ticks.count
        return n == 0 ? "Filter by water and tick" : "Filtered: \(n)"
    }

    private var filters: some View {
        Card {
            Heading("Filters", symbol: "line.3.horizontal.decrease.circle")
            FieldBox(name: "Water") {
                Flow(spacing: 4) {
                    ForEach(Water.allCases) { w in
                        LogbookWaterChip(water: w, on: filter.waters.contains(w.rawValue)) { toggle(&filter.waters, w.rawValue) }
                    }
                }
            }
            FieldBox(name: "What else applies") {
                VStack(alignment: .leading, spacing: 2) {
                    Flow(spacing: 4) {
                        ForEach(DiveTick.allCases) { t in
                            Chip(title: t.title, symbol: FilledSymbol.of(t.symbol), on: filter.ticks.contains(t.rawValue)) { toggle(&filter.ticks, t.rawValue) }
                                .part(LogbookLook.tint(t))
                        }
                    }
                    Text("A dive must have every one you pick.").font(.footnote).foregroundStyle(Look.quiet)
                }
            }
        }
    }

    private func toggle(_ set: inout Set<String>, _ v: String) { if set.contains(v) { set.remove(v) } else { set.insert(v) } }

    private func yearHeading(_ year: String, _ count: Int) -> some View {
        let tint = LogbookLook.yearTint(year)
        return HStack(spacing: 6) {
            IconBadge(symbol: "calendar", tint: tint, size: 30)
            Text(verbatim: year.isEmpty ? "Year not known" : year).font(.title3.weight(.bold)).foregroundStyle(tint.color)
            Text(verbatim: Num.count(count, "dive", "dives")).font(.footnote.weight(.semibold)).foregroundStyle(tint.ink)
                .padding(.horizontal, 7).frame(minHeight: 22).background(tint.color, in: Capsule())
            Spacer(minLength: 0)
        }
        .padding(.top, 4)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// One dive in the list: water dot, number, day, place, depth and time each beside its name, and the marks.
struct LogbookRow: View {
    let dive: Dive
    let index: LogbookIndex
    let filter: LogbookFilter
    let ownerID: String
    let partnerID: String
    @EnvironmentObject var store: Store

    /// Whose figures the row shows: the diver picked in the switch; with "Both", the owner's, else the partner's.
    private var shownDiver: String {
        switch filter.who {
        case .owner: ownerID
        case .partner: partnerID
        case .both: dive.parts.contains { $0.diverID == ownerID } ? ownerID : (dive.parts.first?.diverID ?? ownerID)
        }
    }

    var body: some View {
        let who = shownDiver
        let part = dive.parts.first { $0.diverID == who } ?? dive.parts.first
        let byDate = index.countByDate[part?.diverID ?? who]?[dive.id]
        let number = LogbookRules.numberWords(written: part?.number ?? "", byDate: byDate)
        let place = index.place[dive.id] ?? ""
        let level = Completeness.of(dive, place: place)
        let alsoName = filter.who == .both && dive.parts.count > 1 ? "with \(store.name(of: dive.parts.first { $0.diverID != part?.diverID }?.diverID ?? ""))" : ""
        let kinds = dive.ticks.compactMap { DiveTick(rawValue: $0) }
        let paint = kinds.first.map(LogbookLook.tint) ?? .royal
        NavigationLink(value: Route.dive(dive.id)) {
            HStack(alignment: .top, spacing: 8) {
                LogbookWaterMark(water: dive.water, size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(verbatim: "Dive \(number)").font(.headline)
                        if index.stars.contains(dive.id) { StarMark() }
                        Spacer(minLength: 0)
                    }
                    Text(verbatim: [dive.day.isEmpty ? "Day not known" : Day.shown(dive.day), place.isEmpty ? "Place not said" : place, alsoName].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.subheadline).foregroundStyle(Look.quiet).lineLimit(2)
                    if let p = part, p.maxDepth > 0 || p.minutes > 0 {
                        HStack(spacing: 10) {
                            if p.maxDepth > 0 { Fact("Max depth", Num.text(p.maxDepth) + " m") }
                            if p.minutes > 0 { Fact("Dive time", Num.minutes(p.minutes)) }
                        }
                    }
                    if let s = Numbers010Cache.shared.interval(for: dive, diverID: part?.diverID ?? who, data: store.data) {   // 0.10 numbers lane
                        Label(s.short, systemImage: "hourglass").font(.footnote).foregroundStyle(Tint.sky.color).accessibilityIdentifier("dive.surfaceInterval.row")
                    }
                    Flow(spacing: 4) {
                        ForEach(kinds.prefix(3)) { LogbookTickBadge(tick: $0, raw: $0.rawValue) }
                        if kinds.count > 3 { Text(verbatim: "+\(kinds.count - 3)").font(.caption.weight(.semibold)).foregroundStyle(Look.quiet) }
                        if !dive.meta.toCheck.isEmpty { ToCheckMark() }
                        CompletenessMark(level: level)
                    }
                }
                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(paint.color).padding(.top, 10)
            }
            .padding(6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CardPaint(tint: paint))
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(spoken(number: number, part: part, place: place, level: level))
        .accessibilityIdentifier("scuba.row.\(dive.id)")
    }

    private func spoken(number: String, part: DiverPart?, place: String, level: Completeness) -> String {
        var s = "Dive \(number), \(dive.day.isEmpty ? "day not known" : Day.shown(dive.day)), \(place.isEmpty ? "place not said" : place)"
        if let p = part, p.maxDepth > 0 { s += ", max depth \(Num.text(p.maxDepth)) metres" }
        if let p = part, p.minutes > 0 { s += ", \(Num.minutes(p.minutes))" }
        if index.stars.contains(dive.id) { s += ", starred" }
        if !dive.meta.toCheck.isEmpty { s += ", to check" }
        return s + ", completeness \(level.title)"
    }
}

/// What the scuba list asked to print (the year book or the whole logbook of the diver shown).
struct ScubaPrintTarget: Identifiable {
    let id = UUID()
    let what: PrintWhat
}
