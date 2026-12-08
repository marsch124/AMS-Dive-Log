import SwiftUI
import DiveCore

/// Settings: the divers, sync and storage, safety copies, the change log, the board, import, guide, version.
struct SettingsView: View {
    @EnvironmentObject var store: Store
    @State private var editingNames = false
    @State private var proof: String?
    /// "-open:settings -show:import" (tests and pictures) goes straight on to the import screen.
    @State private var showImport = RunMode.showKey == "import"

    var body: some View {
        Page {
            StorageNoticeView()
            diversCard
            SettingsSyncCard()
            ShareCard()
            SettingsCopiesCard()
            SettingsLogCard()
            Imports010WeatherBatchCard()
            boardCard
            Card {
                Heading("Bring in and help", symbol: "questionmark.circle")
                NavigationLink { ImportScreen().navigationTitle("Import") } label: { row("Import", "Dive-computer files, AMS Apnea, old notes", "square.and.arrow.down.fill", .lime) }
                    .buttonStyle(.plain).accessibilityIdentifier("settings.import")
                NavigationLink { GuideView().navigationTitle("How it works") } label: { row("How it works", "A picture guide to the whole app", "questionmark.circle.fill", .sky) }
                    .buttonStyle(.plain).accessibilityIdentifier("settings.guide")
                NavigationLink { WhatsNewView().navigationTitle("What's new") } label: { row("What's new", "Every version, newest first", "sparkles", .marigold) }
                    .buttonStyle(.plain).accessibilityIdentifier("settings.whatsnew")
                Fact("Version", AppVersion.number).accessibilityIdentifier("settings.version")
            }
        }
        .sheet(isPresented: $editingNames) { SettingsNamesSheet() }
        .navigationDestination(isPresented: $showImport) { ImportScreen().navigationTitle("Import") }
    }

    private func row(_ title: String, _ sub: String, _ symbol: String, _ tint: Tint) -> some View {
        HStack(spacing: 8) {
            IconBadge(symbol: symbol, tint: tint, size: 34)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(tint.color)
                Text(sub).font(.footnote).foregroundStyle(Look.quiet)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(tint.color)
        }
        .frame(minHeight: 40).contentShape(Rectangle())
    }

    private var diversCard: some View {
        Card {
            Heading("The two divers", symbol: "person.2.fill")
            FactGrid(minimum: 150) { ForEach(store.data.liveDivers) { d in Fact(d.id == store.me?.id ? "Owner" : "Other diver", d.name) } }
            ChoiceRow("Who uses this device", selection: Binding(get: { store.device.operatorID.isEmpty ? (store.me?.id ?? "") : store.device.operatorID },
                                                                 set: { store.device.operatorID = $0 }),
                      options: store.data.liveDivers.map { (value: $0.id, title: $0.name) }, none: nil)
                .accessibilityIdentifier("settings.operator")
            Text("The name goes into the change log with every change made on this device.").font(.footnote).foregroundStyle(Look.quiet)
            Button("Change names") { editingNames = true }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("settings.names")
        }
    }

    private var boardCard: some View {
        Card {
            Heading("The board", symbol: "square.grid.2x2.fill")
            Text("Choose which tiles show on the board of this device. Nothing is removed; a hidden tile is one tap away here.").font(.footnote).foregroundStyle(Look.quiet)
            Flow(spacing: 6) {
                ForEach(Part.allCases.filter { $0 != .settings }) { p in
                    let key = Self.tileKey(p)
                    let on = !store.device.hiddenTiles.contains(key)
                    Chip(title: p.title, symbol: p.symbol, on: on) {
                        if on { store.device.hiddenTiles.append(key) } else { store.device.hiddenTiles.removeAll { $0 == key } }
                    }.part(p.tint)
                }
            }
            // The Projects tile belongs to no part of its own: its chip stands here, in the Highlights colour.
            // Tiles that belong to no part of their own (Projects, To check, Year in review, On this day).
            Flow(spacing: 6) {
                ForEach([("projects", "Projects", "map", Part.highlights.tint), ("checkWalk", "To check", "questionmark.circle", Tint.amber),
                         ("yearReview", "Year in review", "calendar.badge.clock", Part.numbers.tint), ("onThisDay", "On this day", "calendar", Tint.periwinkle)], id: \.0) { key, title, symbol, tint in
                    let on = !store.device.hiddenTiles.contains(key)
                    Chip(title: title, symbol: symbol, on: on) {
                        if on { store.device.hiddenTiles.append(key) } else { store.device.hiddenTiles.removeAll { $0 == key } }
                    }.part(tint)
                }
            }
            Text("Settings always stays on the board.").font(.footnote).foregroundStyle(Look.quiet)
        }.accessibilityIdentifier("settings.board")
    }

    /// The key of the board tile of a part (the board's own keys).
    static func tileKey(_ p: Part) -> String {
        switch p { case .scuba: "dives"; case .free: "free"; default: p.rawValue }
    }
}

