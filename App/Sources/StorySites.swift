import SwiftUI
import MapKit
import DiveCore

// Dive sites: a list grouped by country, a map with a pin per site (pins are the colour of the site's water),
// a page for each site, and the editor.

private enum SitesMode: String, CaseIterable, Identifiable {
    case list, map
    var id: String { rawValue }
    var title: String { self == .list ? "List" : "Map" }
}

struct SitesScreen: View {
    @EnvironmentObject var store: Store
    @State private var mode: SitesMode = .list
    @State private var search = ""
    @State private var editing: Site?
    @State private var selected: String?

    var body: some View {
        let sites = store.data.live(store.data.sites)
        let counts = StoryRules.diveCounts(bySite: store.data)
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                Button { editing = Site() } label: { Label("Add a dive site", systemImage: "plus") }
                    .buttonStyle(MainButtonStyle())
                    .keyboardShortcut("n", modifiers: [.command, .option])
                    .accessibilityIdentifier("sites.add")
                Picker("Show", selection: $mode) {
                    ForEach(SitesMode.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("sites.mode")
            }
            .padding(12)
            .frame(maxWidth: 900)
            if sites.isEmpty {
                Page { EmptyInvite(symbol: "map", title: "Add the places you dive. Each keeps its own text, depths and dives.") }
            } else if mode == .list {
                list(sites, counts)
            } else {
                mapView(sites, counts)
            }
        }
        .frame(maxWidth: .infinity)
        .background(Look.bg)
        .sheet(item: $editing) { SiteEditor(initial: $0, isNew: true) }
    }

    private func list(_ sites: [Site], _ counts: [String: Int]) -> some View {
        let groups = StoryRules.sitesByCountry(sites, search: search)
        return Page {
            TextRow("Search", text: $search, prompt: "Name, country or region").accessibilityIdentifier("sites.search")
            if groups.isEmpty { Text("No place matches.").font(.subheadline).foregroundStyle(Look.quiet) }
            ForEach(groups, id: \.country) { g in
                Heading(g.country.isEmpty ? "Country not said" : g.country, symbol: "globe")
                Card {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(g.sites.enumerated()), id: \.element.id) { i, s in
                            if i > 0 { Divider().overlay(Look.line) }
                            NavigationLink(value: Route.site(s.id)) {
                                HStack(spacing: 8) {
                                    WaterDot(water: s.water)
                                    Text(verbatim: s.name).font(.body)
                                    Text(verbatim: StoryRules.diveWord(counts[s.id] ?? 0)).font(.subheadline).foregroundStyle(Look.quiet)
                                    Spacer(minLength: 4)
                                    Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Look.quiet)
                                }
                                .frame(minHeight: 44).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(s.name), \(StoryRules.diveWord(counts[s.id] ?? 0))")
                            .accessibilityIdentifier("sites.row.\(s.id)")
                        }
                    }
                }
            }
        }
    }

    private func mapView(_ sites: [Site], _ counts: [String: Int]) -> some View {
        let placed = sites.filter { storyCoordinate($0.latitude, $0.longitude) != nil }
        let picked = sites.first { $0.id == selected }
        return ZStack(alignment: .bottom) {
            Map(selection: $selected) {
                ForEach(placed) { s in
                    if let c = storyCoordinate(s.latitude, s.longitude) {
                        // The pin is the colour of the site's water — the one thing colour tells in this app.
                        Marker(s.name, coordinate: c).tint(Water.of(s.water).map(Look.water) ?? Look.quiet).tag(s.id)
                    }
                }
            }
            .mapStyle(.standard)
            .accessibilityIdentifier("sites.map")
            VStack(spacing: 6) {
                if let picked {
                    NavigationLink(value: Route.site(picked.id)) {
                        HStack(spacing: 8) {
                            WaterDot(water: picked.water)
                            Text(verbatim: picked.name).font(.headline)
                            Text(verbatim: StoryRules.diveWord(counts[picked.id] ?? 0)).font(.subheadline).foregroundStyle(Look.quiet)
                            Spacer(minLength: 4)
                            Text("Open").font(.subheadline)
                            Image(systemName: "chevron.right").font(.footnote)
                        }
                        .padding(10).frame(minHeight: 44)
                        .background(Look.card, in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Look.line, lineWidth: 1))
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("sites.map.card")
                } else {
                    Text(placed.isEmpty ? "No place has coordinates yet. Add them when you change a site." : "Tap a pin to see the site.")
                        .font(.footnote).padding(8).background(Look.card.opacity(0.9), in: RoundedRectangle(cornerRadius: 8))
                }
                if sites.count > placed.count && !placed.isEmpty {
                    Text("\(Num.count(sites.count - placed.count, "site", "sites")) \(sites.count - placed.count == 1 ? "has" : "have") no coordinates yet.").font(.footnote).padding(6)
                        .background(Look.card.opacity(0.9), in: RoundedRectangle(cornerRadius: 8))
                }
            }
            .padding(12)
        }
        .foregroundStyle(Look.text)
    }
}

