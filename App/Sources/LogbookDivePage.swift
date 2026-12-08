import SwiftUI
import DiveCore
import UniformTypeIdentifiers

/// One dive. Its first photo on top, then everything the dive holds — a panel only when `Panel.shown(for:)` says so.
struct DivePage: View {
    let diveID: String
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var changing = false
    @State private var dropping = false
    @State private var adding = false
    @State private var buddySigning = false
    @State private var buddyWriting = false
    @State private var buddyTyping = false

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
        .sheet(isPresented: $buddySigning) { DrawingSheet(title: "Buddy signature", onDone: { png, raw in saveBuddyDrawing(png: png, raw: raw, caption: BuddyNote.signature) }) }
        .sheet(isPresented: $buddyWriting) { DrawingSheet(title: "Buddy comment", onDone: { png, raw in saveBuddyDrawing(png: png, raw: raw, caption: BuddyNote.handwritten) }) }
        .sheet(isPresented: $buddyTyping) { BuddyCommentSheet(diveID: diveID) }
        .onAppear { if RunMode.showKey == "diveChange" { changing = true } }
    }

    // MARK: The page

    @ViewBuilder private func content(_ dive: Dive) -> some View {
        let panels = Set(Panel.shown(for: dive))
        let data = store.data
        let place = data.placeName(dive)
        ScrollViewReader { proxy in
        Page {
            LogbookHero(dive: dive, place: place, dropping: dropping)
            headCard(dive, place: place)
            Numbers010SurfaceInterval(dive: dive)   // 0.10 numbers lane: only when both times and the earlier dive's minutes are there
            if !dive.meta.toCheck.isEmpty { checkCard(dive) }
            if panels.contains(.basics) { basicsCard(dive) }
            if panels.contains(.gas) { gasCard(dive) }
            if panels.contains(.plan) { planCard(dive) }
            if panels.contains(.deco) { stopsCard(dive) }
            if panels.contains(.pulse) { pulseCard(dive) }
            if panels.contains(.conditions) { conditionsCard(dive) }
            if panels.contains(.team) { teamCard(dive, proxy: proxy) }
            if panels.contains(.wreck) { wreckCard(dive) }
            if panels.contains(.cave) { caveCard(dive) }
            if panels.contains(.ice) { iceCard(dive) }
            if panels.contains(.altitude) { altitudeCard(dive) }
            if panels.contains(.teaching) { teachingCard(dive) }
            if panels.contains(.equipment) { equipmentCard(dive) }
            if panels.contains(.seaLife) { seaLifeCard(dive) }
            DiveCheckCard(diveID: dive.id)
            if panels.contains(.notes) { notesCard(dive) }
            if panels.contains(.nearMiss) { nearMissCard(dive) }
            if panels.contains(.symptoms) { symptomsCard(dive) }
            let files = dive.parts.flatMap(\.computerFileIDs)
            if !files.isEmpty { Card { Heading("Dive computer", symbol: "waveform.path.ecg"); DiveProfileView(fileIDs: files) } }
            else { Numbers010DrawnProfile(dive: dive) }   // 0.10 numbers lane: drawn from max depth and time, says so
            if panels.contains(.media) { mediaCard(dive) }
            Story010DayPhotosCard(diveID: dive.id)   // 0.10 (story lane): the photos of the day, one tap to add
            if panels.contains(.scan) { scanCard(dive) }
            signaturesCard(dive)
            if panels.contains(.details) { detailsCard(dive) }
            starCard(dive)
            completenessCard(dive, place: place)
        }
        }
        .onDrop(of: DroppedPicture.types, isTargeted: $dropping) { providers in addDropped(providers); return true }
        .overlay {
            if dropping || adding {
                RoundedRectangle(cornerRadius: 14).strokeBorder(Tint.magenta.color, lineWidth: 4)
                    .overlay(alignment: .top) {
                        Label(adding ? "Adding …" : "Let go to add them to this dive", systemImage: "photo.badge.plus")
                            .font(.headline).padding(.horizontal, 14).padding(.vertical, 8)
                            .background(Tint.magenta.color, in: Capsule()).foregroundStyle(.white).padding(.top, 10)
                    }
                    .allowsHitTesting(false)
            }
        }
        .accessibilityIdentifier("dive.page")
    }

    /// Photos dropped anywhere on the page join this dive: made into pictures like the Photos button does,
    /// kept with the day they were taken (or the dive's day), added after the photos already there.
    private func addDropped(_ providers: [NSItemProvider]) {
        adding = true
        Task { @MainActor in
            var added: [String] = []
            var videos = 0
            let day = store.data.dive(diveID)?.day ?? ""
            for p in providers {
                guard let got = await DroppedPicture.bytes(p) else { continue }
                let raw: Data
                switch got {
                case .video(let url, let ext, let temporary):
                    let scoped = url.startAccessingSecurityScopedResource()
                    if let id = store.addFile(copying: url, ext: ext, kind: "video", name: url.lastPathComponent, day: day) { added.append(id); videos += 1 }
                    if scoped { url.stopAccessingSecurityScopedResource() }
                    if temporary { try? FileManager.default.removeItem(at: url) }
                    continue
                case .picture(let d): raw = d
                }
                guard let jpg = Pictures.jpeg(from: raw) else { continue }
                let taken = Pictures.dayTaken(raw)
                if let id = store.addFile(jpg, ext: "jpg", kind: "photo", day: taken.isEmpty ? day : taken) { added.append(id) }
            }
            adding = false
            guard !added.isEmpty, var d = store.data.dive(diveID) else {
                store.showToast("Nothing could be added. Only photos and videos can be dropped on a dive.")
                return
            }
            d.photoFileIDs += added
            store.put(d, in: \.dives, action: "photos added")
            let photos = added.count - videos
            let words = [photos > 0 ? Num.count(photos, "photo", "photos") : nil, videos > 0 ? Num.count(videos, "video", "videos") : nil].compactMap { $0 }.joined(separator: " and ")
            store.showToast(words + " added to this dive.")
        }
    }

    /// "Make it a signature picture": the photo moves to the front, so it shows in the top band.
    private func makeSignature(_ id: String) {
        guard let d = store.data.dive(diveID), d.photoFileIDs.first != id else { return }
        store.put(DiveMedia.makingSignature(id, of: d), in: \.dives, action: "signature picture")
    }

    // MARK: Head

    private func headCard(_ dive: Dive, place: String) -> some View {
        let kinds = dive.ticks
        let starred = Milestones.starredDiveIDs(in: store.data).contains(dive.id)
        return Card {
            FactGrid {
                Fact("Day", dive.day.isEmpty ? "not known" : Day.shown(dive.day))
                if !dive.timeIn.isEmpty { Fact("In the water", dive.timeIn) }
                Fact("Water", Water.of(dive.water)?.title ?? "not said")
            }
            if starred || !kinds.isEmpty {
                Flow(spacing: 4) {
                    if starred { HStack(spacing: 4) { StarMark(); Text("Star").font(.footnote.weight(.semibold)).foregroundStyle(Tint.marigold.color) } }
                    ForEach(kinds, id: \.self) { t in LogbookTickBadge(tick: DiveTick(rawValue: t), raw: t) }
                }
            }
            if store.data.site(dive.siteID) != nil || store.data.trip(dive.tripID) != nil {
                FieldGrid(minimum: 200) {
                    if let site = store.data.site(dive.siteID) {
                        NavigationLink(value: Route.site(site.id)) { LogbookRowLook(symbol: "mappin.and.ellipse", tint: .green, title: site.name, caption: "Dive site") }.buttonStyle(.plain)
                    }
                    if let trip = store.data.trip(dive.tripID) {
                        NavigationLink(value: Route.trip(trip.id)) { LogbookRowLook(symbol: "airplane", tint: .sky, title: trip.name, caption: "Trip") }.buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func checkCard(_ dive: Dive) -> some View {
        Card {
            Heading("To check", symbol: "questionmark.circle")
            Flow(spacing: 4) {
                ForEach(dive.meta.toCheck, id: \.self) { w in
                    Text(w.prefix(1).uppercased() + w.dropFirst()).font(.footnote.weight(.semibold)).foregroundStyle(Tint.amber.ink)
                        .padding(.horizontal, 8).frame(minHeight: 24).background(Tint.amber.color, in: Capsule())
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Best guesses to look at: \(dive.meta.toCheck.joined(separator: ", "))")
            Button { store.markChecked(dive.id, in: \.dives) } label: { Label("Checked", systemImage: "checkmark") }
                .buttonStyle(MainButtonStyle())
                .accessibilityIdentifier("dive.checked")
            Text("Press Checked when you have looked at them. The marks go away.").font(.footnote).foregroundStyle(Look.quiet)
        }
        .part(.amber)
    }

    // MARK: The divers' own facts

    private func basicsCard(_ dive: Dive) -> some View {
        Card {
            Heading("Dive", symbol: "water.waves")
            LogbookSides(parts: dive.parts, names: store.name(of:), anchors: true) { p in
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
            LogbookSides(parts: dive.parts, names: store.name(of:), grid: false) { p in
                if p.gases.isEmpty { Text("No gas written.").font(.subheadline).foregroundStyle(Look.quiet) }
                ForEach(p.gases) { g in
                    VStack(alignment: .leading, spacing: 4) {
                        LogbookSubHeading(title: [g.role.isEmpty ? "Gas" : g.role.capitalized, Calc.mixName(o2: g.o2, he: g.he)].joined(separator: " · "), symbol: "bubbles.and.sparkles", tint: .lime)
                        FactGrid {
                            if g.litres > 0 { Fact("Cylinder", Num.text(g.litres) + " l") }
                            if let t = Calc.pressureText(g) { Fact("Pressure", t) }
                            calculatedLines(g, part: p)
                        }
                    }
                }
                let sac = Calc.sacShown(p)
                let otu = Calc.otu(p)
                if sac != nil || (otu ?? 0) > 0 {
                    FactGrid {
                        if let sac { LogbookFact(name: "Air use", value: Num.text(sac.value) + " l/min" + (sac.calculated ? "" : ", typed"), calculated: sac.calculated) }
                        if let otu, otu > 0 { LogbookFact(name: "Oxygen units (OTU)", value: Num.text(otu.rounded()), calculated: true) }
                    }
                }
            }
        }
    }

    @ViewBuilder private func calculatedLines(_ g: GasUse, part p: DiverPart) -> some View {
        if let mod = Calc.mod(o2: g.o2) {
            LogbookFact(name: "Deepest for 1.4 bar oxygen (MOD)", value: Num.text(mod) + " m", calculated: true)
        }
        if p.maxDepth > 0 {
            LogbookFact(name: "Oxygen pressure at max depth", value: String(format: "%.2f bar", Calc.pO2(o2: g.o2, depth: p.maxDepth)), calculated: true)
            if g.he > 0 { LogbookFact(name: "Narcotic depth (END)", value: Num.text(Calc.end(he: g.he, depth: p.maxDepth).rounded()) + " m", calculated: true) }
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
                ForEach(p.stops) { s in Fact("Stop at \(Num.text(s.depth)) m", Num.minutes(s.minutes) + (s.gas.isEmpty ? "" : " on \(s.gas)")) }
            }
        }
    }

    // MARK: Plan and what happened

    private func planCard(_ dive: Dive) -> some View {
        let actual = dive.parts.first { $0.diverID == store.me?.id } ?? dive.parts.first
        return Card {
            Heading("Plan and what happened", symbol: "arrow.left.arrow.right")
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    LogbookSubHeading(title: "Planned", symbol: "list.clipboard", tint: .periwinkle)
                    if dive.plan.isEmpty && dive.notesPlanned.isEmpty { Text("No plan was written.").font(.footnote).foregroundStyle(Look.quiet) }
                    FactGrid(minimum: 120) {
                        if dive.plan.maxDepth > 0 { Fact("Max depth", Num.text(dive.plan.maxDepth) + " m") }
                        if dive.plan.bottomMinutes > 0 { Fact("Bottom time", Num.minutes(dive.plan.bottomMinutes)) }
                        if dive.plan.runtimeMinutes > 0 { Fact("Run time", Num.minutes(dive.plan.runtimeMinutes)) }
                        if dive.plan.turnPressure > 0 { Fact("Turn at", Num.text(dive.plan.turnPressure) + " bar") }
                        ForEach(dive.plan.gases) { g in Fact("Gas: " + (g.role.isEmpty ? "gas" : g.role), Calc.mixName(o2: g.o2, he: g.he)) }
                        ForEach(dive.plan.stops) { s in Fact("Stop at \(Num.text(s.depth)) m", Num.minutes(s.minutes) + (s.gas.isEmpty ? "" : " on \(s.gas)")) }
                    }
                    if !dive.notesPlanned.isEmpty { Text(dive.notesPlanned).font(.footnote) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: 4) {
                    LogbookSubHeading(title: "What happened", symbol: "checkmark.seal", tint: .green)
                    FactGrid(minimum: 120) {
                        if let p = actual {
                            if p.maxDepth > 0 { Fact("Max depth", Num.text(p.maxDepth) + " m") }
                            if p.minutes > 0 { Fact("Dive time", Num.minutes(p.minutes)) }
                            ForEach(p.stops) { s in Fact("Stop at \(Num.text(s.depth)) m", Num.minutes(s.minutes) + (s.gas.isEmpty ? "" : " on \(s.gas)")) }
                        }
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
            FactGrid {
                if let t = dive.waterTemp { Fact("Water", Num.text(t) + " °C") }
                if let t = dive.airTemp { Fact("Air", Num.text(t) + " °C") }
                if let v = dive.visibility { Fact("Visibility", Num.text(v) + " m") }
                if !dive.current.isEmpty { Fact("Current", dive.current) }
                if !dive.waves.isEmpty { Fact("Waves", dive.waves) }
                if !dive.weather.isEmpty { Fact("Weather", dive.weather) }
                if !dive.entry.isEmpty { Fact("Entry", dive.entry) }
            }
            Imports010WeatherFill(dive: dive)
        }
    }

    private func teamCard(_ dive: Dive, proxy: ScrollViewProxy) -> some View {
        let buddies = dive.buddyIDs.compactMap { store.data.contact($0) }
        let guide = store.data.contact(dive.guideID)
        let centre = store.data.contact(dive.centreID)
        return Card {
            Heading("Team", symbol: "person.2")
            let written = JoinedDiveRules.writtenBuddies(dive)
            // Both divers logged this dive: they were each other's buddy, even when no buddy name was written.
            let together = buddies.isEmpty && written.isEmpty ? JoinedDiveRules.divedTogether(dive).filter { !store.name(of: $0).isEmpty } : []
            if buddies.isEmpty && guide == nil && centre == nil && dive.boat.isEmpty && written.isEmpty && together.count < 2 { Text("Nobody written.").font(.subheadline).foregroundStyle(Look.quiet) }
            if !written.isEmpty { FactGrid { ForEach(written, id: \.label) { w in Fact(w.label, w.names) } } }
            if together.count >= 2 { togetherRow(together, proxy: proxy) }
            FieldGrid(minimum: 170) {
                ForEach(buddies) { c in contactRow(c, role: "Buddy", symbol: "person.2", tint: .violet) }
                if let g = guide { contactRow(g, role: "Guide", symbol: "figure.wave", tint: .lime) }
                if let c = centre { contactRow(c, role: "Dive centre", symbol: "building.2", tint: .periwinkle) }
            }
            if !dive.boat.isEmpty { FactGrid { Fact("Boat", dive.boat) } }
        }
    }

    /// "Dived together": each name is a button in that diver's colour (the colours of the Dive card's columns);
    /// a tap scrolls to what that diver logged.
    private func togetherRow(_ diverIDs: [String], proxy: ScrollViewProxy) -> some View {
        let icon = FieldIcon.of("Dived together", unit: "")
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center, spacing: 5) {
                IconBadge(symbol: icon.symbol, tint: icon.tint, size: 32)
                Text("Dived together").font(.caption.weight(.medium)).foregroundStyle(icon.tint.color)
            }
            Flow(spacing: 6) {
                ForEach(Array(diverIDs.enumerated()), id: \.element) { i, id in
                    Button { withAnimation { proxy.scrollTo(JoinedDiveRules.sideKey(id), anchor: .top) } } label: {
                        Label(store.name(of: id), systemImage: "person.fill")
                    }
                    .buttonStyle(SmallButtonStyle()).part(i == 0 ? .violet : .pink)
                    .accessibilityIdentifier("dive.together.\(i)")
                }
            }
            Text("Tap a name to see what that diver logged.").font(.footnote).foregroundStyle(Look.quiet)
        }
    }

    private func contactRow(_ c: Contact, role: String, symbol: String, tint: Tint) -> some View {
        NavigationLink(value: Route.contact(c.id)) { LogbookRowLook(symbol: symbol, tint: tint, title: c.name, caption: role) }.buttonStyle(.plain)
    }

    private func wreckCard(_ dive: Dive) -> some View {
        Card {
            Heading("Wreck", symbol: "ferry")
            FactGrid {
                if !dive.wreckName.isEmpty { Fact("Wreck", dive.wreckName) }
                if !dive.penetration.isEmpty { Fact("Penetration", dive.penetration) }
            }
        }
    }
    private func caveCard(_ dive: Dive) -> some View {
        Card { Heading("Cave or mine", symbol: "mountain.2"); if !dive.lineUsed.isEmpty { Fact("Line", dive.lineUsed) } else { Text("Nothing written.").font(.subheadline).foregroundStyle(Look.quiet) } }
    }
    private func iceCard(_ dive: Dive) -> some View {
        Card {
            Heading("Ice", symbol: "snowflake")
            if dive.iceThicknessCm > 0 { FactGrid { Fact("Ice thickness", Num.text(dive.iceThicknessCm) + " cm") } }
            if !dive.iceNotes.isEmpty { Text(dive.iceNotes).font(.subheadline) }
        }
    }
    private func altitudeCard(_ dive: Dive) -> some View {
        Card { Heading("Altitude", symbol: "mountain.2.circle"); Fact("Height of the water", Num.text(dive.altitudeM) + " m above the sea") }
    }
    private func teachingCard(_ dive: Dive) -> some View {
        Card {
            Heading("Teaching", symbol: "graduationcap")
            FactGrid {
                if !dive.teachingCourse.isEmpty { Fact("Course", dive.teachingCourse) }
                if !dive.teachingRole.isEmpty { Fact("Role", dive.teachingRole) }
                if dive.teachingStudents > 0 { Fact("Students", "\(dive.teachingStudents)") }
            }
            if !dive.teachingNotes.isEmpty { Text(dive.teachingNotes).font(.subheadline) }
        }
    }

    private func equipmentCard(_ dive: Dive) -> some View {
        Card {
            Heading("Equipment", symbol: "ams.equipment")
            LogbookSides(parts: dive.parts, names: store.name(of:)) { p in
                let items = p.equipmentIDs.compactMap { store.data.gearItem($0) }
                if items.isEmpty { Text("None written.").font(.subheadline).foregroundStyle(Look.quiet) }
                FieldGrid(minimum: 160) {
                    ForEach(items) { g in
                        NavigationLink(value: Route.gear(g.id)) {
                            LogbookRowLook(symbol: GearKind(rawValue: g.kind)?.symbol ?? "shippingbox", tint: LogbookLook.gearTint(g.kind), title: g.name, caption: GearKind(rawValue: g.kind)?.title ?? "")
                        }.buttonStyle(.plain)
                    }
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
            FieldGrid(minimum: 160) {
                ForEach(kinds) { s in
                    LogbookRowLook(symbol: "fish", tint: .coral, title: s.name, caption: first[s.id]?.id == dive.id ? "First seen on this dive" : "", trailing: nil)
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
                    if !p.nearMiss.learned.isEmpty { FactGrid { Fact("Learned", p.nearMiss.learned) } }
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
                    FactGrid {
                        if p.symptoms.afterMinutes > 0 { Fact("Started", Num.minutes(p.symptoms.afterMinutes) + " after surfacing") }
                        if !p.symptoms.action.isEmpty { Fact("What was done", p.symptoms.action) }
                        if !p.symptoms.followUpDay.isEmpty { Fact("Follow up on", Day.shown(p.symptoms.followUpDay)) }
                    }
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
            Heading("Photos, videos and sketches", symbol: "photo.on.rectangle")
            let pictures = DiveMedia.pictures(dive, in: store.data)
            let videos = DiveMedia.videos(dive, in: store.data)
            if dive.photoFileIDs.isEmpty && dive.sketchFileIDs.isEmpty { Text("No photos, videos or sketches yet. Press Change to add them.").font(.subheadline).foregroundStyle(Look.quiet) }
            if !pictures.isEmpty { FileStrip(title: "Photos", ids: .constant(pictures), editable: false, onSignature: { makeSignature($0) }) }
            if !videos.isEmpty {
                Text(videos.count == 1 ? "Video" : "Videos").font(.footnote).foregroundStyle(Look.quiet)
                ForEach(videos, id: \.self) { StoryVideo(fileID: $0) }
            }
            if pictures.count > 2 {
                #if os(macOS)
                Text("The first three photos are the signature pictures at the top. Right-click a photo to make it one.").font(.footnote).foregroundStyle(Look.quiet)
                #else
                Text("The first three photos are the signature pictures at the top. Press and hold a photo to make it one.").font(.footnote).foregroundStyle(Look.quiet)
                #endif
            }
            #if os(macOS)
            Text("Drag photos or videos from the Photos app onto this page to add them to the dive.").font(.footnote).foregroundStyle(Look.quiet)
            #endif
            if !dive.sketchFileIDs.isEmpty { FileStrip(title: "Sketches", ids: .constant(dive.sketchFileIDs), kind: "sketch", editable: false) }
        }
    }

    @ViewBuilder private func scanCard(_ dive: Dive) -> some View {
        let pages = JoinedDiveRules.pages(dive)
        Card {
            Heading(pages.count > 1 ? "Logbook pages" : "Logbook page", symbol: "book")
            ForEach(Array(pages.enumerated()), id: \.offset) { _, pg in scanPage(pg.scan, whose: pg.diverID.isEmpty ? nil : store.name(of: pg.diverID)) }
        }
    }

    /// One old-logbook page: a link to the book and the page itself. `whose` names the diver when it is their own page.
    @ViewBuilder private func scanPage(_ scan: ScanRef, whose: String?) -> some View {
        if let book = store.data.book(scan.bookID) {
            NavigationLink(value: Route.book(book.id)) {
                LogbookRowLook(symbol: "book", tint: .paper, title: book.title.isEmpty ? "The old logbook" : book.title,
                               caption: "Page \(scan.page)" + (whose.map { " · \($0)'s page" } ?? ""))
            }.buttonStyle(.plain)
            if let ref = store.data.file(book.fileID), !store.files.isWaitingForCloud(ref.fileName) {
                PDFPageView(url: store.files.url(ref.fileName), page: .constant(scan.page))
                    .frame(height: 380)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                Text("Still coming from iCloud").font(.subheadline).foregroundStyle(Look.quiet)
            }
        } else {
            Text("The scanned book is not here.").font(.subheadline).foregroundStyle(Look.quiet)
        }
    }

    /// Always on the page: the buddy (or instructor, or centre) signs right here, on the screen, after the dive,
    /// and may leave a comment — written by hand (Apple Pencil, finger, mouse) or typed.
    private func signaturesCard(_ dive: Dive) -> some View {
        let own = dive.parts.filter { !$0.signatureFileID.isEmpty }
        let handwritten = dive.signatureFileIDs.filter { store.data.file($0)?.caption == BuddyNote.handwritten }
        let signed = dive.signatureFileIDs.filter { !handwritten.contains($0) }
        let typed = dive.details[BuddyNote.typedKey] ?? ""
        let buddies = dive.buddyIDs.compactMap { store.data.contact($0)?.name }.filter { !$0.isEmpty }
        return Card {
            Heading("Buddy signature and comment", symbol: "signature")
            if signed.isEmpty {
                Text(buddies.isEmpty ? "No buddy has signed this dive yet." : "No signature yet from \(buddies.joined(separator: ", ")).").font(.subheadline).foregroundStyle(Look.quiet)
            } else {
                FileStrip(title: "Signed by your buddy, instructor or dive centre", ids: .constant(signed), kind: "signature", editable: false)
            }
            if !typed.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Comment from your buddy").font(.footnote).foregroundStyle(Look.quiet)
                    Text(verbatim: typed).font(.body).textSelection(.enabled)
                }
                .accessibilityIdentifier("dive.buddyComment")
            }
            if !handwritten.isEmpty { FileStrip(title: "Comment written by hand", ids: .constant(handwritten), kind: "signature", editable: false) }
            Button { buddySigning = true } label: {
                Label(signed.isEmpty ? "Let your buddy sign" : "Add another signature", systemImage: "signature").frame(maxWidth: .infinity)
            }
            .buttonStyle(MainButtonStyle()).environment(\.partTint, .violet)
            .accessibilityIdentifier("dive.buddySign")
            HStack(spacing: 8) {
                Button { buddyWriting = true } label: { Label("Comment by hand", systemImage: "pencil.and.scribble").frame(maxWidth: .infinity) }
                    .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("dive.buddyWrite")
                Button { buddyTyping = true } label: { Label(typed.isEmpty ? "Type a comment" : "Change the comment", systemImage: "keyboard").frame(maxWidth: .infinity) }
                    .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("dive.buddyType")
            }
            .environment(\.partTint, .violet)
            Text("Hand the device to your buddy: sign or write with the Apple Pencil or a finger, or type with the keyboard.").font(.footnote).foregroundStyle(Look.quiet)
            ForEach(own) { p in
                VStack(alignment: .leading, spacing: 2) {
                    Text("Signed by \(store.name(of: p.diverID))").font(.footnote).foregroundStyle(Look.quiet)
                    FileStrip(title: "", ids: .constant([p.signatureFileID]), kind: "signature", editable: false)
                }
            }
        }
        .accessibilityIdentifier("dive.signatures")
    }

    private func saveBuddyDrawing(png: Data, raw: Data?, caption: String) {
        guard var d = store.data.dive(diveID) else { return }
        let drawingID = raw.flatMap { store.addFile($0, ext: "drawing", kind: "drawing", day: d.day) } ?? ""
        guard let id = store.addFile(png, ext: "png", kind: "signature", caption: caption, day: d.day, drawingFileID: drawingID) else { return }
        d.signatureFileIDs.append(id)
        store.put(d, in: \.dives, action: caption == BuddyNote.handwritten ? "buddy comment" : "buddy signature")
        store.showToast(caption == BuddyNote.handwritten ? "The comment is kept with this dive." : "The signature is kept with this dive.")
    }

    @ViewBuilder private func detailsCard(_ dive: Dive) -> some View {
        let keys = dive.details.keys.sorted().filter { !JoinedDiveRules.isWrittenBuddy($0) && $0 != BuddyNote.typedKey && !MapSpots.keys.contains($0) }
        if !keys.isEmpty {
            Card {
                Heading("More details", symbol: "list.bullet")
                FactGrid { ForEach(keys, id: \.self) { k in Fact(k, dive.details[k] ?? "") } }
            }
        }
    }

    // MARK: Star and completeness

    @ViewBuilder private func starCard(_ dive: Dive) -> some View {
        let reasons = store.data.divers.flatMap { Milestones.stars(in: store.data, diverID: $0.id) }.filter { $0.diveID == dive.id }
        if !reasons.isEmpty || dive.starred {
            Card {
                Heading("Why this dive has a star", symbol: "star")
                ForEach(reasons) { r in Text(r.text).font(.subheadline) }
                if dive.starred { Text("Starred by hand.").font(.subheadline) }
            }
        }
    }

    private func completenessCard(_ dive: Dive, place: String) -> some View {
        let level = Completeness.of(dive, place: place)
        let missing = LogbookRules.missing(dive, place: place)
        return Card {
            Heading("How complete it is", symbol: "checklist")
            HStack(spacing: 8) { CompletenessMark(level: level); Text(level.meaning).font(.footnote).foregroundStyle(Look.quiet) }
            if !missing.isEmpty { Text("Still missing: \(missing.joined(separator: ", ")).").font(.subheadline) }
        }
    }
}

/// The top band: the place in big letters on the water's colour, and on the right the dive's three signature
/// pictures (its first three photos). On the Mac and iPad an empty place says photos can be dropped there.
struct LogbookHero: View {
    @EnvironmentObject var store: Store
    @Environment(\.horizontalSizeClass) private var width
    let dive: Dive
    var place = ""
    var dropping = false
    @State private var viewing: ViewedFile?

    var body: some View {
        let w = Water.of(dive.water)
        let ink: Color = w.map(LogbookLook.ink) ?? .white
        let title = place.isEmpty ? "Place not said" : place
        let signature = DiveMedia.signature(dive, in: store.data)
        #if os(macOS)
        let roomy = true
        #else
        let roomy = width == .regular
        #endif
        let side: CGFloat = roomy ? 124 : 72
        let heading = HStack(alignment: .center, spacing: 8) {
            Image(sign: FilledSymbol.of(w?.symbol ?? "water.waves")).font(.system(size: roomy ? 46 : 36, weight: .semibold)).foregroundStyle(ink)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.title2.weight(.bold)).foregroundStyle(ink).lineLimit(3)
                Text(w?.title ?? "Water not said").font(.subheadline.weight(.semibold)).foregroundStyle(ink.opacity(0.85))
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
        }
        let tiles = HStack(spacing: 8) {
            ForEach(signature, id: \.self) { id in
                Button { viewing = ViewedFile(id: id) } label: { SignatureTile(id: id, side: side) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Signature picture. Opens it big.")
                    .accessibilityIdentifier("dive.signature")
            }
            // Where a picture can still go: only where photos can be dragged in (Mac, iPad).
            if roomy, signature.count < DiveMedia.signatureCount {
                ForEach(signature.count..<DiveMedia.signatureCount, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 10).strokeBorder(ink.opacity(dropping ? 0.95 : 0.45), style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                        .frame(width: side, height: side)
                        .overlay {
                            VStack(spacing: 2) {
                                Image(systemName: "photo.badge.plus").font(.title2)
                                Text("Drag photos here").font(.caption.weight(.semibold)).multilineTextAlignment(.center)
                            }
                            .foregroundStyle(ink.opacity(0.85)).padding(4)
                        }
                        .accessibilityIdentifier("dive.signature.empty")
                }
            }
        }
        // Mac and iPad: the three pictures on the right of the place. iPhone: the place on top, the three
        // pictures as a row of small squares under it, so the place keeps its whole width.
        Group {
            if roomy {
                HStack(alignment: .center, spacing: 8) { heading; tiles }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    heading
                    if !signature.isEmpty { tiles }
                }
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, minHeight: 84)
        .background(w.map { Look.water($0) } ?? Look.field, in: RoundedRectangle(cornerRadius: 12))
        .sheet(item: $viewing) { v in FileViewer(id: v.id) }
    }
}

/// One signature picture in the top band: square, rounded, white edge.
struct SignatureTile: View {
    @EnvironmentObject var store: Store
    let id: String
    var side: CGFloat
    @State private var image: CGImage?
    @State private var waiting = false
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10).fill(.black.opacity(0.25))
            if let image { Image(decorative: image, scale: 1).resizable().scaledToFill() }
            else { Image(sign: waiting ? "icloud.and.arrow.down" : "photo").font(.title2).foregroundStyle(.white.opacity(0.8)) }
        }
        .frame(width: side, height: side)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.white.opacity(0.9), lineWidth: 2))
        .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
        .task(id: id) { await load() }
    }
    private func load() async {
        image = nil; waiting = false
        guard let ref = store.data.file(id) else { return }
        let url = store.files.url(ref.fileName), ext = ref.ext, side = side
        if store.files.isWaitingForCloud(ref.fileName) { waiting = true; try? FileManager.default.startDownloadingUbiquitousItem(at: url); return }
        image = await Task.detached(priority: .utility) { Pictures.thumbnail(url: url, ext: ext, side: side) }.value
    }
}

/// Where a buddy's words are kept: a typed comment in the dive's details, a handwritten one as a drawn picture
/// beside the signatures (told apart by its caption). No new field, so older copies of the app keep them too.
enum BuddyNote {
    static let typedKey = "Buddy comment"
    static let signature = "Buddy signature"
    static let handwritten = "Buddy comment"
}

/// The buddy types a comment. Enter makes a new line; Save keeps it.
struct BuddyCommentSheet: View {
    let diveID: String
    @EnvironmentObject var store: Store
    @State private var text = ""
    @State private var loaded = false
    var body: some View {
        FormSheet(title: "Buddy comment", saveWord: "Save", canSave: true, onSave: { save() }) {
            Card {
                Heading("What your buddy wants to say", symbol: "keyboard")
                NoteRow("Comment", text: $text, minHeight: 160)
                Text("Leave it empty and press Save to take the comment away.").font(.footnote).foregroundStyle(Look.quiet)
            }
        }
        .task { if !loaded { loaded = true; text = store.data.dive(diveID)?.details[BuddyNote.typedKey] ?? "" } }
    }
    private func save() {
        guard var d = store.data.dive(diveID) else { return }
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        d.details[BuddyNote.typedKey] = t.isEmpty ? nil : t
        store.put(d, in: \.dives, action: "buddy comment")
    }
}

/// Pictures dragged onto a dive (from the Photos app, the Finder, a browser): their bytes, whatever form they come in.
enum DroppedPicture {
    static let types: [UTType] = [.fileURL, .image, .movie]
    enum Got { case picture(Data), video(URL, ext: String, temporary: Bool) }
    /// A picture's bytes, or a video as a file on disk (never read into memory whole).
    static func bytes(_ p: NSItemProvider) async -> Got? {
        if p.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            let url: URL? = await withCheckedContinuation { c in _ = p.loadObject(ofClass: URL.self) { u, _ in c.resume(returning: u) } }
            if let url {
                let ext = url.pathExtension.lowercased()
                if Pictures.videoExts.contains(ext) { return .video(url, ext: ext, temporary: false) }
                if let d = try? Data(contentsOf: url) { return .picture(d) }
            }
        }
        for t in [UTType.quickTimeMovie, .mpeg4Movie, .movie] where p.hasItemConformingToTypeIdentifier(t.identifier) {
            // The promised file is removed when the handler ends: it is copied to a place of our own first.
            let copy: URL? = await withCheckedContinuation { c in
                _ = p.loadFileRepresentation(forTypeIdentifier: t.identifier) { url, _ in
                    guard let url else { c.resume(returning: nil); return }
                    let to = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension(url.pathExtension.isEmpty ? "mov" : url.pathExtension.lowercased())
                    c.resume(returning: (try? FileManager.default.copyItem(at: url, to: to)) != nil ? to : nil)
                }
            }
            if let copy { return .video(copy, ext: copy.pathExtension, temporary: true) }
        }
        if let d = await picture(p) { return .picture(d) }
        return nil
    }
    private static func picture(_ p: NSItemProvider) async -> Data? {
        for t in [UTType.heic, .jpeg, .png, .tiff, .image] where p.hasItemConformingToTypeIdentifier(t.identifier) {
            // The Photos app hands over a file it writes on request (a "promise"); read it before it is cleared away.
            let fromFile: Data? = await withCheckedContinuation { c in
                _ = p.loadFileRepresentation(forTypeIdentifier: t.identifier) { url, _ in c.resume(returning: url.flatMap { try? Data(contentsOf: $0) }) }
            }
            if let fromFile { return fromFile }
            let raw: Data? = await withCheckedContinuation { c in _ = p.loadDataRepresentation(forTypeIdentifier: t.identifier) { d, _ in c.resume(returning: d) } }
            if let raw { return raw }
        }
        return nil
    }
}

/// Each diver's own column: side by side on a wide screen, stacked on iPhone. With one diver, no name.
/// `grid`: the facts inside sit side by side in a `FactGrid` (turn off where the content brings its own).
struct LogbookSides<Content: View>: View {
    let parts: [DiverPart]
    let names: (String) -> String
    var grid = true
    /// Marks where each diver's column starts, so "Dived together" can scroll to it (the Dive card only).
    var anchors = false
    @ViewBuilder var content: (DiverPart) -> Content
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        let layout = (width == .regular && parts.count > 1) ? AnyLayout(HStackLayout(alignment: .top, spacing: 8)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
        layout {
            ForEach(Array(parts.enumerated()), id: \.element.id) { i, p in
                VStack(alignment: .leading, spacing: 4) {
                    if parts.count > 1 {
                        let tint: Tint = i == 0 ? .violet : .pink
                        LogbookSubHeading(title: names(p.diverID), symbol: "person", tint: tint)
                    }
                    if grid { FactGrid { content(p) } } else { content(p) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(alignment: .top) { if anchors { Color.clear.frame(height: 1).id(JoinedDiveRules.sideKey(p.diverID)) } }
            }
        }
    }
}