/// The names of the two divers, with Cancel and Save.
struct SettingsNamesSheet: View {
    @EnvironmentObject var store: Store
    @State private var names: [String: String] = [:]
    var body: some View {
        FormSheet(title: "The two divers", canSave: !names.values.contains { $0.trimmingCharacters(in: .whitespaces).isEmpty }, onSave: {
            for var d in store.data.liveDivers {
                let n = (names[d.id] ?? d.name).trimmingCharacters(in: .whitespaces)
                if n != d.name { d.name = n; store.put(d, in: \.divers) }
            }
        }) {
            Card {
                ForEach(store.data.liveDivers) { d in
                    TextRow(d.id == store.me?.id ? "Owner" : "Other diver", text: Binding(get: { names[d.id] ?? d.name }, set: { names[d.id] = $0 }))
                }
            }
        }
        .onAppear { names = Dictionary(uniqueKeysWithValues: store.data.liveDivers.map { ($0.id, $0.name) }) }
    }
}

struct SettingsSyncCard: View {
    @EnvironmentObject var store: Store
    private var state: String {
        if let p = store.saveProblem { return "Not saved: \(p)" }
        switch store.fileState {
        case .looking: return "Looking for your logbook in iCloud"
        case .waiting: return "Waiting for iCloud"
        case .damaged: return "The shared file could not be read"
        case .ready: return store.cloudState.isEmpty ? "Saved" : store.cloudState
        }
    }
    var body: some View {
        Card {
            Heading("Sync and storage", symbol: "icloud.fill")
            FactGrid(minimum: 160) {
                Fact("Kept in", store.syncPlace)
                Fact("State", state)
                if let t = store.lastSynced { Fact("Last synced", Day.shown(Day.text(t)) + " " + t.formatted(date: .omitted, time: .shortened)) }
                if store.conflictsMerged > 0 { Fact("Joined from two devices", Num.grouped(store.conflictsMerged)) }
            }
            if let n = store.storageNotice, store.fileState != .ready { Text(n).font(.footnote).foregroundStyle(Look.quiet) }
            Button { store.syncNow() } label: { Label(store.syncing ? "Syncing …" : "Sync now", systemImage: "arrow.triangle.2.circlepath") }
                .buttonStyle(SmallButtonStyle()).disabled(store.syncing).accessibilityIdentifier("settings.sync")
        }
        .onAppear { store.refreshCloudState() }
    }
}

struct SettingsCopiesCard: View {
    @EnvironmentObject var store: Store
    @State private var contents: [String: String] = [:]
    @State private var showAll = false
    @State private var putBack: URL?
    @State private var message: String?

    var body: some View {
        Card {
            Heading("Safety copies", symbol: "externaldrive.fill")
            Text("The app keeps a copy of the whole logbook every day, and before anything is put back.").font(.footnote).foregroundStyle(Look.quiet)
            if let t = store.data.settings.lastRestoreProofAt { Fact("Last proof that a copy can be read", Day.shown(Day.text(t))) }
            HStack(spacing: 8) {
                Button { message = store.writeCopy(named: "Copy") ? "A copy is made." : "The copy could not be made." } label: { Label("Make a copy", systemImage: "plus.square.on.square").frame(maxWidth: .infinity) }
                    .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("settings.copy")
                Button { message = store.proveRestore() ? "Proved: a copy was written, read back and matches the logbook." : "The proof failed. Nothing was changed." } label: { Label("Prove a copy", systemImage: "checkmark.shield").frame(maxWidth: .infinity) }
                    .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("settings.prove")
            }
            if let message { Text(message).font(.footnote) }
            CopyReminderRow()
            let shown = showAll ? store.safetyCopies : Array(store.safetyCopies.prefix(8))
            if shown.isEmpty { Text("No copy yet. Make one with the button above.").font(.subheadline).foregroundStyle(Look.quiet) }
            ForEach(shown, id: \.path) { url in
                let look = Self.look(url)
                HStack(alignment: .top, spacing: 8) {
                    IconBadge(symbol: look.symbol, tint: look.tint, size: 34)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Self.title(url)).font(.subheadline.weight(.semibold)).foregroundStyle(look.tint.color)
                        Text(when(url)).font(.footnote).foregroundStyle(Look.quiet)
                        Text(contents[url.path] ?? "Reading …").font(.footnote).foregroundStyle(Look.quiet)
                        Button("Put back from this copy") { putBack = url }.buttonStyle(SmallButtonStyle())
                    }
                }
                .padding(.vertical, 2)
                .accessibilityElement(children: .contain)
            }
            if store.safetyCopies.count > 8 {
                Button(showAll ? "Show fewer copies" : "Show all \(Num.grouped(store.safetyCopies.count)) copies") { showAll.toggle() }.buttonStyle(SmallButtonStyle())
            }
        }
        .accessibilityIdentifier("settings.copies")
        .task(id: (showAll ? store.safetyCopies : Array(store.safetyCopies.prefix(8))).map(\.path)) { await read() }
        .onAppear { store.refreshCopies() }
        .confirmationDialog("Put the logbook back as it was in this copy?", isPresented: Binding(get: { putBack != nil }, set: { if !$0 { putBack = nil } }), titleVisibility: .visible) {
            Button("Put back") { if let u = putBack { _ = store.restore(from: u) }; putBack = nil }
            Button("Cancel", role: .cancel) { putBack = nil }
        } message: {
            Text("First a copy of the logbook as it is now is kept, named \"Before putting back\". Then everything goes back to how it was in this copy. What you made after the copy is taken out of the logbook (it stays in the \"Before putting back\" copy and in the change log). Nothing is erased for good.")
        }
    }

    /// What each copy holds, read once per copy for as long as the app runs (a copy never changes;
    /// each one is a whole logbook, so reading all of them again on every visit kept the Mac busy).
    static var known: [String: String] = [:]

    private func read() async {
        let shown = showAll ? store.safetyCopies : Array(store.safetyCopies.prefix(8))
        for u in shown where contents[u.path] == nil {
            let key = u.path + "|" + (Store.signature(u) ?? "")
            if let text = Self.known[key] { contents[u.path] = text; continue }
            if Task.isCancelled { return }
            let text: String = await Task.detached(priority: .utility) {
                guard let d = (try? Data(contentsOf: u)).flatMap({ try? JSONDecoder.app.decode(AppData.self, from: $0) }) else { return "Could not be read" }
                let c = d.counts
                return "\(Num.count(c["dives"] ?? 0, "dive", "dives")), \(Num.count(c["sites"] ?? 0, "dive site", "dive sites"))"
            }.value
            Self.known[key] = text
            contents[u.path] = text
        }
    }
    static func title(_ u: URL) -> String {
        let n = u.deletingPathExtension().lastPathComponent
        if n.hasPrefix("Daily") { return "Daily copy" }
        if n.hasPrefix("Before putting back") { return "Kept before putting back" }
        if n.hasPrefix("Proof") { return "Proof copy" }
        return "Copy made by hand"
    }
    /// The icon and colour of a kind of copy.
    static func look(_ u: URL) -> (symbol: String, tint: Tint) {
        switch title(u) {
        case "Daily copy": ("calendar.badge.clock", .sky)
        case "Kept before putting back": ("arrow.uturn.backward.circle.fill", .orange)
        case "Proof copy": ("checkmark.shield.fill", .green)
        default: ("hand.tap.fill", .pink)
        }
    }
    private func when(_ u: URL) -> String {
        guard let d = store.mod(u) else { return u.lastPathComponent }
        return Day.shown(Day.text(d)) + " " + d.formatted(date: .omitted, time: .shortened)
    }
}

