import SwiftUI
import UserNotifications
import DiveCore

// 0.10 safety lane: the trip's emergency card, a worked-out dive plan for a site, breath-hold tables with a timer,
// the pre-dive check on the dive page, and the monthly safety copy reminder.

// MARK: - 36 Emergency card of a trip

struct TripEmergencyCard: View {
    @EnvironmentObject var store: Store
    let tripID: String
    @State private var editing = false

    var body: some View {
        let t = store.data.trip(tripID)
        let e = t?.emergency ?? TripEmergency()
        Card {
            HStack {
                Heading("Emergency card", symbol: "cross.case")
                Spacer()
                Button(e.isEmpty ? "Fill in" : "Change") { editing = true }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("trip.emergency.change")
            }
            if e.isEmpty {
                Text("Nearest chamber, DAN number and the local emergency number for this trip — written down before you need them.")
                    .font(.subheadline).foregroundStyle(Look.quiet)
            } else {
                ForEach(EmergencyRules.lines(e), id: \.what) { line in EmergencyCallRow(what: line.what, value: line.value) }
                if !e.notes.isEmpty { Text(verbatim: e.notes).font(.subheadline) }
                EmergencyLockToggle()
            }
        }
        .accessibilityIdentifier("trip.emergency")
        .sheet(isPresented: $editing) { TripEmergencyEditor(tripID: tripID) }
        .onChange(of: e) { _, _ in EmergencyLockScreen.refresh(store) }
    }
}

/// One line of the card; a phone number in it can be called with one tap on the iPhone.
struct EmergencyCallRow: View {
    let what: String
    let value: String
    var body: some View {
        let number = value.components(separatedBy: " · ").last ?? value
        let digits = number.filter { $0.isNumber || $0 == "+" }
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 0) {
                Text(what).font(.caption.weight(.medium)).foregroundStyle(Tint.red.color)
                Text(verbatim: value).font(.headline)
            }
            Spacer()
            #if os(iOS)
            if digits.count >= 3, let url = URL(string: "tel:\(digits)") {
                Link(destination: url) { Label("Call", systemImage: "phone.fill") }.buttonStyle(SmallButtonStyle())
            }
            #endif
        }
        .accessibilityElement(children: .combine)
    }
}

struct TripEmergencyEditor: View {
    @EnvironmentObject var store: Store
    let tripID: String
    @State private var e = TripEmergency()
    @State private var loaded = false
    var body: some View {
        FormSheet(title: "Emergency card", onSave: save) {
            Card {
                Heading("Who to call", symbol: "phone")
                TextRow("Local emergency number", text: $e.localEmergency, prompt: "112")
                FieldGrid(minimum: 240) {
                    TextRow("Nearest chamber", text: $e.chamber, prompt: "Hyperbaric centre, town")
                    TextRow("Chamber phone", text: $e.chamberPhone)
                    TextRow("DAN emergency line", text: $e.danPhone)
                    TextRow("Hospital", text: $e.hospital)
                }
                NoteRow("Notes", text: $e.notes, minHeight: 60)
            }
        }
        .onAppear { if !loaded { e = store.data.trip(tripID)?.emergency ?? TripEmergency(); loaded = true } }
    }
    private func save() {
        guard var t = store.data.trip(tripID) else { return }
        t.emergency = e
        _ = store.put(t, in: \.trips)
    }
}

// MARK: - 35 Dive plan for a site

struct SiteDivePlanButton: View {
    let siteID: String
    @State private var open = false
    var body: some View {
        Button { open = true } label: { Label("Plan a dive here", systemImage: "gauge.with.dots.needle.bottom.50percent").frame(maxWidth: .infinity) }
            .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("site.planDive")
            .sheet(isPresented: $open) { SiteDivePlanSheet(siteID: siteID) }
    }
}

