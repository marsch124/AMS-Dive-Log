import SwiftUI
import DiveCore

/// The frame of the app. iPhone: the board of tiles, and every part opens from its tile.
/// iPad and Mac: the parts in a sidebar, the board first.
struct MainView: View {
    @EnvironmentObject var store: Store
    @Environment(\.horizontalSizeClass) private var width
    @State private var path: [Route] = []
    @State private var selection: String? = "board"
    @State private var detailPath: [Route] = []
    @State private var logging: Logging?
    @State private var showKeys = (RunMode.showKey == "keys")

    var body: some View {
        Group {
            if store.data.liveDivers.isEmpty && store.fileState == .ready && !store.needsUpdate {
                WelcomeView()
            } else if width == .compact {
                NavigationStack(path: $path) {
                    BoardView(log: { logging = $0 })
                        .navigationDestination(for: Route.self) { $0.screen }
                }
            } else {
                NavigationSplitView {
                    List(selection: $selection) {
                        SideRow(title: "Board", symbol: "square.grid.2x2.fill", tint: .royal).tag("board" as String?)
                        ForEach(Part.allCases) { p in SideRow(title: p.title, symbol: p.symbol, tint: p.tint).tag(p.rawValue as String?).accessibilityIdentifier("side.\(p.rawValue)") }
                    }
                    .scrollContentBackground(.hidden)
                    .background(PageBackdrop())
                    .navigationTitle("Dive Log")
                    #if os(macOS)
                    .navigationSplitViewColumnWidth(min: 200, ideal: 230)
                    #endif
                } detail: {
                    NavigationStack(path: $detailPath) {
                        Group {
                            if let p = Part(rawValue: selection ?? "") { p.screen.navigationTitle(p.title) }
                            else { BoardView(log: { logging = $0 }, open: { selection = $0.rawValue }) }
                        }
                        .navigationDestination(for: Route.self) { $0.screen }
                        #if os(macOS)
                        .toolbarBackground(Look.bg, for: .windowToolbar)   // a page that does not scroll at the top gave a grey title bar
                        #endif
                    }
                }
                .onChange(of: selection) { _, _ in detailPath = [] }
            }
        }
        .background(PageBackdrop())
        .tint(Look.text)   // the frame's own buttons are white; every part then sets its own colour
        .overlay(alignment: .bottom) { ToastView() }
        .sheet(item: $logging) { l in
            switch l { case .scuba: DiveEditor().part(Part.scuba.tint); case .free: SessionEditor().part(Part.free.tint) }
        }
        .sheet(isPresented: $showKeys) { AllKeysSheet(isShown: $showKeys) }
        .modifier(AllKeysKeyCatcher())
        .macLookHooks()   // picture runs only (-show:mac…)
        .modifier(WalkShowHook())
        .onReceive(NotificationCenter.default.publisher(for: .showKeys)) { _ in if logging == nil { showKeys = true } }
        .onOpenURL { url in
            // amsdivelog://log/scuba and …/free: the "Log a dive" button on the iPhone's home screen.
            // amsdivelog://emergency: the Lock Screen emergency card opens the trip under way.
            if url.scheme == "amsdivelog", url.host == "emergency" {
                if let t = EmergencyRules.current(store.data.live(store.data.trips)) {
                    if width == .compact { path = [.part(.trips), .trip(t.id)] } else { selection = Part.trips.rawValue; path = [.trip(t.id)] }
                }
                return
            }
            guard url.scheme == "amsdivelog", url.host == "log" else { return }
            logging = url.lastPathComponent == "free" ? .free : .scuba
        }
        .onAppear {
            if let key = RunMode.openKey, let p = Part(rawValue: key) { if width == .compact { path = [.part(p)] } else { selection = p.rawValue } }
            if RunMode.showKey == "logScuba" { logging = .scuba }
            if RunMode.showKey == "logFree" { logging = .free }
            // Picture runs: "-route:dive=dive_2380" opens one page directly (after "-open:<part>", if given).
            if RunMode.isUITest, let r = RunMode.value("route").flatMap(Route.init(argument:)) {
                if width == .compact { path.append(r) } else { DispatchQueue.main.async { detailPath = [r] } }
            }
        }
    }
}

enum Logging: String, Identifiable { case scuba, free; var id: String { rawValue } }