struct SettingsLogCard: View {
    @EnvironmentObject var store: Store
    @State private var lines: [ChangeLine] = []
    @State private var loaded = false
    @State private var more = 30
    var body: some View {
        Card {
            Heading("Change log", symbol: "clock.arrow.circlepath")
            Text("Every change: who made it, when, and what it was before. Newest first.").font(.footnote).foregroundStyle(Look.quiet)
            if !loaded { Text("Reading the log …").font(.footnote).foregroundStyle(Look.quiet) }
            else if lines.isEmpty { Text("Nothing logged yet.").font(.subheadline).foregroundStyle(Look.quiet) }
            ForEach(lines.prefix(more)) { l in
                let look = Self.look(l.action)
                HStack(alignment: .top, spacing: 8) {
                    IconBadge(symbol: look.symbol, tint: look.tint, size: 34)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(l.by) \(Self.verb(l.action)) a \(l.kind.lowercased())").font(.subheadline.weight(.semibold))
                        Text(Day.shown(Day.text(l.at)) + " " + l.at.formatted(date: .omitted, time: .shortened) + (l.device.isEmpty ? "" : " · " + l.device)).font(.footnote).foregroundStyle(look.tint.color)
                        ForEach(l.changes.prefix(3), id: \.self) { Text($0).font(.footnote).foregroundStyle(Look.quiet).lineLimit(2) }
                    }
                }
                .padding(.vertical, 2).accessibilityElement(children: .combine)
            }
            if lines.count > more { Button("Show 30 more") { more += 30 }.buttonStyle(SmallButtonStyle()) }
        }
        .accessibilityIdentifier("settings.log")
        .task { lines = await Task.detached { [store] in store.readLog() }.value; loaded = true }
    }
    /// The icon and colour of a kind of change.
    static func look(_ a: String) -> (symbol: String, tint: Tint) {
        switch a {
        case "new": ("plus.circle.fill", .green)
        case "changed": ("pencil.circle.fill", .orange)
        case "removed": ("minus.circle.fill", .red)
        case "put back": ("arrow.uturn.backward.circle.fill", .violet)
        case "imported": ("square.and.arrow.down.fill", .lime)
        case "checked": ("checkmark.seal.fill", .sky)
        default: ("ellipsis.circle.fill", .silver)
        }
    }
    static func verb(_ a: String) -> String {
        switch a { case "new": "made"; case "changed": "changed"; case "removed": "removed"; case "put back": "put back"; case "imported": "brought in"; case "checked": "checked"; default: a }
    }
}