struct SiteDivePlanSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let siteID: String
    @State private var depth: Double = 18
    @State private var minutes: Double = 40
    @State private var o2 = 21
    @State private var he = 0
    @State private var gf = "40/85"
    @State private var air: Double = 0
    @State private var cylinder: Double = 12
    @State private var loaded = false

    var body: some View {
        let g = gf.split(separator: "/").compactMap { Double($0) }
        let plan = Buhlmann.plan(depth: max(1, depth), bottomMinutes: max(1, minutes), o2: o2, he: he,
                                 gfLow: (g.first ?? 40) / 100, gfHigh: (g.last ?? 85) / 100)
        let need = KitRules.gasNeed(maxDepth: depth, bottomMinutes: minutes, stops: plan.stops, air: air)
        let mod = GasMath.modShown(o2: o2), mod16 = GasMath.modShown(o2: o2, ppO2: 1.6)
        FormSheet(title: "Plan a dive · \(store.data.site(siteID)?.name ?? "")", saveWord: "Save as a plan", onSave: save) {
            Card {
                Heading("The dive", symbol: "arrow.down.to.line")
                FieldGrid {
                    NumberRow("Max depth", value: $depth, unit: "m")
                    NumberRow("Bottom time", value: $minutes, unit: "min")
                    IntRow("Oxygen", value: $o2, unit: "%")
                    IntRow("Helium", value: $he, unit: "%")
                    ChoiceRow("Gradient factors", selection: $gf, options: ["30/70", "40/85", "50/80", "100/100"].map { ($0, $0) }, none: nil)
                    NumberRow("Air use at the surface", value: $air, unit: "L/min")
                    NumberRow("Cylinder", value: $cylinder, unit: "L")
                }
            }
            Card {
                Heading("Worked out", symbol: "function")
                FactGrid {
                    Fact("Gas", GasMath.name(o2: o2, he: he))
                    Fact("Maximum depth of the gas", "\(mod) m at 1.4 · \(mod16) m at 1.6")
                    Fact("No-stop time at \(Num.text(depth)) m", plan.noStopMinutes >= 999 ? "more than 999 min" : "\(plan.noStopMinutes) min")
                    Fact("Way up", Num.minutes(plan.ascentMinutes.rounded(.up)))
                }
                if depth > Double(mod) {
                    Label("Deeper than this gas's maximum depth at 1.4.", systemImage: "exclamationmark.triangle.fill").font(.subheadline).foregroundStyle(Tint.amber.color)
                }
                if plan.stops.isEmpty {
                    Text("No stops needed by the model for this time; a safety stop is your choice.").font(.subheadline)
                } else {
                    Text("Stops").font(.caption.weight(.medium)).foregroundStyle(Look.quiet)
                    ForEach(plan.stops) { s in Text(verbatim: "\(Int(s.depth)) m · \(Num.minutes(s.minutes))").font(.headline) }
                }
                if air > 0 {
                    Fact("Gas for the dive", "\(Num.grouped(Int(need.total))) L" + (need.bar(cylinderLitres: cylinder).map { " · \(Int($0.rounded(.up))) bar from \(Num.text(cylinder)) L" } ?? ""))
                }
                HStack(spacing: 4) { CalculatedMark(); Text("Bühlmann ZH-L16C, gradient factors \(gf), square profile. Check it with your own computer or tables.").font(.footnote).foregroundStyle(Look.quiet) }
            }
            .accessibilityIdentifier("site.plan.result")
        }
        .onAppear {
            guard !loaded else { return }; loaded = true
            if let s = store.data.site(siteID), s.maxDepth > 0 { depth = min(s.maxDepth, 40) }
            if let me = store.me?.id {
                let sacs = store.data.live(store.data.dives).compactMap { d in d.parts.first { $0.diverID == me }.flatMap(Calc.sac) }
                if !sacs.isEmpty { air = (sacs.reduce(0, +) / Double(sacs.count)).rounded() }
            }
        }
    }

    /// Saves it as a "planned dive" in Planning and checklists, where gas and lists are kept.
    private func save() {
        let g = gf.split(separator: "/").compactMap { Double($0) }
        let plan = Buhlmann.plan(depth: depth, bottomMinutes: minutes, o2: o2, he: he, gfLow: (g.first ?? 40) / 100, gfHigh: (g.last ?? 85) / 100)
        var p = PlanEvent()
        p.kind = "dive"
        p.title = "Dive at \(store.data.site(siteID)?.name ?? "the site")"
        p.siteID = siteID
        p.day = Day.today
        if let me = store.me?.id { p.diverIDs = [me] }
        p.divePlan.maxDepth = depth
        p.divePlan.bottomMinutes = minutes
        p.divePlan.runtimeMinutes = (minutes + plan.ascentMinutes).rounded(.up)
        var gas = GasUse(); gas.o2 = o2; gas.he = he; gas.role = "bottom"; p.divePlan.gases = [gas]
        p.divePlan.stops = plan.stops
        p.divePlan.notes = "Worked out by the app: Bühlmann ZH-L16C, GF \(gf)."
        p.airUse = air
        _ = store.put(p, in: \.events)
    }
}

// MARK: - 30 Breath-hold tables

struct BreathTablesButton: View {
    @State private var open = false
    var body: some View {
        Button { open = true } label: { Label("Breath-hold tables (CO2 and O2)", systemImage: "timer").frame(maxWidth: .infinity) }
            .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("free.tables")
            .sheet(isPresented: $open) { BreathTablesSheet() }
    }
}