/// A part in the sidebar (iPad, Mac): its icon in its own full-colour square, then its name.
struct SideRow: View {
    let title: String
    let symbol: String
    let tint: Tint
    var body: some View {
        HStack(spacing: 8) {
            IconBadge(symbol: FilledSymbol.of(symbol), tint: tint, size: 26)
            Text(title).foregroundStyle(Look.text)
        }
        .padding(.vertical, 1)
    }
}

// MARK: - The board of tiles

/// One tile: a name with its figure directly beside it (below it, on the same tile), and where it leads.
struct Tile: Identifiable {
    let key: String
    let title: String
    var figure: String = ""
    var line: String = ""
    let symbol: String
    var wide = false
    let route: Route
    /// 0.10: a tile that opens a screen of its own (not a `Route`).
    var custom: AnyView? = nil
    var id: String { key }
    /// The tile's colour: its part's; the two tiles that belong to no part have their own.
    var tint: Tint {
        switch key {
        case "together": .rose
        case "onThisDay": .periwinkle
        case "checkWalk": .amber
        case "yearReview": .marigold
        default: route.part.tint
        }
    }
}

struct BoardView: View {
    @EnvironmentObject var store: Store
    let log: (Logging) -> Void
    /// iPad and Mac: a part opens in the sidebar's own place.
    var open: ((Part) -> Void)? = nil
    @State private var arranging = false
    @State private var query = ""

