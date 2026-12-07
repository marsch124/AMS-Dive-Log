import SwiftUI
import DiveCore

/// One dive. Its first photo on top, then everything the dive holds — a panel only when `Panel.shown(for:)` says so.
struct DivePage: View {
    let diveID: String
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var changing = false

    var body: some View {
        Group {
            if let dive = store.data.dive(diveID) {
                content(dive)
            } else {
                Page { EmptyInvite(symbol: "water.waves", title: "This dive is not in the logbook any more.") }
            }
        }
        .navigationTitle("Dive")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button { changing = true } label: { Label("Change", systemImage: "pencil") }
                    .keyboardShortcut("e", modifiers: .command)
                    .accessibilityIdentifier("dive.change")
                PrintButton(.dive(diveID))
                Button(role: .destructive) { store.remove(diveID, in: \.dives, undoWord: "Dive"); dismiss() } label: { Label("Remove", systemImage: "trash") }
                    .accessibilityIdentifier("dive.remove")
            }
        }
        .sheet(isPresented: $changing) { DiveEditor(diveID: diveID) }
        .onAppear { if RunMode.showKey == "diveChange" { changing = true } }
    }

    // MARK: The page

    @ViewBuilder private func content(_ dive: Dive) -> some View {
        let panels = Set(Panel.shown(for: dive))
        let data = store.data
        let place = data.placeName(dive)
        Page {
            LogbookHero(dive: dive)
            headCard(dive, place: place)
            if !dive.meta.toCheck.isEmpty { checkCard(dive) }
            if panels.contains(.basics) { basicsCard(dive) }
            if panels.contains(.gas) { gasCard(dive) }
            if panels.contains(.plan) { planCard(dive) }
            if panels.contains(.deco) { stopsCard(dive) }
            if panels.contains(.pulse) { pulseCard(dive) }
            if panels.contains(.conditions) { conditionsCard(dive) }
            if panels.contains(.team) { teamCard(dive) }
            if panels.contains(.wreck) { wreckCard(dive) }
            if panels.contains(.cave) { caveCard(dive) }
            if panels.contains(.ice) { iceCard(dive) }
            if panels.contains(.altitude) { altitudeCard(dive) }
            if panels.contains(.teaching) { teachingCard(dive) }
            if panels.contains(.equipment) { equipmentCard(dive) }
            if panels.contains(.seaLife) { seaLifeCard(dive) }
            if panels.contains(.notes) { notesCard(dive) }
            if panels.contains(.nearMiss) { nearMissCard(dive) }
            if panels.contains(.symptoms) { symptomsCard(dive) }
            let files = dive.parts.flatMap(\.computerFileIDs)
            if !files.isEmpty { Card { Heading("Dive computer", symbol: "waveform.path.ecg"); DiveProfileView(fileIDs: files) } }
            if panels.contains(.media) { mediaCard(dive) }
            if panels.contains(.scan) { scanCard(dive) }
            if panels.contains(.signatures) { signaturesCard(dive) }
            if panels.contains(.details) { detailsCard(dive) }
            starCard(dive)
            completenessCard(dive, place: place)
        }
        .accessibilityIdentifier("dive.page")
    }

    // MARK: Head

    private func headCard(_ dive: Dive, place: String) -> some View {
        Card {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if let site = store.data.site(dive.siteID) {
                    NavigationLink(value: Route.site(site.id)) {
                        HStack(spacing: 4) { Text(site.name).font(.title3.weight(.semibold)); Image(systemName: "chevron.right").font(.footnote) }
                    }.buttonStyle(.plain)
                } else {
                    Text(place.isEmpty ? "Place not said" : place).font(.title3.weight(.semibold))
                }
                if Milestones.starredDiveIDs(in: store.data).contains(dive.id) { StarMark() }
            }
            Text(verbatim: [dive.day.isEmpty ? "Day not known" : Day.shown(dive.day), dive.timeIn.isEmpty ? "" : "in the water \(dive.timeIn)"].filter { !$0.isEmpty }.joined(separator: " · "))
                .font(.subheadline).foregroundStyle(Look.quiet)
            WaterLabel(water: dive.water)
            if !dive.ticks.isEmpty {
                Flow {
                    ForEach(dive.ticks, id: \.self) { t in
                        let tick = DiveTick(rawValue: t)
                        HStack(spacing: 4) { Image(systemName: tick?.symbol ?? "tag"); Text(tick?.title ?? t) }
                            .font(.footnote).padding(.horizontal, 8).frame(minHeight: 26)
                            .overlay(Capsule().stroke(Look.line, lineWidth: 1))
                    }
                }
            }
            if let trip = store.data.trip(dive.tripID) {
                NavigationLink(value: Route.trip(trip.id)) { Label("Trip: \(trip.name)", systemImage: "airplane").font(.subheadline) }.buttonStyle(.plain)
            }
        }
    }

    private func checkCard(_ dive: Dive) -> some View {
        Card {
            ToCheckMark()
            Text("Best guesses to look at: \(dive.meta.toCheck.joined(separator: ", ")).").font(.subheadline)
            Button { store.markChecked(dive.id, in: \.dives) } label: { Label("Checked", systemImage: "checkmark") }
                .buttonStyle(MainButtonStyle())
                .accessibilityIdentifier("dive.checked")
            Text("Press Checked when you have looked at them. The marks go away.").font(.footnote).foregroundStyle(Look.quiet)
        }
    }

    // MARK: The divers' own facts

    private func basicsCard(_ dive: Dive) -> some View {
        Card {
            Heading("Dive", symbol: "water.waves")
            LogbookSides(parts: dive.parts, names: store.name(of:)) { p in
                let by = store.data.countByDate(of: p.diverID)[dive.id]
                Fact("Dive number", LogbookRules.numberWords(written: p.number, byDate: by))
                Fact("Max depth", p.maxDepth > 0 ? Num.text(p.maxDepth) + " m" : "not said")
                if p.avgDepth > 0 { Fact("Average depth", Num.text(p.avgDepth) + " m") }
                Fact("Dive time", p.minutes > 0 ? Num.minutes(p.minutes) : "not said")
                if p.weightKg > 0 { Fact("Weights", Num.text(p.weightKg) + " kg") }
                if !p.suit.isEmpty { Fact("Suit", p.suit) }
            }
        }
    }

    private func gasCard(_ dive: Dive) -> some View {
        Card {
            Heading("Gas", symbol: "aqi.medium")
            LogbookSides(parts: dive.parts, names: store.name(of:)) { p in
                if p.gases.isEmpty { Text("No gas written.").font(.subheadline).foregroundStyle(Look.quiet) }
                ForEach(p.gases) { g in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: [g.role.isEmpty ? "Gas" : g.role.capitalized, Calc.mixName(o2: g.o2, he: g.he)].joined(separator: " · ")).font(.subheadline.weight(.semibold))
                        if g.litres > 0 { Fact("Cylinder", Num.text(g.litres) + " l") }
                        if g.startBar > 0 || g.endBar > 0 { Fact("Pressure", "\(Num.text(g.startBar)) to \(Num.text(g.endBar)) bar") }
                        calculatedLines(g, part: p)
                    }
                }
                if let sac = Calc.sacShown(p) {
                    HStack(spacing: 6) {
                        Fact("Air use", Num.text(sac.value) + " l/min")
                        if sac.calculated { CalculatedMark() } else { Text("typed").font(.footnote).foregroundStyle(Look.quiet) }
                    }
                }
                if let otu = Calc.otu(p), otu > 0 {
                    HStack(spacing: 6) { Fact("Oxygen units (OTU)", Num.text(otu.rounded())); CalculatedMark() }
                }
            }
        }
    }

    @ViewBuilder private func calculatedLines(_ g: GasUse, part p: DiverPart) -> some View {
        if let mod = Calc.mod(o2: g.o2) {
            HStack(spacing: 6) { Fact("Deepest for 1.4 bar oxygen (MOD)", Num.text(mod) + " m"); CalculatedMark() }
        }
        if p.maxDepth > 0 {
            HStack(spacing: 6) { Fact("Oxygen pressure at max depth", String(format: "%.2f bar", Calc.pO2(o2: g.o2, depth: p.maxDepth))); CalculatedMark() }
            if g.he > 0 { HStack(spacing: 6) { Fact("Narcotic depth (END)", Num.text(Calc.end(he: g.he, depth: p.maxDepth).rounded()) + " m"); CalculatedMark() } }
        }
    }

    private func pulseCard(_ dive: Dive) -> some View {
        Card {
            Heading("Pulse and oxygen", symbol: "heart")
            LogbookSides(parts: dive.parts, names: store.name(of:)) { p in
                Fact("Pulse before", p.pulseBefore > 0 ? "\(p.pulseBefore)" : "not said")
                Fact("Pulse after", p.pulseAfter > 0 ? "\(p.pulseAfter)" : "not said")
                Fact("Oxygen in the blood before", p.oxygenBefore > 0 ? "\(p.oxygenBefore) %" : "not said")
                Fact("Oxygen in the blood after", p.oxygenAfter > 0 ? "\(p.oxygenAfter) %" : "not said")
            }
        }
    }

    private func stopsCard(_ dive: Dive) -> some View {
        Card {
            Heading("Stops", symbol: "stairs")
            LogbookSides(parts: dive.parts, names: store.name(of:)) { p in
                if p.stops.isEmpty { Text("No stops written.").font(.subheadline).foregroundStyle(Look.quiet) }
                ForEach(p.stops) { s in Fact("\(Num.text(s.depth)) m", Num.minutes(s.minutes) + (s.gas.isEmpty ? "" : " on \(s.gas)")) }
            }
        }
    }

    // MARK: Plan and what happened

    private func planCard(_ dive: Dive) -> some View {
        let actual = dive.parts.first { $0.diverID == store.me?.id } ?? dive.parts.first
        return Card {
            Heading("Plan and what happened", symbol: "arrow.left.arrow.right")
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Planned").font(.subheadline.weight(.semibold))
                    if dive.plan.isEmpty && dive.notesPlanned.isEmpty { Text("No plan was written.").font(.footnote).foregroundStyle(Look.quiet) }
                    if dive.plan.maxDepth > 0 { Fact("Max depth", Num.text(dive.plan.maxDepth) + " m") }
                    if dive.plan.bottomMinutes > 0 { Fact("Bottom time", Num.minutes(dive.plan.bottomMinutes)) }
                    if dive.plan.runtimeMinutes > 0 { Fact("Run time", Num.minutes(dive.plan.runtimeMinutes)) }
                    if dive.plan.turnPressure > 0 { Fact("Turn at", Num.text(dive.plan.turnPressure) + " bar") }
                    ForEach(dive.plan.gases) { g in Fact(g.role.isEmpty ? "Gas" : g.role.capitalized, Calc.mixName(o2: g.o2, he: g.he)) }
                    ForEach(dive.plan.stops) { s in Fact("\(Num.text(s.depth)) m", Num.minutes(s.minutes) + (s.gas.isEmpty ? "" : " on \(s.gas)")) }
                    if !dive.notesPlanned.isEmpty { Text(dive.notesPlanned).font(.footnote) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: 4) {
                    Text("What happened").font(.subheadline.weight(.semibold))
                    if let p = actual {
                        if p.maxDepth > 0 { Fact("Max depth", Num.text(p.maxDepth) + " m") }
                        if p.minutes > 0 { Fact("Dive time", Num.minutes(p.minutes)) }
                        ForEach(p.stops) { s in Fact("\(Num.text(s.depth)) m", Num.minutes(s.minutes) + (s.gas.isEmpty ? "" : " on \(s.gas)")) }
                    }
                    if !dive.notesPerformed.isEmpty { Text(dive.notesPerformed).font(.footnote) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // MARK: Shared facts

    private func conditionsCard(_ dive: Dive) -> some View {
        let any = dive.waterTemp != nil || dive.airTemp != nil || dive.visibility != nil || !dive.current.isEmpty || !dive.waves.isEmpty || !dive.weather.isEmpty || !dive.entry.isEmpty
        return Card {
            Heading("Conditions", symbol: "cloud.sun")
            if !any { Text("No conditions written.").font(.subheadline).foregroundStyle(Look.quiet) }
            if let t = dive.waterTemp { Fact("Water", Num.text(t) + " °C") }
            if let t = dive.airTemp { Fact("Air", Num.text(t) + " °C") }
            if let v = dive.visibility { Fact("Visibility", Num.text(v) + " m") }
            if !dive.current.isEmpty { Fact("Current", dive.current) }
            if !dive.waves.isEmpty { Fact("Waves", dive.waves) }
            if !dive.weather.isEmpty { Fact("Weather", dive.weather) }
            if !dive.entry.isEmpty { Fact("Entry", dive.entry) }
        }
    }

    private func teamCard(_ dive: Dive) -> some View {
        Card {
            Heading("Team", symbol: "person.2")
            let buddies = dive.buddyIDs.compactMap { store.data.contact($0) }
            if buddies.isEmpty && dive.guideID.isEmpty && dive.centreID.isEmpty && dive.boat.isEmpty { Text("Nobody written.").font(.subheadline).foregroundStyle(Look.quiet) }
            if !buddies.isEmpty { contactLine("Buddies", buddies) }
            if let g = store.data.contact(dive.guideID) { contactLine("Guide", [g]) }
            if let c = store.data.contact(dive.centreID) { contactLine("Dive centre", [c]) }
            if !dive.boat.isEmpty { Fact("Boat", dive.boat) }
        }
    }

    private func contactLine(_ name: String, _ people: [Contact]) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(name).font(.subheadline).foregroundStyle(Look.quiet)
            Flow {
                ForEach(people) { c in
                    NavigationLink(value: Route.contact(c.id)) {
                        HStack(spacing: 3) { Text(c.name); Image(systemName: "chevron.right").font(.caption2) }.font(.subheadline)
                            .padding(.horizontal, 8).frame(minHeight: 32).overlay(Capsule().stroke(Look.line, lineWidth: 1))
                    }.buttonStyle(.plain)
                }
            }
        }
    }

    private func wreckCard(_ dive: Dive) -> some View {
        Card {
            Heading("Wreck", symbol: "ferry")
            if !dive.wreckName.isEmpty { Fact("Wreck", dive.wreckName) }
            if !dive.penetration.isEmpty { Fact("Penetration", dive.penetration) }
        }
    }
    private func caveCard(_ dive: Dive) -> some View {
        Card { Heading("Cave or mine", symbol: "mountain.2"); if !dive.lineUsed.isEmpty { Fact("Line", dive.lineUsed) } else { Text("Nothing written.").font(.subheadline).foregroundStyle(Look.quiet) } }
    }
    private func iceCard(_ dive: Dive) -> some View {
        Card {
            Heading("Ice", symbol: "snowflake")
            if dive.iceThicknessCm > 0 { Fact("Ice thickness", Num.text(dive.iceThicknessCm) + " cm") }
            if !dive.iceNotes.isEmpty { Text(dive.iceNotes).font(.subheadline) }
        }
    }
    private func altitudeCard(_ dive: Dive) -> some View {
        Card { Heading("Altitude", symbol: "mountain.2.circle"); Fact("Height of the water", Num.text(dive.altitudeM) + " m above the sea") }
    }
    private func teachingCard(_ dive: Dive) -> some View {
        Card {
            Heading("Teaching", symbol: "graduationcap")
            if !dive.teachingCourse.isEmpty { Fact("Course", dive.teachingCourse) }
            if !dive.teachingRole.isEmpty { Fact("Role", dive.teachingRole) }
            if dive.teachingStudents > 0 { Fact("Students", "\(dive.teachingStudents)") }
            if !dive.teachingNotes.isEmpty { Text(dive.teachingNotes).font(.subheadline) }
        }
    }

    private func equipmentCard(_ dive: Dive) -> some View {
        Card {
            Heading("Equipment", symbol: "wrench.and.screwdriver")
            LogbookSides(parts: dive.parts, names: store.name(of:)) { p in
                let items = p.equipmentIDs.compactMap { store.data.gearItem($0) }
                if items.isEmpty { Text("None written.").font(.subheadline).foregroundStyle(Look.quiet) }
                ForEach(items) { g in
                    NavigationLink(value: Route.gear(g.id)) {
                        HStack(spacing: 4) { Text(g.name); Image(systemName: "chevron.right").font(.caption2) }.font(.subheadline).frame(minHeight: 32)
                    }.buttonStyle(.plain)
                }
            }
        }
    }

    private func seaLifeCard(_ dive: Dive) -> some View {
        let first = Numbers.firstSightings(store.data)
        return Card {
            Heading("Sea life", symbol: "fish")
            let kinds = dive.speciesIDs.compactMap { store.data.speciesItem($0) }
            if kinds.isEmpty { Text("No sea life written.").font(.subheadline).foregroundStyle(Look.quiet) }
            ForEach(kinds) { s in
                HStack(spacing: 6) {
                    Text(s.name).font(.subheadline)
                    if first[s.id]?.id == dive.id { Text("first seen on this dive").font(.footnote).foregroundStyle(Look.quiet) }
                }
            }
        }
    }

    private func notesCard(_ dive: Dive) -> some View {
        Card {
            Heading("Notes", symbol: "note.text")
            if dive.notes.isEmpty && !dive.parts.contains(where: { !$0.notes.isEmpty }) { Text("No notes.").font(.subheadline).foregroundStyle(Look.quiet) }
            if !dive.notes.isEmpty { Text(dive.notes).font(.body) }
            ForEach(dive.parts) { p in
                if !p.notes.isEmpty { VStack(alignment: .leading, spacing: 2) { Text("\(store.name(of: p.diverID))'s own notes").font(.footnote).foregroundStyle(Look.quiet); Text(p.notes).font(.body) } }
            }
        }
    }

    private func nearMissCard(_ dive: Dive) -> some View {
        Card {
            HStack { Heading("Near miss", symbol: "exclamationmark.triangle"); Spacer(minLength: 0); PrivateMark() }
            ForEach(dive.parts.filter { !$0.nearMiss.isEmpty }) { p in
                VStack(alignment: .leading, spacing: 2) {
                    if dive.parts.count > 1 { Text(store.name(of: p.diverID)).font(.footnote).foregroundStyle(Look.quiet) }
                    let titles = p.nearMiss.kinds.map { k in LogbookRules.nearMissKinds.first { $0.value == k }?.title ?? k }
                    if !titles.isEmpty { Text(titles.joined(separator: ", ")).font(.subheadline.weight(.semibold)) }
                    if !p.nearMiss.what.isEmpty { Text(p.nearMiss.what).font(.subheadline) }
                    if !p.nearMiss.learned.isEmpty { Fact("Learned", p.nearMiss.learned) }
                    if !p.nearMiss.finished { Text("Written fast. Finish it with Change.").font(.footnote).foregroundStyle(Look.quiet) }
                }
            }
        }
    }

    private func symptomsCard(_ dive: Dive) -> some View {
        Card {
            HStack { Heading("Unwell after the dive", symbol: "cross.case"); Spacer(minLength: 0); PrivateMark() }
            ForEach(dive.parts.filter { !$0.symptoms.isEmpty }) { p in
                VStack(alignment: .leading, spacing: 2) {
                    if dive.parts.count > 1 { Text(store.name(of: p.diverID)).font(.footnote).foregroundStyle(Look.quiet) }
                    if !p.symptoms.what.isEmpty { Text(p.symptoms.what).font(.subheadline) }
                    if p.symptoms.afterMinutes > 0 { Fact("Started", Num.minutes(p.symptoms.afterMinutes) + " after surfacing") }
                    if !p.symptoms.action.isEmpty { Fact("What was done", p.symptoms.action) }
                    if !p.symptoms.followUpDay.isEmpty { Fact("Follow up on", Day.shown(p.symptoms.followUpDay)) }
                }
            }
            NavigationLink(value: Route.part(.medical)) { Label("Open the emergency card", systemImage: "cross.case") }
                .buttonStyle(SmallButtonStyle())
                .accessibilityIdentifier("dive.emergency")
        }
    }

    // MARK: Pictures, scan, signatures

    private func mediaCard(_ dive: Dive) -> some View {
        Card {
            Heading("Photos and sketches", symbol: "photo.on.rectangle")
            if dive.photoFileIDs.isEmpty && dive.sketchFileIDs.isEmpty { Text("No photos or sketches yet. Press Change to add them.").font(.subheadline).foregroundStyle(Look.quiet) }
            if !dive.photoFileIDs.isEmpty { FileStrip(title: "Photos", ids: .constant(dive.photoFileIDs), editable: false) }
            if !dive.sketchFileIDs.isEmpty { FileStrip(title: "Sketches", ids: .constant(dive.sketchFileIDs), kind: "sketch", editable: false) }
        }
    }

    @ViewBuilder private func scanCard(_ dive: Dive) -> some View {
        Card {
            Heading("Logbook page", symbol: "book")
            if let book = store.data.book(dive.scan.bookID) {
                NavigationLink(value: Route.book(book.id)) {
                    HStack(spacing: 4) { Text("Page \(dive.scan.page) of \(book.title.isEmpty ? "the old logbook" : book.title)").font(.subheadline); Image(systemName: "chevron.right").font(.caption2) }
                }.buttonStyle(.plain)
                if let ref = store.data.file(book.fileID), !store.files.isWaitingForCloud(ref.fileName) {
                    PDFPageView(url: store.files.url(ref.fileName), page: .constant(dive.scan.page))
                        .frame(height: 380)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                } else {
                    Text("Still coming from iCloud").font(.subheadline).foregroundStyle(Look.quiet)
                }
            } else {
                Text("The scanned book is not here.").font(.subheadline).foregroundStyle(Look.quiet)
            }
        }
    }

    private func signaturesCard(_ dive: Dive) -> some View {
        let own = dive.parts.filter { !$0.signatureFileID.isEmpty }
        return Card {
            Heading("Signatures", symbol: "signature")
            ForEach(own) { p in
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.name(of: p.diverID)).font(.footnote).foregroundStyle(Look.quiet)
                    FileStrip(title: "", ids: .constant([p.signatureFileID]), kind: "signature", editable: false)
                }
            }
            if !dive.signatureFileIDs.isEmpty { FileStrip(title: "Buddy, instructor or centre", ids: .constant(dive.signatureFileIDs), kind: "signature", editable: false) }
        }
    }

    private func detailsCard(_ dive: Dive) -> some View {
        Card {
            Heading("More details", symbol: "list.bullet")
            ForEach(dive.details.keys.sorted(), id: \.self) { k in Fact(k, dive.details[k] ?? "") }
        }
    }

    // MARK: Star and completeness

    @ViewBuilder private func starCard(_ dive: Dive) -> some View {
        let reasons = store.data.divers.flatMap { Milestones.stars(in: store.data, diverID: $0.id) }.filter { $0.diveID == dive.id }
        if !reasons.isEmpty || dive.starred {
            Card {
                HStack(spacing: 6) { StarMark(); Text("Why this dive has a star").font(.headline) }
                ForEach(reasons) { r in Text(r.text).font(.subheadline) }
                if dive.starred { Text("Starred by hand.").font(.subheadline) }
            }
        }
    }

    private func completenessCard(_ dive: Dive, place: String) -> some View {
        let level = Completeness.of(dive, place: place)
        let missing = LogbookRules.missing(dive, place: place)
        return Card {
            HStack(spacing: 8) { CompletenessMark(level: level); Text(level.meaning).font(.footnote).foregroundStyle(Look.quiet) }
            if !missing.isEmpty { Text("Still missing: \(missing.joined(separator: ", ")).").font(.subheadline) }
        }
    }
}

