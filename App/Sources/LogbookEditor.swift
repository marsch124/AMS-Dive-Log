import SwiftUI
import PhotosUI
import DiveCore

/// The fields of one scuba dive, new or changed.
/// - `diveID` nil = a new dive, started from the last dive of the same kind.
/// - `fromPlanID`: a plan event (Planning) whose dive plan fills the "planned" side.
/// - `scan`: the scanned logbook page this dive is typed from (Old logbooks); it is saved on the dive.
/// - `forDiverID`: whose logbook is being typed ("" or nil = the owner's; the partner can be added on the same dive).
/// - `embedded`: true = shown inside another page (beside a scanned page), with its own Cancel and Save row and no sheet;
///   after Save it calls `onSaved(diveID)` and clears itself for the next dive (next number, same day and place).
struct DiveEditor: View {
    var diveID: String? = nil
    var fromPlanID: String? = nil
    var scan: ScanRef? = nil
    var forDiverID: String? = nil
    var embedded = false
    var onSaved: ((String) -> Void)? = nil
    /// 0.10 (42): the dive number being typed, told to the old-logbook desk so its scan follows that dive.
    var typedNumber: Binding<String>? = nil
    /// 0.10 (43): date and depth read from the scan; the desk sets it when he presses "Use", the editor fills the empty fields.
    var suggestion: Binding<ScanSuggestion?>? = nil

    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var gone = false
    @State private var askRemovePartner = false
    @State private var dive = Dive()
    @State private var baseline = Dive()
    @State private var ready = false
    @State private var extra: Set<Panel> = []
    @State private var partnerOn = false
    @State private var stashed: DiverPart?
    @State private var drawing: DrawingTarget?
    @State private var dayPhotos = false
    @State private var wetPick: [PhotosPickerItem] = []
    @State private var wetMessage = ""
    @State private var wetBusy = false
    @State private var wetCamera = false

    private enum DrawingTarget: Identifiable {
        case signature(diverID: String), otherSignature, sketch
        var id: String { switch self { case .signature(let d): "sig_\(d)"; case .otherSignature: "other"; case .sketch: "sketch" } }
    }

    // MARK: Who

    private var primaryID: String { (forDiverID ?? "").isEmpty ? (store.me?.id ?? "") : forDiverID! }
    private var secondID: String {
        store.data.liveDivers.first { $0.id != primaryID }?.id ?? ""
    }
    private var panels: Set<Panel> { Set(Panel.shown(for: dive)).union(extra) }

    // MARK: Body