    private var tiles: [Tile] {
        let d = store.data
        let me = store.me?.id ?? ""
        var out: [Tile] = []
        out.append(Tile(key: "dives", title: "Dives", figure: Num.grouped(d.diveCount(of: me)), symbol: Part.scuba.symbol, route: .part(.scuba)))
        if let partner = store.partner {
            out.append(Tile(key: "together", title: "With \(partner.firstName)", figure: Num.grouped(d.divesTogether(me, partner.id).count), symbol: "person.2", route: .part(.scuba)))
        }
        // 0.10: ALL the dives of this calendar day in earlier years ("3 dives · 1994, 2003, 2015"); a tap opens the list.
        let earlier = Numbers.onThisDay(d)
        if !earlier.isEmpty {
            out.append(Tile(key: "onThisDay", title: "On this day", line: OnThisDayRules.line(earlier), symbol: "calendar", wide: true, route: .part(.scuba), custom: AnyView(Numbers010OnThisDayList())))
        }
        // 0.10: last year in review, on the board in January.
        if let y = YearReviewRules.boardYear(), YearReviewRules.years(d, diverID: me).contains(y) {
            out.append(Tile(key: "yearReview", title: "Your \(String(y)) in review", line: "Dives, hours, new places and more", symbol: "calendar.badge.clock", wide: true, route: .part(.numbers), custom: AnyView(Numbers010YearReviewScreen(diverID: me, year: y))))
        }
        // 0.10: walk through the dives with a best guess to check, one after another.
        let toCheckDives = d.live(d.dives).filter { !$0.meta.toCheck.isEmpty }.count
        if toCheckDives > 0 {
            out.append(Tile(key: "checkWalk", title: "To check", figure: Num.grouped(toCheckDives), line: "Check one after another", symbol: "questionmark.circle", route: .part(.oldBooks), custom: AnyView(Numbers010CheckWalk())))
        }
        out.append(Tile(key: "free", title: "Freediving", figure: Num.grouped(d.liveSessions.count), line: d.liveSessions.count == 1 ? "session" : "sessions", symbol: Part.free.symbol, route: .part(.free)))
        let toCheck = BookRules.toCheckCount(d)
        out.append(Tile(key: "oldBooks", title: "Old logbooks", figure: Num.grouped(d.live(d.books).count), line: toCheck > 0 ? "\(Num.count(toCheck, "dive", "dives")) to check" : "", symbol: Part.oldBooks.symbol, route: .part(.oldBooks)))
        // The cave projects: how many, and how many of their dives sit on a map. Only once there is a project.
        let proj = MapSpots.summary(d)
        if proj.projects > 0 {
            // Second line: the project dived last, e.g. "Last: Box Ek · 2016".
            let last = proj.lastProject.map { "Last: \($0)" + (proj.lastYear.isEmpty ? "" : " · \(proj.lastYear)") }
            let line = ["\(Num.grouped(proj.onMap)) of \(Num.count(proj.dives, "dive", "dives")) on the map", last ?? ""].filter { !$0.isEmpty }.joined(separator: "\n")
            out.append(Tile(key: "projects", title: "Projects", figure: Num.grouped(proj.projects), line: line, symbol: "map", route: .part(.highlights)))
        }
        out.append(Tile(key: "highlights", title: "Highlights", figure: Num.grouped(d.live(d.highlights).count), symbol: Part.highlights.symbol, route: .part(.highlights)))
        out.append(Tile(key: "sites", title: "Dive sites", figure: Num.grouped(d.live(d.sites).count), symbol: Part.sites.symbol, route: .part(.sites)))
        out.append(Tile(key: "life", title: "Sea life", figure: Num.grouped(d.live(d.species).count), line: d.live(d.species).count == 1 ? "kind seen" : "kinds seen", symbol: Part.life.symbol, route: .part(.life)))
        out.append(Tile(key: "certificates", title: "Certificates", figure: Num.grouped(d.live(d.certificates).count), symbol: Part.certificates.symbol, route: .part(.certificates)))
        let taught = Numbers.teaching(d, diverID: me)
        out.append(Tile(key: "career", title: "Instructor career", figure: Num.grouped(taught.students), line: taught.students == 1 ? "student" : "students", symbol: Part.career.symbol, route: .part(.career)))
        out.append(Tile(key: "people", title: "People", figure: Num.grouped(d.live(d.contacts).count), symbol: Part.people.symbol, route: .part(.people)))
        out.append(Tile(key: "trips", title: "Trips", figure: Num.grouped(d.live(d.trips).count), symbol: Part.trips.symbol, route: .part(.trips)))
        out.append(Tile(key: "equipment", title: "Equipment", figure: Num.grouped(d.live(d.gear).filter { !$0.retired }.count), symbol: Part.equipment.symbol, route: .part(.equipment)))
        out.append(Tile(key: "planning", title: "Planning", figure: Num.grouped(d.live(d.events).count), line: d.live(d.events).count == 1 ? "plan" : "plans", symbol: Part.planning.symbol, route: .part(.planning)))
        let soon = DueRules.soon(d)
        out.append(Tile(key: "due", title: "Due soon", figure: Num.grouped(soon.count), line: soon.first.map { Day.shown($0.day) } ?? "", symbol: Part.due.symbol, route: .part(.due)))
        out.append(Tile(key: "numbers", title: "Numbers and records", symbol: Part.numbers.symbol, route: .part(.numbers)))
        out.append(Tile(key: "medical", title: "Medical and emergency", symbol: Part.medical.symbol, route: .part(.medical)))
        out.append(Tile(key: "settings", title: "Settings", symbol: Part.settings.symbol, route: .part(.settings)))
        // The owner's own order on this device; tiles he has not placed keep their built-in order after his.
        let order = store.device.tileOrder
        return out.enumerated().sorted { a, b in
            let ia = order.firstIndex(of: a.element.key) ?? (order.count + a.offset), ib = order.firstIndex(of: b.element.key) ?? (order.count + b.offset)
            return ia < ib
        }.map(\.element)
        // Tiles he has hidden in Settings stay off the board; Settings itself can never be hidden.
        .filter { $0.key == "settings" || !store.device.hiddenTiles.contains($0.key) }
    }

