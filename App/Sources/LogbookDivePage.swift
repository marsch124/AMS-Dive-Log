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
        ScrollViewReader { proxy in
        Page {
            LogbookHero(dive: dive, place: place)
            headCard(dive, place: place)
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
        }
        .accessibilityIdentifier("dive.page")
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
            Heading("Equipment", symbol: "wrench.and.screwdriver")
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
            Heading("Photos and sketches", symbol: "photo.on.rectangle")
            if dive.photoFileIDs.isEmpty && dive.sketchFileIDs.isEmpty { Text("No photos or sketches yet. Press Change to add them.").font(.subheadline).foregroundStyle(Look.quiet) }
            if !dive.photoFileIDs.isEmpty { FileStrip(title: "Photos", ids: .constant(dive.photoFileIDs), editable: false) }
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
            FactGrid { ForEach(dive.details.keys.sorted().filter { !JoinedDiveRules.isWrittenBuddy($0) }, id: \.self) { k in Fact(k, dive.details[k] ?? "") } }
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

/// The top band: the first photo with the place written over it; with no photo, a full band in the water's colour
/// with a large symbol and the place name.
struct LogbookHero: View {
    @EnvironmentObject var store: Store
    let dive: Dive
    var place = ""
    @State private var image: CGImage?
    @State private var waiting = false

    var body: some View {
        let w = Water.of(dive.water)
        let hasPhoto = !dive.photoFileIDs.isEmpty
        let onPhoto = hasPhoto && image != nil
        let ink: Color = onPhoto ? .white : (w.map(LogbookLook.ink) ?? .white)
        let title = place.isEmpty ? "Place not said" : place
        Rectangle().fill(w.map { Look.water($0) } ?? Look.field)
            .frame(maxWidth: .infinity)
            .frame(height: hasPhoto ? 200 : 84)
            .overlay { if let image { Image(decorative: image, scale: 1).resizable().scaledToFill() } }
            .overlay { if onPhoto { LinearGradient(colors: [.clear, .black.opacity(0.7)], startPoint: .center, endPoint: .bottom) } }
            .overlay(alignment: .bottomLeading) {
                HStack(spacing: 8) {
                    if onPhoto { LogbookWaterMark(water: dive.water, size: 38) }
                    else { Image(systemName: FilledSymbol.of(w?.symbol ?? "water.waves")).font(.system(size: 46, weight: .semibold)).foregroundStyle(ink) }
                    VStack(alignment: .leading, spacing: 0) {
                        Text(title).font(.title2.weight(.bold)).foregroundStyle(ink).lineLimit(2)
                        Text(w?.title ?? "Water not said").font(.subheadline.weight(.semibold)).foregroundStyle(ink.opacity(0.85))
                        if waiting { Text("Photo still coming from iCloud").font(.footnote).foregroundStyle(ink.opacity(0.85)) }
                    }
                    Spacer(minLength: 0)
                }
                .padding(8)
            }
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .task(id: dive.photoFileIDs.first ?? "") { await load() }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(dive.photoFileIDs.isEmpty ? "No photo. \(title). Water: \(w?.title ?? "not said")" : "First photo of the dive. \(title)")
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