struct BreathTablesSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var kind = "co2"
    @State private var best = 0
    @State private var loaded = false
    @State private var running = false

    var body: some View {
        let table = kind == "co2" ? BreathTables.co2(best: max(30, best)) : BreathTables.o2(best: max(30, best))
        FormSheet(title: "Breath-hold tables", saveWord: "Done", onSave: {}) {
            Card {
                Heading("Dry training only", symbol: "figure.mind.and.body")
                Text("Lying down, on land, with someone near. Never in water.").font(.subheadline).foregroundStyle(Tint.amber.color)
                ChoiceRow("Table", selection: $kind, options: [("co2", "CO2 table: same hold, shorter rests"), ("o2", "O2 table: same rest, longer holds")], none: nil)
                IntRow("Best static hold", value: $best, unit: "s")
                Text("Best static: \(BreathTables.clock(best)) — from your logged sessions, change it if you like.").font(.footnote).foregroundStyle(Look.quiet)
            }
            Card {
                Heading("The rounds", symbol: "list.number")
                ForEach(Array(table.enumerated()), id: \.offset) { i, r in
                    Text(verbatim: "Round \(i + 1) · breathe \(BreathTables.clock(r.rest)) · hold \(BreathTables.clock(r.hold))").font(.subheadline)
                }
                Text("About \(BreathTables.total(table) / 60) minutes in all.").font(.footnote).foregroundStyle(Look.quiet)
                Button { running = true } label: { Label("Start", systemImage: "play.fill").frame(maxWidth: .infinity) }
                    .buttonStyle(MainButtonStyle()).accessibilityIdentifier("free.tables.start")
            }
        }
        .onAppear {
            guard !loaded else { return }; loaded = true
            best = BreathTables.bestStatic(store.data, diverID: store.me?.id ?? "") ?? 180
        }
        .sheet(isPresented: $running) { BreathTableRun(kind: kind, table: table) }
    }
}

/// The timer: a big clock counting down each breathing time and each hold. Tap "I breathed" to end a hold early.
struct BreathTableRun: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let kind: String
    let table: [HoldRound]
    @State private var round = 0
    @State private var holding = false
    @State private var left = 0
    @State private var held: [Int] = []
    @State private var finished = false
    @State private var saved = false
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 12) {
            Text(finished ? "Done" : "Round \(round + 1) of \(table.count)").font(.headline).foregroundStyle(Look.quiet)
            if !finished {
                Text(holding ? "Hold" : "Breathe").font(.largeTitle.weight(.bold)).foregroundStyle(holding ? Tint.pink.color : Tint.sky.color)
                Text(BreathTables.clock(left)).font(.system(.largeTitle, design: .rounded).weight(.heavy)).monospacedDigit()
                    .accessibilityIdentifier("free.tables.clock")
                if holding {
                    Button { endHold() } label: { Label("I breathed", systemImage: "wind").frame(maxWidth: .infinity) }.buttonStyle(MainButtonStyle())
                } else {
                    Button { startHold() } label: { Label("Start the hold now", systemImage: "forward.fill").frame(maxWidth: .infinity) }.buttonStyle(SmallButtonStyle())
                }
            } else {
                Text("Holds: " + held.map(BreathTables.clock).joined(separator: ", ")).font(.subheadline)
                Button { save() } label: { Label(saved ? "Saved as a dry training session" : "Save as a dry training session", systemImage: "square.and.arrow.down").frame(maxWidth: .infinity) }
                    .buttonStyle(MainButtonStyle()).disabled(saved).accessibilityIdentifier("free.tables.save")
            }
            Button(finished ? "Close" : "Stop") { dismiss() }.buttonStyle(SmallButtonStyle()).keyboardShortcut(.cancelAction)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(PageBackdrop())
        .foregroundStyle(Look.text)
        #if os(macOS)
        .frame(minWidth: 380, minHeight: 360)
        #endif
        .onAppear { left = table.first?.rest ?? 0 }
        .onReceive(tick) { _ in step() }
        #if os(iOS)
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        #endif
    }

    private func step() {
        guard !finished else { return }
        if left > 0 { left -= 1; return }
        if holding { endHold() } else { startHold() }
    }
    private func startHold() { holding = true; left = table[round].hold }
    private func endHold() {
        held.append(table[round].hold - left)
        holding = false
        round += 1
        if round >= table.count { finished = true } else { left = table[round].rest }
    }
    private func save() {
        var s = FreeSession()
        s.diverID = store.me?.id ?? ""
        s.day = Day.today
        s.kind = SessionKind.dry.rawValue
        s.notes = kind == "co2" ? "CO2 table" : "O2 table"
        s.dives = held.map { secs in var d = FreeDive(); d.discipline = "STA"; d.seconds = Double(secs); return d }
        saved = store.put(s, in: \.sessions)
    }
}

// MARK: - 37 Pre-dive check on the dive page