// MARK: - The page of one site

struct SitePage: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let siteID: String
    @State private var editing: Site?

    var body: some View {
        if let s = store.data.site(siteID) {
            content(s)
                .navigationTitle(s.name)
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItemGroup(placement: .primaryAction) {
                        Button("Change") { editing = s }.accessibilityIdentifier("site.change")
                        PrintButton(.site(s.id))
                        Button("Remove") { store.remove(s.id, in: \.sites, undoWord: "Dive site"); dismiss() }.accessibilityIdentifier("site.remove")
                    }
                }
                .sheet(item: $editing) { SiteEditor(initial: $0, isNew: false) }
        } else {
            Page { EmptyInvite(symbol: "map", title: "This dive site is not here any more.") }
        }
    }

    private func content(_ s: Site) -> some View {
        let facts = StoryRules.siteFacts(s.id, in: store.data)
        let dives = StoryRules.dives(atSite: s.id, in: store.data)
        let coord = storyCoordinate(s.latitude, s.longitude)
        let water = Water.of(s.water)
        let kinds = s.kinds.map { SiteKinds.title($0) }.joined(separator: ", ")
        return Page {
            if let coord {
                Map(initialPosition: .region(MKCoordinateRegion(center: coord, span: MKCoordinateSpan(latitudeDelta: 0.2, longitudeDelta: 0.2))), interactionModes: []) {
                    Marker(s.name, coordinate: coord).tint(water.map(Look.water) ?? Look.quiet)
                }
                .mapStyle(.hybrid)
                .frame(height: 200)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .accessibilityIdentifier("site.map")
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: s.name).font(.title2.weight(.semibold))
                Flow(spacing: 12) {
                    WaterLabel(water: s.water)
                    if !s.country.isEmpty || !s.region.isEmpty { Text(verbatim: [s.region, s.country].filter { !$0.isEmpty }.joined(separator: ", ")).font(.subheadline).foregroundStyle(Look.quiet) }
                }
            }
            Card {
                Heading("Facts", symbol: "info.circle")
                Flow(spacing: 14) {
                    if s.maxDepth > 0 { Fact("Max depth", Num.text(s.maxDepth) + " m") }
                    if facts.deepest > 0 { Fact("Deepest I logged", Num.text(facts.deepest) + " m") }
                    if !kinds.isEmpty { Fact("Entry", kinds) }
                    if let water { Fact("Water", water.title) }
                    if !s.country.isEmpty { Fact("Country", s.country) }
                    if !s.region.isEmpty { Fact("Region", s.region) }
                    if let c = coord { Fact("Coordinates", String(format: "%.4f, %.4f", c.latitude, c.longitude)) }
                }
                if !s.access.isEmpty { Fact("Getting in", s.access) }
                if !s.hazards.isEmpty { Fact("Hazards", s.hazards) }
            }
            if !s.text.isEmpty {
                Card {
                    Heading("About this place", symbol: "text.alignleft")
                    // The site's own words, exactly as written.
                    Text(verbatim: s.text).font(.body).lineSpacing(3).textSelection(.enabled).frame(maxWidth: 680, alignment: .leading)
                }
                .accessibilityIdentifier("site.text")
            }
            Card {
                Heading("\(StoryRules.diveWord(facts.count)) here", symbol: "water.waves")
                if facts.count > 0 {
                    Flow(spacing: 14) {
                        Fact("First dive", Day.shown(facts.first))
                        Fact("Last dive", Day.shown(facts.last))
                    }
                } else {
                    Text("No dive is logged here yet. Pick this place on a dive and it shows up here.").font(.subheadline).foregroundStyle(Look.quiet)
                }
            }
            .accessibilityIdentifier("site.summary")
            if !dives.isEmpty { StoryDiveList(title: "Dives here", symbol: "list.bullet", dives: dives, identifier: "site.dives") }
            if !s.fileIDs.isEmpty {
                Card {
                    Heading("Photos", symbol: "photo.on.rectangle")
                    FileStrip(title: "", ids: .constant(s.fileIDs), editable: false)
                }
            }
        }
    }
}