/// The first photo of a dive across the top; with no photo, a calm band with the water's name and dot.
struct LogbookHero: View {
    @EnvironmentObject var store: Store
    let dive: Dive
    @State private var image: CGImage?
    @State private var waiting = false

    var body: some View {
        ZStack {
            Look.field
            if let image {
                Image(decorative: image, scale: 1).resizable().scaledToFill()
            } else {
                VStack(spacing: 6) {
                    WaterDot(water: dive.water, size: 18)
                    Text(Water.of(dive.water)?.title ?? "Water not said").font(.headline)
                    if waiting { Text("Photo still coming from iCloud").font(.footnote).foregroundStyle(Look.quiet) }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: dive.photoFileIDs.isEmpty ? 72 : 210)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .task(id: dive.photoFileIDs.first ?? "") { await load() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(dive.photoFileIDs.isEmpty ? "No photo. Water: \(Water.of(dive.water)?.title ?? "not said")" : "First photo of the dive")
    }

    private func load() async {
        image = nil; waiting = false
        guard let id = dive.photoFileIDs.first, let ref = store.data.file(id) else { return }
        let url = store.files.url(ref.fileName), ext = ref.ext
        if store.files.isWaitingForCloud(ref.fileName) { waiting = true; try? FileManager.default.startDownloadingUbiquitousItem(at: url); return }
        image = await Task.detached(priority: .utility) { Pictures.thumbnail(url: url, ext: ext, side: 500) }.value
    }
}

/// Each diver's own column: side by side on a wide screen, stacked on iPhone. With one diver, no name.
struct LogbookSides<Content: View>: View {
    let parts: [DiverPart]
    let names: (String) -> String
    @ViewBuilder var content: (DiverPart) -> Content
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        let layout = (width == .regular && parts.count > 1) ? AnyLayout(HStackLayout(alignment: .top, spacing: 16)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
        layout {
            ForEach(parts) { p in
                VStack(alignment: .leading, spacing: 4) {
                    if parts.count > 1 { Text(names(p.diverID)).font(.subheadline.weight(.semibold)) }
                    content(p)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}