struct DiveCheckCard: View {
    @EnvironmentObject var store: Store
    let diveID: String
    var body: some View {
        if let d = store.data.dive(diveID) {
            Card {
                HStack {
                    Heading("Pre-dive check", symbol: "checklist")
                    Spacer()
                    if !d.checklist.isEmpty { Text(PreDiveRules.progress(d.checklist)).font(.footnote).foregroundStyle(Look.quiet) }
                }
                if d.checklist.isEmpty {
                    Button { change { $0.checklist = PreDiveRules.items(from: store.data.live(store.data.templates)) } } label: {
                        Label("Tick the pre-dive check for this dive", systemImage: "checklist").frame(maxWidth: .infinity)
                    }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("dive.check.start")
                } else {
                    ForEach(d.checklist) { item in
                        Button { change { dv in if let i = dv.checklist.firstIndex(where: { $0.id == item.id }) { dv.checklist[i].done.toggle() } } } label: {
                            Label(item.text, systemImage: item.done ? "checkmark.square.fill" : "square").frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).frame(minHeight: 32)
                    }
                    Text("Tap a line to tick it. Kept with this dive.").font(.footnote).foregroundStyle(Look.quiet)
                }
            }
            .accessibilityIdentifier("dive.check")
        }
    }
    private func change(_ f: (inout Dive) -> Void) {
        guard var d = store.data.dive(diveID) else { return }
        f(&d)
        _ = store.put(d, in: \.dives)
    }
}

// MARK: - 49 Monthly safety copy reminder

struct CopyReminderRow: View {
    @EnvironmentObject var store: Store
    /// Raised when the device has just been asked.
    @State private var asked = 0
    var body: some View {
        let last = SafetyCopyReminder.lastCopyDate(store)
        VStack(alignment: .leading, spacing: 4) {
            if let last {
                Fact("Last copy", "\(Day.shown(Day.text(last))) (\(CopyReminder.ago(last)))")
            } else {
                Fact("Last copy", "none yet")
            }
            ToggleRow("Remind me once a month to make a copy", isOn: Binding(
                get: { !store.data.settings.copyReminderOff },
                set: { on in store.updateSettings { $0.copyReminderOff = !on }; SafetyCopyReminder.schedule(store, ask: on) { asked += 1 } }))
                .accessibilityIdentifier("settings.copyReminder")
            if !store.data.settings.copyReminderOff { NoticePermissionLine(asked: asked) { SafetyCopyReminder.schedule(store) } }
            if CopyReminder.due(last: last) && !store.data.settings.copyReminderOff {
                Label("Over a month since the last copy: make one now.", systemImage: "clock.badge.exclamationmark").font(.subheadline).foregroundStyle(Tint.amber.color)
            }
        }
        .onAppear { SafetyCopyReminder.schedule(store) }
    }
}

enum SafetyCopyReminder {
    static let id = "safety.copy.monthly"
    /// The newest copy the diver made by hand ("Copy …"); the daily automatic copies count too, as they are copies.
    @MainActor static func lastCopyDate(_ store: Store) -> Date? {
        store.safetyCopies.compactMap { (try? $0.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate }.max()
    }
    /// One notification 30 days after the last copy, at 10:00. Cleared when the reminder is off.
    /// `told` is called once the device was asked.
    @MainActor static func schedule(_ store: Store, ask: Bool = false, told: (() -> Void)? = nil) {
        if RunMode.isUITest { return }
        let off = store.data.settings.copyReminderOff
        let last = lastCopyDate(store) ?? Date()
        if off { NoticeQueue.replace([], mine: { $0 == id }, known: [id], done: KitNotifier.tell(store)); return }
        Task { @MainActor in
            if ask {
                let allowed = await KitNotifier.askOnce()
                told?()
                guard allowed else { return }
                KitNotifier.scheduleAll(store)
            }
            guard !store.data.settings.copyReminderOff else { return }      // switched off while the device asked
            var when = Calendar.current.date(byAdding: .day, value: 30, to: last) ?? Date()
            // At 10:00 on that day, or the next 10:00 still to come (a moment that has passed never rings).
            let ten = { (d: Date) in Calendar.current.date(bySettingHour: 10, minute: 0, second: 0, of: d) ?? d }
            if ten(when) <= Date() { when = ten(Date()) > Date() ? Date() : Date().addingTimeInterval(86_400) }
            var parts = Calendar.current.dateComponents([.year, .month, .day], from: when); parts.hour = 10
            let content = UNMutableNotificationContent()
            content.title = "Dive Log"
            content.body = "Time for this month's safety copy of your logbook."
            NoticeQueue.replace([UNNotificationRequest(identifier: id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false))],
                                mine: { $0 == id }, done: KitNotifier.tell(store))
        }
    }
}