enum SiteKinds {
    static let all = ["shore", "boat", "pool", "quarry", "mine", "cave", "lake", "wreck"]
    static func title(_ raw: String) -> String { raw.prefix(1).uppercased() + raw.dropFirst() }
}

// MARK: - The editor

struct SiteEditor: View {
    @EnvironmentObject var store: Store
    let isNew: Bool
    @State private var draft: Site
    @State private var camera: MapCameraPosition
    @State private var pinVersion = 0
    @StateObject private var locator = StoryLocator()

    init(initial: Site, isNew: Bool) {
        self.isNew = isNew
        _draft = State(initialValue: initial)
        if let c = storyCoordinate(initial.latitude, initial.longitude) {
            _camera = State(initialValue: .region(MKCoordinateRegion(center: c, span: MKCoordinateSpan(latitudeDelta: 0.3, longitudeDelta: 0.3))))
        } else {
            _camera = State(initialValue: .automatic)
        }
    }

    var body: some View {
        let coord = storyCoordinate(draft.latitude, draft.longitude)
        FormSheet(title: isNew ? "New dive site" : "Change dive site", canSave: !draft.name.trimmingCharacters(in: .whitespaces).isEmpty, onSave: save) {
            Card {
                TextRow("Name", text: $draft.name).accessibilityIdentifier("site.edit.name")
                TextRow("Country", text: $draft.country)
                TextRow("Region", text: $draft.region)
                ChoiceRow("Water", selection: $draft.water, options: Water.allCases.map { ($0.rawValue, $0.title) })
                FieldBox(name: "Entry and kind of place") {
                    Flow {
                        ForEach(SiteKinds.all, id: \.self) { k in
                            Chip(title: SiteKinds.title(k), on: draft.kinds.contains(k)) {
                                if let i = draft.kinds.firstIndex(of: k) { draft.kinds.remove(at: i) } else { draft.kinds.append(k) }
                            }
                        }
                    }
                }
                NumberRow("Max depth", value: $draft.maxDepth, unit: "m")
            }
            Card {
                Heading("Where on the map", symbol: "mappin.and.ellipse")
                HStack(spacing: 8) {
                    OptNumberRow("Latitude", value: $draft.latitude, unit: "°")
                    OptNumberRow("Longitude", value: $draft.longitude, unit: "°")
                }
                .id(pinVersion)
                Text("Type the coordinates, or tap the map to put the pin there.").font(.footnote).foregroundStyle(Look.quiet)
                MapReader { proxy in
                    Map(position: $camera) {
                        if let coord { Marker(draft.name.isEmpty ? "Here" : draft.name, coordinate: coord).tint(Water.of(draft.water).map(Look.water) ?? Look.quiet) }
                    }
                    .mapStyle(.standard)
                    .onTapGesture { point in
                        if let c = proxy.convert(point, from: .local) { place(c.latitude, c.longitude) }
                    }
                }
                .frame(height: 240)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .accessibilityIdentifier("site.edit.map")
                HStack(spacing: 8) {
                    Button { locator.ask() } label: { Label("Use my place", systemImage: "location") }
                        .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("site.edit.useMyPlace")
                    if coord != nil {
                        Button("Take the pin away") { draft.latitude = nil; draft.longitude = nil; pinVersion += 1 }.buttonStyle(SmallButtonStyle())
                    }
                }
                if !locator.message.isEmpty { Text(locator.message).font(.footnote).foregroundStyle(Look.quiet) }
            }
            .onChange(of: locator.fix) { _, f in
                guard let f else { return }
                place(f.lat, f.lon)
                camera = .region(MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: f.lat, longitude: f.lon), span: MKCoordinateSpan(latitudeDelta: 0.1, longitudeDelta: 0.1)))
            }
            Card {
                NoteRow("About this place (kept as you write it)", text: $draft.text, minHeight: 120)
                NoteRow("Getting in", text: $draft.access, minHeight: 50)
                NoteRow("Hazards", text: $draft.hazards, minHeight: 50)
            }
            Card {
                Heading("Photos", symbol: "photo.on.rectangle")
                FileStrip(title: "", ids: $draft.fileIDs)
            }
        }
    }

    private func place(_ lat: Double, _ lon: Double) {
        draft.latitude = (lat * 100_000).rounded() / 100_000
        draft.longitude = (lon * 100_000).rounded() / 100_000
        pinVersion += 1
    }

    private func save() {
        var s = draft
        s.name = s.name.trimmingCharacters(in: .whitespaces)
        store.put(s, in: \.sites)
    }
}