    var body: some View {
        Page {
            StorageNoticeView()
            Numbers010SearchBox(query: $query)   // 0.10: one search box for everything (⌘F)
            if query.trimmingCharacters(in: .whitespaces).isEmpty {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 6)], spacing: 6) {
                    ForEach(tiles) { t in tile(t) }
                }
                Text("To arrange the board: press and hold a tile, then drag it onto another tile.")
                    .font(.footnote).foregroundStyle(Look.quiet)
            }
        }
        .navigationTitle("Dive Log")
        .safeAreaInset(edge: .bottom) {
            // What the app is opened for: one tap to log. Two equal buttons, each in its logbook's colour.
            HStack(spacing: 6) {
                logButton("Log a dive", symbol: Part.scuba.symbol, tint: Part.scuba.tint, key: "board.log") { log(.scuba) }
                logButton("Log freediving", symbol: Part.free.symbol, tint: Part.free.tint, key: "board.logFree") { log(.free) }
            }
            .frame(maxWidth: 560)
            .padding(.horizontal, 8).padding(.top, 6).padding(.bottom, 4)
            .frame(maxWidth: .infinity)
            .background(LinearGradient(colors: [Look.bg.opacity(0), Look.bg, Look.bg], startPoint: .top, endPoint: .bottom))
        }
    }

    private func logButton(_ title: String, symbol: String, tint: Tint, key: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "plus.circle.fill").font(.title2.weight(.bold))
                Text(title).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                Image(sign: FilledSymbol.of(symbol)).font(.title3.weight(.semibold))
            }
            .foregroundStyle(tint.ink)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(tint.color, in: RoundedRectangle(cornerRadius: 14))
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(key)
    }

    @ViewBuilder private func tile(_ t: Tile) -> some View {
        // A tile is painted in its part's full colour: the large icon, the figure beside it, the name below.
        let tint = t.tint
        let label = VStack(alignment: .leading, spacing: 1) {
            HStack(alignment: .center, spacing: 6) {
                Image(sign: FilledSymbol.of(t.symbol)).font(.system(size: 30, weight: .semibold)).frame(height: 36)
                Spacer(minLength: 0)
                if !t.figure.isEmpty { Text(verbatim: t.figure).font(.title.weight(.bold)).lineLimit(1).minimumScaleFactor(0.6) }
            }
            Text(t.title).font(.subheadline.weight(.bold)).lineLimit(2)
            if t.line.contains("\n") {
                // Two short lines (the Projects tile): each stays on one line; a long name shrinks a little, then shortens in the middle.
                ForEach(t.line.components(separatedBy: "\n"), id: \.self) { l in
                    Text(verbatim: l).font(.footnote.weight(.medium)).lineLimit(1).minimumScaleFactor(0.8).truncationMode(.middle).opacity(0.85)
                }
            } else if !t.line.isEmpty { Text(verbatim: t.line).font(.footnote.weight(.medium)).lineLimit(2).opacity(0.85) }
        }
        .foregroundStyle(tint.ink)
        .frame(maxWidth: .infinity, minHeight: 58, maxHeight: .infinity, alignment: .topLeading)
        .padding(8)
        .background(LinearGradient(colors: [tint.color, tint.color.opacity(0.72)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 14))
        .background(Look.bg, in: RoundedRectangle(cornerRadius: 14))
        .contentShape(RoundedRectangle(cornerRadius: 14))
        Group {
            if let custom = t.custom {
                NavigationLink { custom } label: { label }.buttonStyle(.plain)
            } else if case .part(let p) = t.route, let open {
                Button { open(p) } label: { label }.buttonStyle(.plain)
            } else {
                NavigationLink(value: t.route) { label }.buttonStyle(.plain)
            }
        }
        .gridCellColumns(t.wide ? 2 : 1)
        .accessibilityIdentifier(t.key == "onThisDay" ? "board.onThisDay" : "tile.\(t.key)")
        .draggable(t.key)
        .dropDestination(for: String.self) { keys, _ in
            guard let moved = keys.first, moved != t.key else { return false }
            var order = tiles.map(\.key)
            guard let from = order.firstIndex(of: moved), let to = order.firstIndex(of: t.key) else { return false }
            order.remove(at: from)
            order.insert(moved, at: to)
            store.device.tileOrder = order
            return true
        }
    }
}

// MARK: - The first start

/// Asked once: whose logbook this is. Anna's dives are kept in the same logbook, with her own dive numbers.
struct WelcomeView: View {
    @EnvironmentObject var store: Store
    @State private var me = ""
    @State private var partner = ""
    var body: some View {
        Page {
            Image(systemName: "water.waves").font(.largeTitle).foregroundStyle(Look.quiet)
            Text("Welcome to your dive log").font(.title2.weight(.semibold))
            Text("Two divers share this logbook. Each has an own dive number; a dive you make together is entered once.").font(.subheadline).foregroundStyle(Look.quiet)
            Card {
                TextRow("Your name", text: $me)
                TextRow("Your dive partner's name (leave empty if none)", text: $partner)
            }
            Button("Start my logbook") { store.makeDivers(me: me, partner: partner) }
                .buttonStyle(MainButtonStyle())
                .disabled(me.trimmingCharacters(in: .whitespaces).isEmpty)
                .accessibilityIdentifier("welcome.start")
            JoinSharedButton()
            StorageNoticeView()
        }
    }
}