    @State private var openLists: Set<String> = []
    private var listOpen: Bool { !openLists.isEmpty }
    var body: some View {
        Group {
            if !ready {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity).background(Look.bg)
            } else if gone {
                // The dive was removed meanwhile (on another device): never open an empty form in its place.
                Page { EmptyInvite(symbol: "water.waves", title: "This dive is gone.", button: "Close") { dismiss() } }
                    .accessibilityIdentifier("editor.gone")
                    #if os(macOS)
                    .frame(minWidth: 420, minHeight: 240)
                    #endif
            } else if embedded {
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) { buttonRow; editorBody }
                        .padding(.horizontal, 8).padding(.vertical, 6)
                }
                .background(Look.bg)
                .foregroundStyle(Look.text)
                .scrollDismissesKeyboard(.interactively)
            } else {
                FormSheet(title: diveID == nil ? "Log a dive" : "Change dive", saveWord: "Save", canSave: hasAnything, onSave: { save() }) { editorBody }
            }
        }
        .task { if !ready { prepare() } }
        .sheet(item: $drawing) { target in
            DrawingSheet(title: drawingTitle(target), onDone: { png, raw in drawingDone(target, png: png, raw: raw) })
        }
        #if os(iOS)
        .fullScreenCover(isPresented: $wetCamera) { CameraPicker { raw in Task { await readWetNotes(raw: raw) } }.ignoresSafeArea() }
        #endif
        .sheet(isPresented: $dayPhotos) {
            LogbookDayPhotos(day: dive.day) { datas in
                for d in datas { if let id = store.addFile(d, ext: "jpg", kind: "photo", day: dive.day) { dive.photoFileIDs.append(id) } }
            }
        }
        .onChange(of: dive.parts.first(where: { $0.diverID == primaryID })?.number ?? "", initial: true) { _, n in
            if typedNumber?.wrappedValue != n { typedNumber?.wrappedValue = n }
        }
        .onChange(of: suggestion?.wrappedValue) { _, s in
            guard let s else { return }
            applySuggestion(s)
            suggestion?.wrappedValue = nil
        }
        .onChange(of: wetPick) { _, items in
            guard let item = items.first else { return }
            wetPick = []
            Task { await readWetNotes(item) }
        }
        .confirmationDialog("Remove \(store.data.diver(secondID)?.firstName ?? "the other diver")'s part of this dive?", isPresented: $askRemovePartner, titleVisibility: .visible) {
            Button("Remove", role: .destructive) { setPartner(false) }
            Button("Keep", role: .cancel) {}
        } message: { Text("Their number, depth, time, gas and notes on this dive will not be saved.") }
        .environment(\.pickOpen, $openLists)
        .accessibilityIdentifier("editor.dive")
    }

    /// Cancel and Save for the embedded editor beside a scanned page: same width, same height.
    private var buttonRow: some View {
        HStack(spacing: 6) {
            Button("Cancel") { reset(afterSave: nil) }
                .buttonStyle(LogbookCancelStyle())
                .keyboardShortcut(listOpen ? nil : .cancelAction)
                .accessibilityIdentifier("editor.cancel")
            Button("Save") { saveEmbedded() }
                .buttonStyle(MainButtonStyle())
                .disabled(!hasAnything || store.needsUpdate)
                .keyboardShortcut(listOpen ? nil : KeyboardShortcut("s", modifiers: .command))
                .accessibilityIdentifier("editor.save")
        }
    }

    private var hasAnything: Bool {
        !dive.day.isEmpty || dive.parts.contains { !$0.number.isEmpty || $0.maxDepth > 0 || $0.minutes > 0 } || !dive.siteID.isEmpty || !dive.siteName.isEmpty
    }

    // MARK: The fields

    @ViewBuilder private var editorBody: some View {
        let id = primaryID
        topCard
        if diveID == nil { Numbers010SameAsLast(dive: $dive, diverID: id) }   // 0.10 numbers lane: a NEW dive only
        if let partner = store.data.diver(secondID) { partnerToggle(partner) }
        LogbookPartEditor(part: partBinding(id), heading: "\(store.name(of: id).isEmpty ? "My" : store.name(of: id) + "'s") dive", who: partnerOn ? (store.data.diver(id)?.firstName ?? "") : "", panels: panels) { drawing = .signature(diverID: id) }
        if partnerOn, let partner = store.data.diver(secondID) {
            LogbookPartEditor(part: partBinding(secondID), heading: "\(partner.firstName)'s dive", who: partner.firstName, panels: panels) { drawing = .signature(diverID: secondID) }
            Button { copyFromMain() } label: { Label("Copy depth, time and gas again from \(store.name(of: id))", systemImage: "doc.on.doc") }
                .buttonStyle(SmallButtonStyle())
        }
        conditionsCard
        hardToReadCard
        if panels.contains(.team) { teamCard }
        if panels.contains(.plan) { planCard }
        if panels.contains(.wreck) { Card { Heading("Wreck", symbol: "ferry"); FieldGrid { TextRow("Wreck", text: $dive.wreckName); TextRow("Penetration", text: $dive.penetration) } } }
        if panels.contains(.cave) { Card { Heading("Cave or mine", symbol: "mountain.2"); TextRow("Line used", text: $dive.lineUsed) } }
        if panels.contains(.ice) { Card { Heading("Ice", symbol: "snowflake"); FieldGrid { NumberRow("Ice thickness", value: $dive.iceThicknessCm, unit: "cm") }; NoteRow("Ice notes", text: $dive.iceNotes, minHeight: 50) } }
        if panels.contains(.altitude) { Card { Heading("Altitude", symbol: "mountain.2.circle"); NumberRow("Height of the water", value: $dive.altitudeM, unit: "m") } }
        if panels.contains(.teaching) { teachingCard }
        if panels.contains(.seaLife) { Card { Heading("Sea life", symbol: "fish"); LogbookSeaLifeEditor(ids: $dive.speciesIDs) } }
        if panels.contains(.notes) { Card { Heading("Notes", symbol: "note.text"); NoteRow("Story", text: $dive.notes, minHeight: 90).accessibilityIdentifier("editor.notes") } }
        if panels.contains(.media) { mediaCard }
        if panels.contains(.signatures) { otherSignaturesCard }
        if panels.contains(.scan) { scanCard }
        if panels.contains(.details) { detailsCard }
        moreCard
    }

    // MARK: Top: day, water, place, ticks

    private var topCard: some View {
        Card {
            Heading("The dive", symbol: "water.waves")
            FieldGrid(minimum: 190) {
                DayRow("Day", day: $dive.day, allowPartial: true).accessibilityIdentifier("editor.day")
                TimeRow("In the water", time: $dive.timeIn)
            }
            FieldBox(name: "Water") {
                Flow(spacing: 4) {
                    ForEach(Water.allCases) { w in
                        LogbookWaterChip(water: w, on: dive.water == w.rawValue) { pickWater(w.rawValue) }
                    }
                }
            }
            SiteRow(siteID: $dive.siteID, siteName: $dive.siteName)
            FieldBox(name: "What else applies") {
                Flow(spacing: 4) {
                    ForEach(DiveTick.allCases) { t in
                        Chip(title: t.title, symbol: FilledSymbol.of(t.symbol), on: dive.ticks.contains(t.rawValue)) {
                            if let i = dive.ticks.firstIndex(of: t.rawValue) { dive.ticks.remove(at: i) } else { dive.ticks.append(t.rawValue) }
                        }
                        .part(LogbookLook.tint(t))
                    }
                }
            }
            if !dive.meta.toCheck.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ToCheckMark()
                    Text("Best guesses to check: \(dive.meta.toCheck.joined(separator: ", ")).").font(.footnote).foregroundStyle(Look.quiet)
                    Button("Checked") { dive.meta.toCheck = [] }.buttonStyle(SmallButtonStyle())
                }
            }
        }
    }

    /// The owner types old dives from scanned pages: a value that is hard to read is marked as a best guess here.
    /// (words stored in `meta.toCheck`: the ones the Core rules know, plus "buddies").
    private static let hardWords: [(title: String, word: String)] = [
        ("Day", "day"), ("Time", "time"), ("Place", "place"), ("Depth", "depth"),
        ("Dive time", "minutes"), ("Dive number", "number"), ("Gas", "gas"), ("Pressure", "pressure"),
        ("Water temperature", "water temperature"), ("Buddies", "buddies"),
    ]

    private var hardToReadCard: some View {
        Card {
            Heading("Hard to read?", symbol: "questionmark.circle")
            Text("Press what you could only guess. It is kept as a best guess to check.").font(.footnote).foregroundStyle(Look.quiet)
            Flow(spacing: 4) {
                ForEach(Self.hardWords, id: \.word) { h in
                    Chip(title: h.title, symbol: "questionmark", on: dive.meta.toCheck.contains(h.word)) {
                        if let i = dive.meta.toCheck.firstIndex(of: h.word) { dive.meta.toCheck.remove(at: i) } else { dive.meta.toCheck.append(h.word) }
                    }
                    .accessibilityIdentifier("editor.hard.\(h.word)")
                }
            }
        }
        .part(.amber)
        .accessibilityIdentifier("editor.hardToRead")
    }

    private func partnerToggle(_ partner: Diver) -> some View {
        Card {
            Heading("Dived together", symbol: "person.2")
            ToggleRow("\(partner.firstName) dived too", isOn: Binding(get: { partnerOn }, set: { setPartnerAsking($0) }))
                .accessibilityIdentifier("editor.partner")
            Text(partnerOn ? "Her own number, depth, time, gas and notes are below. What you share is entered once." : "Switch on to add \(partner.firstName)'s own part. The shared facts are entered once.")
                .font(.footnote).foregroundStyle(Look.quiet)
        }
    }

    /// Switching off a part that already holds values asks first; an empty part goes without a question.
    private func setPartnerAsking(_ on: Bool) {
        if !on, partnerOn, let p = dive.parts.first(where: { $0.diverID == secondID }) {
            var blank = DiverPart(diverID: secondID)
            blank.id = p.id
            if p != blank { askRemovePartner = true; return }
        }
        setPartner(on)
    }

    // MARK: Shared

    private var conditionsCard: some View {
        Card {
            Heading("Conditions", symbol: "cloud.sun")
            FieldGrid {
                OptNumberRow("Water", value: $dive.waterTemp, unit: "°C")
                OptNumberRow("Air", value: $dive.airTemp, unit: "°C")
                OptNumberRow("Visibility", value: $dive.visibility, unit: "m")
                ChoiceRow("Current", selection: $dive.current, options: [("none", "None"), ("light", "Light"), ("medium", "Medium"), ("strong", "Strong")])
                ChoiceRow("Waves", selection: $dive.waves, options: [("flat", "Flat"), ("small", "Small"), ("medium", "Medium"), ("big", "Big")])
                ChoiceRow("Weather", selection: $dive.weather, options: [("sunny", "Sunny"), ("cloudy", "Cloudy"), ("rain", "Rain"), ("wind", "Windy"), ("snow", "Snow")])
                ChoiceRow("Entry", selection: $dive.entry, options: [("shore", "From shore"), ("boat", "From a boat"), ("giant stride", "Giant stride"), ("backroll", "Back roll"), ("ice hole", "Ice hole")])
            }
        }
    }

    private var teamCard: some View {
        Card {
            Heading("Team", symbol: "person.2")
            ContactsRow(name: "Buddies", ids: $dive.buddyIDs, roles: [.buddy, .teacher, .student])
            ContactsRow(name: "Guide", ids: single($dive.guideID), roles: [.guide])
            ContactsRow(name: "Dive centre", ids: single($dive.centreID), roles: [.centre])
            FieldGrid { TextRow("Boat", text: $dive.boat) }
        }
    }

    /// The one-person pickers (guide, centre) use the same chips; picking one replaces the other.
    private func single(_ id: Binding<String>) -> Binding<[String]> {
        Binding(get: { id.wrappedValue.isEmpty ? [] : [id.wrappedValue] },
                set: { new in id.wrappedValue = new.last(where: { $0 != id.wrappedValue }) ?? new.last ?? "" })
    }

    private var planCard: some View {
        Card {
            Heading("Plan and what happened", symbol: "arrow.left.arrow.right")
            LogbookSubHeading(title: "Planned", symbol: "list.clipboard", tint: .periwinkle)
            FieldGrid {
                NumberRow("Max depth", value: $dive.plan.maxDepth, unit: "m")
                NumberRow("Bottom time", value: $dive.plan.bottomMinutes, unit: "min")
                NumberRow("Run time", value: $dive.plan.runtimeMinutes, unit: "min")
                NumberRow("Turn at", value: $dive.plan.turnPressure, unit: "bar")
            }
            ForEach($dive.plan.gases) { $g in
                LogbookGasRow(gas: $g, maxDepth: dive.plan.maxDepth) { dive.plan.gases.removeAll { $0.id == g.id } }
            }
            Button { var g = GasUse(); g.role = dive.plan.gases.isEmpty ? "back gas" : "deco"; dive.plan.gases.append(g) } label: { Label("Add a planned gas", systemImage: "plus") }
                .buttonStyle(SmallButtonStyle())
            ForEach($dive.plan.stops) { $s in
                let n = (dive.plan.stops.firstIndex { $0.id == s.id } ?? 0) + 1
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        IconBadge(symbol: "pause.circle.fill", tint: .orange, size: 34)
                        Text(verbatim: "Planned stop \(n)").font(.subheadline.weight(.semibold)).foregroundStyle(Tint.orange.color)
                        Spacer(minLength: 0)
                        Button("Remove") { dive.plan.stops.removeAll { $0.id == s.id } }.buttonStyle(SmallButtonStyle())
                    }
                    FieldGrid(minimum: 130) {
                        NumberRow("Stop depth", value: $s.depth, unit: "m")
                        NumberRow("Time", value: $s.minutes, unit: "min")
                        TextRow("Gas", text: $s.gas)
                    }
                }
            }
            Button { dive.plan.stops.append(Stop()) } label: { Label("Add a planned stop", systemImage: "plus") }.buttonStyle(SmallButtonStyle())
            NoteRow("Plan in words", text: $dive.notesPlanned, minHeight: 50)
            LogbookSubHeading(title: "What happened", symbol: "checkmark.seal", tint: .green)
            Text("What really happened is the depth, time and stops of the diver above.").font(.footnote).foregroundStyle(Look.quiet)
            NoteRow("What happened, in words", text: $dive.notesPerformed, minHeight: 50)
        }
    }

    private var teachingCard: some View {
        Card {
            Heading("Teaching", symbol: "graduationcap")
            FieldGrid {
                TextRow("Course", text: $dive.teachingCourse)
                ChoiceRow("Role", selection: $dive.teachingRole, options: [("Instructor", "Instructor"), ("Assistant", "Assistant"), ("Divemaster", "Divemaster"), ("Student", "Student")])
                IntRow("Students", value: $dive.teachingStudents)
            }
            NoteRow("Teaching notes", text: $dive.teachingNotes, minHeight: 50)
        }
    }

    // MARK: Pictures

    private var mediaCard: some View {
        Card {
            Heading("Photos and sketches", symbol: "photo.on.rectangle")
            FileStrip(title: "Photos and videos", ids: $dive.photoFileIDs, kind: "photo", day: dive.day, allowsVideo: true)
            Flow {
                PhotosPicker(selection: $wetPick, maxSelectionCount: 1, matching: .images) { Label("Photo of wet notes", systemImage: "doc.text.viewfinder") }
                    .buttonStyle(SmallButtonStyle())
                    .disabled(wetBusy)
                    .accessibilityIdentifier("editor.wetNotes")
                #if os(iOS)
                if CameraPicker.isAvailable {
                    Button { wetCamera = true } label: { Label("Take a photo of wet notes", systemImage: "camera") }
                        .buttonStyle(SmallButtonStyle())
                        .disabled(wetBusy)
                        .accessibilityIdentifier("editor.wetNotesCamera")
                }
                #endif
                Button { dayPhotos = true } label: { Label("Photos from this day", systemImage: "calendar") }
                    .buttonStyle(SmallButtonStyle())
                    .accessibilityIdentifier("editor.dayPhotos")
            }
            Text(wetMessage.isEmpty ? "Wet notes: the picture is kept and its numbers are read into empty fields, marked to check." : wetMessage)
                .font(.footnote).foregroundStyle(Look.quiet)
            FileStrip(title: "Sketches (a photo of paper, or draw one)", ids: $dive.sketchFileIDs, kind: "sketch", day: dive.day)
            Button { drawing = .sketch } label: { Label("Draw a sketch", systemImage: "pencil.tip") }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("editor.sketch")
        }
    }

    private var otherSignaturesCard: some View {
        Card {
            Heading("Signatures of others", symbol: "signature")
            HStack(spacing: 6) {
                ForEach(dive.signatureFileIDs, id: \.self) { id in
                    FileThumb(id: id, side: 72).contextMenu { Button("Remove", role: .destructive) { dive.signatureFileIDs.removeAll { $0 == id } } }
                }
            }
            Button { drawing = .otherSignature } label: { Label("Sign on the screen (buddy, instructor or centre)", systemImage: "signature") }.buttonStyle(SmallButtonStyle())
            if !dive.signatureFileIDs.isEmpty { Text("Press and hold a signature to remove it.").font(.footnote).foregroundStyle(Look.quiet) }
        }
    }

    private var scanCard: some View {
        Card {
            Heading("Logbook page", symbol: "book")
            Text(dive.scan.isSet ? "Typed from page \((diveID == nil ? scan : nil)?.page ?? dive.scan.page) of a scanned logbook. The page stays with the dive." : "A logbook page is attached from Old logbooks, where the scanned book is opened beside the fields.")
                .font(.subheadline)
        }
    }

    private var detailsCard: some View {
        Card {
            Heading("More details", symbol: "list.bullet")
            // Where the dive sits on a project map is set on the map itself, not typed here.
            ForEach(dive.details.keys.sorted().filter { !MapSpots.keys.contains($0) }, id: \.self) { k in
                TextRow(k, text: Binding(get: { dive.details[k] ?? "" }, set: { dive.details[k] = $0 }))
            }
            DetailAdder { name, value in dive.details[name] = value }
        }
    }

    private var moreCard: some View {
        let addable = Panel.addable(for: dive).filter { !extra.contains($0) }
        return Card {
            Heading("Star and more", symbol: "star")
            ToggleRow("Star this dive", isOn: $dive.starred)
            if !addable.isEmpty {
                Menu {
                    ForEach(addable) { p in Button(p.title) { extra.insert(p) } }
                } label: {
                    Label("Add more", systemImage: "plus.circle.fill")
                }
                .buttonStyle(SmallButtonStyle())
                #if os(macOS)
                .menuStyle(.borderlessButton).fixedSize()
                #endif
                .accessibilityIdentifier("editor.addMore")
                Text("Add more panels to this dive: stops, plan, near miss, signatures and others.").font(.footnote).foregroundStyle(Look.quiet)
            }
        }
    }

    // MARK: Behaviour

    /// Fills only fields still empty: a value he typed is never overwritten by a guess from the scan.
    private func applySuggestion(_ s: ScanSuggestion) {
        if !s.day.isEmpty && (dive.day.isEmpty || dive.day == Day.today) { dive.day = s.day }
        var i = dive.parts.firstIndex { $0.diverID == primaryID }
        if i == nil { var p = DiverPart(); p.diverID = primaryID; dive.parts.insert(p, at: 0); i = 0 }
        if let d = s.depth, dive.parts[i!].maxDepth == 0 { dive.parts[i!].maxDepth = d }
        if let m = s.minutes, dive.parts[i!].minutes == 0 { dive.parts[i!].minutes = m }
    }

    private func prepare() {
        defer { ready = true }
        if let id = diveID, store.data.dive(id) == nil {
            gone = true
            return
        }
        if let id = diveID, let d = store.data.dive(id) {
            dive = d
        } else {
            var d = LogbookRules.newDive(in: store.data, diverID: primaryID, water: "", day: scan == nil ? Day.today : "")
            if let scan {
                d.scan = scan; d.meta.origin = "logbook"
                // Typed from an old logbook: the number goes on from the last dive typed in THAT book, not from the newest dive anywhere.
                if let book = store.data.books.first(where: { $0.id == scan.bookID }), !d.parts.isEmpty { d.parts[0].number = BookPage.startNumber(for: book, in: store.data) }
            }
            if let pid = fromPlanID, let ev = store.data.events.first(where: { $0.id == pid && !$0.isRemoved }) {
                d.plan = ev.divePlan
                if !ev.siteID.isEmpty { d.siteID = ev.siteID }
                if !ev.tripID.isEmpty { d.tripID = ev.tripID }
                if Day.isValid(ev.day) { d.day = ev.day }
                if !ev.notes.isEmpty { d.notesPlanned = ev.notes }
            }
            dive = d
        }
        baseline = dive
        partnerOn = dive.parts.contains { $0.diverID == secondID }
    }

    /// A new dive that has not been touched follows the last dive of the water just picked; once he has typed anything, only the water changes.
    private func pickWater(_ w: String) {
        if diveID == nil && dive == baseline {
            var d = LogbookRules.newDive(in: store.data, diverID: primaryID, water: w, day: dive.day)
            d.water = w
            d.scan = dive.scan; d.meta = dive.meta; d.plan = dive.plan; d.tripID = dive.tripID
            // Typed from an old logbook: keep that book's own next number, never the newest dive's.
            if dive.scan != nil, let n = dive.parts.first?.number, !d.parts.isEmpty { d.parts[0].number = n }
            if d.siteID.isEmpty && d.siteName.isEmpty { d.siteID = dive.siteID; d.siteName = dive.siteName }
            dive = d
            baseline = d
            partnerOn = false; stashed = nil
        } else {
            dive.water = w
        }
    }

    private func partBinding(_ id: String) -> Binding<DiverPart> {
        Binding(
            get: { dive.parts.first { $0.diverID == id } ?? DiverPart(diverID: id) },
            set: { v in if let i = dive.parts.firstIndex(where: { $0.diverID == id }) { dive.parts[i] = v } else { dive.parts.append(v) } })
    }

    private func setPartner(_ on: Bool) {
        partnerOn = on
        let second = secondID
        if on {
            if let s = stashed { dive.parts.append(s); stashed = nil }
            else if !dive.parts.contains(where: { $0.diverID == second }) {
                let main = dive.parts.first { $0.diverID == primaryID } ?? DiverPart(diverID: primaryID)
                dive.parts.append(LogbookRules.partnerPart(copying: main, partnerID: second, in: store.data))
            }
        } else if let i = dive.parts.firstIndex(where: { $0.diverID == second }) {
            stashed = dive.parts.remove(at: i)
        }
    }

    private func copyFromMain() {
        guard let main = dive.parts.first(where: { $0.diverID == primaryID }), let i = dive.parts.firstIndex(where: { $0.diverID == secondID }) else { return }
        let copy = LogbookRules.partnerPart(copying: main, partnerID: secondID, in: store.data)
        dive.parts[i].maxDepth = copy.maxDepth; dive.parts[i].avgDepth = copy.avgDepth; dive.parts[i].minutes = copy.minutes
        dive.parts[i].stops = copy.stops; dive.parts[i].gases = copy.gases
    }

    private func finalDive() -> Dive {
        var d = dive
        // The page shown beside the fields at Save time is the page the dive is saved on (the editor is kept while he steps pages).
        if diveID == nil, let scan { d.scan = scan }
        if !partnerOn { d.parts.removeAll { $0.diverID == secondID } }
        if d.scan.isSet && d.meta.origin.isEmpty { d.meta.origin = "logbook" }
        d.fetched = WeatherRules.stillFetched(d.fetched, old: diveID.flatMap { store.data.dive($0) }, new: d)   // 0.10: an edited field is no longer "from Open-Meteo"
        // Nothing the person pressed or typed is dropped; only an untouched empty partner part never reaches here.
        return d
    }

    /// Saves a sheet's dive. The FormSheet closes itself afterwards.
    private func save() {
        let d = finalDive()
        store.put(d, in: \.dives)
        linkToPlan(d)
        onSaved?(d.id)
    }

    /// A NEW dive logged from a plan is remembered on that plan (shown as "dives logged from this plan").
    private func linkToPlan(_ d: Dive) {
        guard diveID == nil, let pid = fromPlanID, var ev = store.data.events.first(where: { $0.id == pid && !$0.isRemoved }), !ev.diveIDs.contains(d.id) else { return }
        ev.diveIDs.append(d.id)
        store.put(ev, in: \.events, action: "dive logged")
    }

    private func saveEmbedded() {
        let d = finalDive()
        store.put(d, in: \.dives)
        linkToPlan(d)
        onSaved?(d.id)
        reset(afterSave: d)
    }

    /// Clears the editor for the next dive: next number, same day and place (after a Save), or the plain start (after Cancel).
    private func reset(afterSave saved: Dive?) {
        extra = []; stashed = nil; wetMessage = ""
        if let saved {
            var d = LogbookRules.nextDive(after: saved, in: store.data, diverID: primaryID)
            if partnerOn, let sp = saved.parts.first(where: { $0.diverID == secondID }) {
                var p = DiverPart(diverID: secondID)
                p.number = LogbookRules.nextNumber(in: store.data, diverID: secondID, after: sp.number)
                p.gases = sp.gases.map { var g = GasUse(); g.role = $0.role; g.o2 = $0.o2; g.he = $0.he; g.litres = $0.litres; g.startBar = $0.startBar; return g }
                p.suit = sp.suit; p.weightKg = sp.weightKg; p.equipmentIDs = sp.equipmentIDs
                d.parts.append(p)
            }
            dive = d
        } else {
            var d = LogbookRules.newDive(in: store.data, diverID: primaryID, water: "", day: scan == nil ? Day.today : "")
            if let scan {
                d.scan = scan; d.meta.origin = "logbook"
                // Typed from an old logbook: the number goes on from the last dive typed in THAT book, not from the newest dive anywhere.
                if let book = store.data.books.first(where: { $0.id == scan.bookID }), !d.parts.isEmpty { d.parts[0].number = BookPage.startNumber(for: book, in: store.data) }
            }
            dive = d
            partnerOn = false
        }
        baseline = dive
    }

    // MARK: Drawing

    private func drawingTitle(_ t: DrawingTarget) -> String {
        switch t { case .signature(let d): "Signature of \(store.name(of: d))"; case .otherSignature: "Signature"; case .sketch: "Sketch" }
    }

    private func drawingDone(_ t: DrawingTarget, png: Data, raw: Data?) {
        let drawingID = raw.flatMap { store.addFile($0, ext: "drawing", kind: "drawing", day: dive.day) } ?? ""
        switch t {
        case .signature(let who):
            if let id = store.addFile(png, ext: "png", kind: "signature", caption: "Signature", day: dive.day, drawingFileID: drawingID) {
                var p = partBinding(who).wrappedValue; p.signatureFileID = id; partBinding(who).wrappedValue = p
            }
        case .otherSignature:
            if let id = store.addFile(png, ext: "png", kind: "signature", caption: "Signature", day: dive.day, drawingFileID: drawingID) { dive.signatureFileIDs.append(id) }
        case .sketch:
            if let id = store.addFile(png, ext: "png", kind: "sketch", caption: "Sketch", day: dive.day, drawingFileID: drawingID) { dive.sketchFileIDs.append(id) }
        }
    }

    // MARK: Wet notes

    private func readWetNotes(_ item: PhotosPickerItem) async {
        guard let raw = try? await item.loadTransferable(type: Data.self) else { wetMessage = "That picture could not be opened."; return }
        await readWetNotes(raw: raw)
    }

    private func readWetNotes(raw: Data) async {
        wetBusy = true
        defer { wetBusy = false }
        guard let jpg = Pictures.jpeg(from: raw) else { wetMessage = "That picture could not be opened."; return }
        // The picture is kept first, whatever the reading finds.
        if let id = store.addFile(jpg, ext: "jpg", kind: "photo", caption: "Wet notes", day: dive.day) { dive.photoFileIDs.append(id) }
        let r = await WetNotes.read(jpg)
        var filled: [String] = []
        if dive.day.isEmpty, Day.isValid(r.day) { dive.day = r.day; filled.append("day") }
        if dive.timeIn.isEmpty, !r.timeIn.isEmpty { dive.timeIn = r.timeIn; filled.append("time") }
        var p = partBinding(primaryID).wrappedValue
        if p.maxDepth == 0, let v = r.maxDepth { p.maxDepth = v; filled.append("depth") }
        if p.minutes == 0, let v = r.minutes { p.minutes = v; filled.append("minutes") }
        if r.startBar != nil || r.endBar != nil {
            if p.gases.isEmpty { var g = GasUse(); g.role = "back gas"; p.gases = [g] }
            if p.gases[0].startBar == 0, let v = r.startBar { p.gases[0].startBar = v; filled.append("pressure") }
            if p.gases[0].endBar == 0, let v = r.endBar { p.gases[0].endBar = v; if !filled.contains("pressure") { filled.append("pressure") } }
        }
        partBinding(primaryID).wrappedValue = p
        if dive.waterTemp == nil, let v = r.temperature { dive.waterTemp = v; filled.append("water temperature") }
        if dive.notes.isEmpty, !r.text.isEmpty { dive.notes = r.text; filled.append("notes") }
        LogbookRules.addToCheck(&dive.meta, filled)
        wetMessage = filled.isEmpty ? "The picture is kept. Nothing could be read from it." : "The picture is kept. Read into the empty fields: \(filled.joined(separator: ", ")). They are marked to check."
    }
}

/// A second "name and value" pair for the "more details" panel.
private struct DetailAdder: View {
    let add: (String, String) -> Void
    @State private var name = ""
    @State private var value = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            FieldGrid {
                TextRow("New detail", text: $name, prompt: "Name, e.g. Tide")
                TextRow("Value", text: $value)
            }
            Button("Add") { add(name.trimmingCharacters(in: .whitespaces), value); name = ""; value = "" }
                .buttonStyle(SmallButtonStyle())
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }
}

/// Cancel beside the full-colour Save: the same height, an outline, never the main look.
struct LogbookCancelStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Look.text)
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(Look.field.opacity(configuration.isPressed ? 0.7 : 1), in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Look.line, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 12))
    }
}
