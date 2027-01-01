import SwiftUI
import DiveCore

// MARK: - The list of plans

struct KitPlanningList: View {
    @EnvironmentObject var store: Store
    @State private var adding = false
    var body: some View {
        let plans = KitRules.splitPlans(store.data.live(store.data.events))
        let templates = store.data.live(store.data.templates)
        Page {
            KitTop(button: "Plan a dive", id: "planning.add") { adding = true }
            if plans.coming.isEmpty && plans.past.isEmpty {
                EmptyInvite(symbol: "checklist", title: "Plan your next dive or dive day: the dive plan, the gas, checklists by days before, the schedule and what to charge.", button: "Plan a dive") { adding = true }
            }
            if !plans.coming.isEmpty { group("Coming", symbol: "calendar", tint: .marigold, plans.coming) }
            if !plans.past.isEmpty { group("Past", symbol: "clock.arrow.circlepath", tint: .periwinkle, plans.past) }
            Card {
                Heading("Checklist templates", symbol: "doc.on.doc")
                NavigationLink { KitTemplatesPage() } label: {
                    HStack(spacing: 8) {
                        IconBadge(symbol: "doc.on.doc.fill", tint: .amber, size: 38)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("\(templates.count) \(templates.count == 1 ? "template" : "templates")").font(.headline)
                            Text("Your own starting lists. A new plan keeps its own copy.").font(.footnote).foregroundStyle(Look.quiet)
                        }
                        Spacer(minLength: 4)
                        KitChevron()
                    }
                    .kitRow().contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityIdentifier("planning.templates")
            }
        }
        .sheet(isPresented: $adding) { KitPlanEditor(planID: nil) }
        .onAppear(perform: seedTemplates)
    }

    /// The starting lists are made once; removing them all does not bring them back.
    private func seedTemplates() {
        guard !RunMode.isUITest, store.fileState == .ready, !store.data.settings.templatesSeeded, store.data.templates.isEmpty else { return }
        store.putAll(KitRules.startingTemplates(), in: \.templates, action: "added")
        store.updateSettings { $0.templatesSeeded = true }
    }

    /// Each plan is a card of its own with a coloured band on the left, in the colour of its kind.
    private func group(_ title: String, symbol: String, tint: Tint, _ plans: [PlanEvent]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            KitHeading(title: title, symbol: symbol, tint: tint)
            ForEach(plans) { p in
                NavigationLink { KitPlanPage(planID: p.id) } label: { row(p) }
                    .buttonStyle(.plain).accessibilityIdentifier("planning.row.\(p.id)")
            }
        }
    }
    private func row(_ p: PlanEvent) -> some View {
        let all = p.checklists.flatMap(\.items)
        let place = store.data.site(p.siteID)?.name ?? ""
        let look = KitLook.plan(p.kind)
        return HStack(spacing: 0) {
            Rectangle().fill(look.tint.color).frame(width: 8)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    IconBadge(symbol: look.symbol, tint: look.tint, size: 38)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(p.title.isEmpty ? KitRules.kindWord(p.kind) : p.title).font(.headline)
                        Text(KitRules.kindWord(p.kind)).font(.subheadline.weight(.medium)).foregroundStyle(look.tint.color)
                    }
                    Spacer(minLength: 4)
                    KitChevron()
                }
                FactGrid {
                    Fact("Day", Day.isValid(p.day) ? "\(Day.shown(p.day)), \(KitRules.inWords(p.day))" : "No day yet")
                    if !place.isEmpty { Fact("Place", place) }
                    if !all.isEmpty { Fact("Checklist", "\(all.filter(\.done).count) of \(all.count) ticked") }
                }
            }
            .padding(.horizontal, 8).padding(.vertical, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CardPaint(tint: look.tint))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

// MARK: - A plan's page

struct KitPlanPage: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let planID: String
    @State private var changing = false
    @State private var editDivePlan = false
    @State private var editGas = false
    @State private var editSchedule = false
    @State private var editList: KitListTarget?
    @State private var logging = false

    private var plan: PlanEvent? { store.data.events.first { $0.id == planID && !$0.isRemoved } }
    var body: some View {
        if let p = plan { page(p) } else { Page { EmptyInvite(symbol: "checklist", title: "This plan is no longer in the list.") } }
    }

    private func change(_ f: (inout PlanEvent) -> Void) {
        guard var p = plan else { return }
        f(&p); store.put(p, in: \.events)
    }

    private func page(_ p: PlanEvent) -> some View {
        let lists = KitRules.ordered(p.checklists)
        let before = lists.filter { KitRules.role(of: $0) == .before }
        let charging = lists.filter { KitRules.role(of: $0) == .charging }
        let after = lists.filter { KitRules.role(of: $0) == .after }
        let look = KitLook.plan(p.kind)
        return Page {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    IconBadge(symbol: look.symbol, tint: look.tint, size: 48)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(p.title.isEmpty ? KitRules.kindWord(p.kind) : p.title).font(.title3.weight(.semibold))
                        Text(KitRules.kindWord(p.kind)).font(.subheadline.weight(.medium)).foregroundStyle(look.tint.color)
                    }
                }
                FactGrid {
                    Fact("Day", Day.isValid(p.day) ? "\(Day.shown(p.day)), \(KitRules.inWords(p.day))" : "No day yet")
                    if let place = store.data.site(p.siteID)?.name, !place.isEmpty { Fact("Place", place) }
                    if !p.diveIDs.isEmpty { Fact("Dives logged", Num.grouped(p.diveIDs.count)) }
                }
                Button { logging = true } label: { Label("Log this dive", systemImage: "square.and.pencil") }
                    .buttonStyle(MainButtonStyle()).accessibilityIdentifier("plan.log")
                HStack(spacing: 8) {
                    Button { changing = true } label: { Label("Change", systemImage: "pencil").frame(maxWidth: .infinity, minHeight: 40) }.buttonStyle(SmallButtonStyle())
                    Button { store.remove(p.id, in: \.events, undoWord: "Plan"); dismiss() } label: { Label("Remove", systemImage: "minus.circle").frame(maxWidth: .infinity, minHeight: 40) }.buttonStyle(SmallButtonStyle())
                }
            }
            .padding(8)
            .background(CardPaint(tint: look.tint))
            divePlanCard(p)
            gasCard(p)
            Card {
                HStack {
                    Heading("Checklists by days before", symbol: "checklist")
                    Spacer()
                    addListMenu(p)
                }
                if before.isEmpty { Text("No checklist yet. Add one from your templates.").font(.subheadline).foregroundStyle(Look.quiet) }
            }
            ForEach(before) { listCard($0, p, showDays: true) }
            if charging.isEmpty {
                Card { HStack { KitHeading(title: "Charging list", symbol: "battery.100percent.bolt", tint: .lime); Spacer(); addButton("Add", id: "plan.addCharging") { addList(role: .charging) } } }
            } else { ForEach(charging) { listCard($0, p, showDays: false) } }
            scheduleCard(p)
            if after.isEmpty {
                Card { HStack { KitHeading(title: "After-dive to-dos", symbol: "flag.checkered", tint: .coral); Spacer(); addButton("Add", id: "plan.addAfter") { addList(role: .after) } } }
            } else { ForEach(after) { listCard($0, p, showDays: false) } }
            if !p.notes.isEmpty { Card { Heading("Notes", symbol: "note.text"); Text(p.notes).font(.subheadline) } }
        }
        .navigationTitle(p.title.isEmpty ? KitRules.kindWord(p.kind) : p.title)
        .sheet(isPresented: $changing) { KitPlanEditor(planID: p.id) }
        .sheet(isPresented: $editDivePlan) { KitDivePlanEditor(planID: p.id) }
        .sheet(isPresented: $editGas) { KitGasEditor(planID: p.id) }
        .sheet(isPresented: $editSchedule) { KitScheduleEditor(planID: p.id) }
        .sheet(item: $editList) { t in KitChecklistEditor(planID: p.id, listID: t.listID) }
        .sheet(isPresented: $logging) { DiveEditor(fromPlanID: p.id) }
    }

    private func addButton(_ word: String, id: String, _ action: @escaping () -> Void) -> some View {
        Button { action() } label: { Label(word, systemImage: "plus") }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier(id)
    }

    // The dive plan -----------------------------------------------------------
    private func divePlanCard(_ p: PlanEvent) -> some View {
        let d = p.divePlan
        return Card {
            HStack {
                Heading("Dive plan", symbol: "arrow.down.to.line")
                Spacer()
                Button(d.isEmpty ? "Add the dive plan" : "Change") { editDivePlan = true }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("plan.divePlan")
            }
            if d.isEmpty { Text("Depth, time, gases and stops, written down before the dive.").font(.subheadline).foregroundStyle(Look.quiet) } else {
                FactGrid {
                    if d.maxDepth > 0 { Fact("Max depth", Num.text(d.maxDepth) + " m") }
                    if d.bottomMinutes > 0 { Fact("Bottom time", Num.minutes(d.bottomMinutes)) }
                    if d.runtimeMinutes > 0 { Fact("Runtime", Num.minutes(d.runtimeMinutes)) }
                    if d.turnPressure > 0 { Fact("Turn at", Num.text(d.turnPressure) + " bar") }
                }
                ForEach(d.gases) { g in
                    KitLine(symbol: "bubbles.and.sparkles.fill", tint: .lime, text: "\(Calc.mixName(o2: g.o2, he: g.he))\(g.role.isEmpty ? "" : " · " + g.role)\(g.litres > 0 ? " · \(Num.text(g.litres)) L" : "")\(g.startBar > 0 ? " · \(Num.text(g.startBar)) bar" : "")")
                }
                ForEach(d.stops) { s in
                    KitLine(symbol: "pause.circle.fill", tint: .amber, text: "Stop \(Num.text(s.depth)) m · \(Num.minutes(s.minutes))\(s.gas.isEmpty ? "" : " · " + s.gas)")
                }
                if !d.notes.isEmpty { Text(d.notes).font(.footnote).foregroundStyle(Look.quiet) }
            }
            Text("The app writes the plan down and works out figures. It never says a plan is safe.").font(.footnote).foregroundStyle(Look.quiet)
        }
    }

    // The gas plan ------------------------------------------------------------
    private func gasCard(_ p: PlanEvent) -> some View {
        let d = p.divePlan
        let diver = p.diverIDs.first ?? store.me?.id ?? ""
        let air = KitRules.airUse(plan: p, data: store.data, diverID: diver)
        let need = air.map { KitRules.gasNeed(maxDepth: d.maxDepth, bottomMinutes: d.bottomMinutes, stops: d.stops, air: $0.value) }
        return Card {
            HStack {
                Heading("Gas plan", symbol: "gauge.with.needle")
                Spacer()
                Button("Change") { editGas = true }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("plan.gas")
            }
            if let air, let need, need.total > 0 {
                // One "calculated" mark for the whole card: every figure in it is worked out.
                CalculatedMark()
                FactGrid {
                    Fact("Air use", Num.text(air.value) + " L/min")
                    Fact("Gas needed", Num.grouped(Int(need.total.rounded())) + " L")
                    Fact("At depth", Num.grouped(Int(need.bottom.rounded())) + " L")
                    Fact("On the way up", Num.grouped(Int(need.ascent.rounded())) + " L")
                    Fact("At the stops", Num.grouped(Int(need.stops.rounded())) + " L")
                    ForEach(d.gases.filter { $0.litres > 0 }) { g in
                        if let bar = need.bar(cylinderLitres: g.litres) {
                            Fact("Pressure, \(Num.text(g.litres)) L \(g.role.isEmpty ? "cylinder" : g.role)", Num.text(bar) + " bar")
                        }
                    }
                }
                Text("Plain arithmetic from depth, time and air use. Any reserve is yours to add.").font(.footnote).foregroundStyle(Look.quiet)
            } else {
                Text(d.maxDepth > 0 ? "Type your air use to work out the gas." : "Add the dive plan with a depth and a time, and the gas is worked out here.").font(.subheadline).foregroundStyle(Look.quiet)
            }
            if !p.gasPlan.isEmpty { Text(p.gasPlan).font(.subheadline) }
        }
    }

    // Checklists --------------------------------------------------------------
    private func listCard(_ c: Checklist, _ p: PlanEvent, showDays: Bool) -> some View {
        let look = KitLook.list(c)
        return Card {
            HStack(alignment: .center, spacing: 6) {
                KitHeading(title: c.title.isEmpty ? "Checklist" : c.title, symbol: look.symbol, tint: look.tint)
                Text(KitRules.progress(c)).font(.footnote).foregroundStyle(Look.quiet)
                Spacer()
                Button("Change") { editList = KitListTarget(listID: c.id) }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("plan.list.change")
            }
            if showDays { Text(KitRules.daysWords(KitRules.daysBefore(of: c))).font(.footnote.weight(.semibold)).foregroundStyle(look.tint.color) }
            if c.items.isEmpty { Text("No items yet. Change the list to add some.").font(.subheadline).foregroundStyle(Look.quiet) }
            ForEach(c.items) { item in
                Button { tick(c.id, item.id) } label: {
                    HStack(spacing: 8) {
                        KitTick(done: item.done)
                        Text(item.text).font(.body).strikethrough(item.done, color: Look.quiet).foregroundStyle(item.done ? Look.quiet : Look.text)
                        Spacer(minLength: 0)
                    }
                    .kitRow().contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(item.text), \(item.done ? "ticked" : "not ticked")")
                .accessibilityIdentifier("plan.item.\(item.id)")
            }
        }
    }
    private func tick(_ listID: String, _ itemID: String) {
        change { p in
            guard let i = p.checklists.firstIndex(where: { $0.id == listID }), let j = p.checklists[i].items.firstIndex(where: { $0.id == itemID }) else { return }
            p.checklists[i].items[j].done.toggle()
        }
    }

    private func addListMenu(_ p: PlanEvent) -> some View {
        let templates = store.data.live(store.data.templates).sorted { $0.order < $1.order }
        return Menu {
            ForEach(templates) { t in
                let lists = t.checklists.filter { KitRules.role(of: $0) == .before }
                if !lists.isEmpty {
                    Menu(t.name.isEmpty ? "Template" : t.name) {
                        ForEach(lists) { l in Button(l.title) { add(copyOf: l) } }
                    }
                }
            }
            Button("An empty checklist") { var c = Checklist(); c.title = "New checklist"; c.daysBefore = 1; add(c) }
        } label: { Label("Add a checklist", systemImage: "plus") }
        .menuStyle(.button).buttonStyle(SmallButtonStyle()).fixedSize()
        .accessibilityIdentifier("plan.addChecklist")
    }
    private func add(copyOf l: Checklist) {
        var t = ChecklistTemplate(); t.checklists = [l]
        if let c = KitRules.checklists(from: t).first { add(c) }
    }
    private func add(_ c: Checklist) { change { $0.checklists.append(c) } }
    private func addList(role: KitRules.Role) {
        var c = Checklist(); c.title = role == .charging ? "Charging" : "After the dive"
        add(c); editList = KitListTarget(listID: c.id)
    }

    // The schedule ------------------------------------------------------------
    private func scheduleCard(_ p: PlanEvent) -> some View {
        Card {
            HStack {
                Heading("Schedule", symbol: "clock")
                Spacer()
                Button(p.schedule.isEmpty ? "Add a schedule" : "Change") { editSchedule = true }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("plan.schedule")
            }
            if p.schedule.isEmpty { Text("The times of the day.").font(.subheadline).foregroundStyle(Look.quiet) }
            ForEach(p.schedule) { r in
                HStack(spacing: 8) {
                    IconBadge(symbol: "clock.fill", tint: .violet, size: 34)
                    Text(r.time.isEmpty ? "—" : r.time).font(.subheadline.weight(.bold)).monospacedDigit().foregroundStyle(Tint.violet.color)
                    Text(r.what).font(.subheadline)
                    Spacer(minLength: 0)
                }
                .kitRow()
                .accessibilityElement(children: .combine)
            }
        }
    }
}

struct KitListTarget: Identifiable { let id = UUID(); let listID: String }

// MARK: - Editors of a plan

struct KitPlanEditor: View {
    @EnvironmentObject var store: Store
    let planID: String?
    @State private var p = PlanEvent()
    @State private var templateID = ""
    @State private var loaded = false
    var body: some View {
        let templates = store.data.live(store.data.templates).sorted { $0.order < $1.order }
        FormSheet(title: planID == nil ? "Plan a dive" : "Change the plan", canSave: !p.title.trimmingCharacters(in: .whitespaces).isEmpty, onSave: save) {
            Card {
                Heading("Plan", symbol: "list.clipboard")
                TextRow("Name", text: $p.title, prompt: "Old mine, level 4").accessibilityIdentifier("planEditor.title")
                FieldGrid {
                    ChoiceRow("Kind", selection: $p.kind, options: [("dive", "Planned dive"), ("day", "Dive day"), ("trip", "Trip")], none: nil)
                    ChoiceRow("Place", selection: $p.siteID, options: store.data.live(store.data.sites).sorted { $0.name < $1.name }.map { ($0.id, $0.name) }, none: "Not one of my places",
                              details: DivePicks.siteTwins(store.data.live(store.data.sites)))
                }
                DayRow("Day", day: $p.day)
                FieldBox(name: "Divers") {
                    Flow { ForEach(store.data.liveDivers) { d in Chip(title: d.firstName, symbol: "person", on: p.diverIDs.contains(d.id)) { toggle(d.id) } } }
                }
                NoteRow("Notes", text: $p.notes, minHeight: 60)
            }
            if planID == nil && !templates.isEmpty {
                Card {
                    Heading("Checklists", symbol: "checklist")
                    ChoiceRow("Start the checklists from", selection: $templateID, options: templates.map { ($0.id, $0.name) }, none: "Nothing, empty plan")
                    Text("The plan gets its own copy: changing it never changes the template.").font(.footnote).foregroundStyle(Look.quiet)
                }
            }
        }
        .onAppear {
            guard !loaded else { return }; loaded = true
            if let id = planID, let have = store.data.events.first(where: { $0.id == id }) { p = have }
            else { p.kind = "dive"; p.day = Day.today; p.diverIDs = store.me.map { [$0.id] } ?? []; templateID = templates.first?.id ?? "" }
        }
    }
    private func toggle(_ id: String) { if let i = p.diverIDs.firstIndex(of: id) { p.diverIDs.remove(at: i) } else { p.diverIDs.append(id) } }
    private func save() {
        var n = p
        if planID == nil, let t = store.data.live(store.data.templates).first(where: { $0.id == templateID }) {
            n.checklists = KitRules.checklists(from: t); n.schedule = KitRules.schedule(from: t)
        }
        store.put(n, in: \.events)
    }
}

struct KitDivePlanEditor: View {
    @EnvironmentObject var store: Store
    let planID: String
    @State private var d = DivePlan()
    @State private var loaded = false
    var body: some View {
        FormSheet(title: "Dive plan", onSave: save) {
            Card {
                Heading("Dive plan", symbol: "arrow.down.to.line")
                FieldGrid {
                    NumberRow("Max depth", value: $d.maxDepth, unit: "m")
                    NumberRow("Bottom time", value: $d.bottomMinutes, unit: "min")
                    NumberRow("Runtime", value: $d.runtimeMinutes, unit: "min")
                    NumberRow("Turn pressure", value: $d.turnPressure, unit: "bar")
                }
                Text("Bottom time is the time at depth; runtime is the whole dive.").font(.footnote).foregroundStyle(Look.quiet)
            }
            Card {
                Heading("Gases", symbol: "aqi.medium")
                KitEditableList(items: $d.gases, addWord: "Add a gas", make: { var g = GasUse(); g.role = "back gas"; return g }) { $g in
                    VStack(alignment: .leading, spacing: 4) {
                        TextRow("Used as", text: $g.role, prompt: "back gas, stage, deco")
                        FieldGrid {
                            IntRow("Oxygen", value: $g.o2, unit: "%"); IntRow("Helium", value: $g.he, unit: "%")
                            NumberRow("Cylinder", value: $g.litres, unit: "L"); NumberRow("Filled to", value: $g.startBar, unit: "bar")
                        }
                    }
                }
            }
            Card {
                Heading("Stops", symbol: "stairs")
                KitEditableList(items: $d.stops, addWord: "Add a stop", make: { Stop() }) { $s in
                    FieldGrid { NumberRow("Depth", value: $s.depth, unit: "m"); NumberRow("Time", value: $s.minutes, unit: "min"); TextRow("Gas", text: $s.gas) }
                }
            }
            Card { NoteRow("Notes", text: $d.notes, minHeight: 60) }
        }
        .onAppear { guard !loaded else { return }; loaded = true; d = store.data.events.first { $0.id == planID }?.divePlan ?? DivePlan() }
    }
    private func save() { if var p = store.data.events.first(where: { $0.id == planID }) { p.divePlan = d; store.put(p, in: \.events) } }
}

struct KitGasEditor: View {
    @EnvironmentObject var store: Store
    let planID: String
    @State private var air = 0.0
    @State private var text = ""
    @State private var loaded = false
    var body: some View {
        let p = store.data.events.first { $0.id == planID }
        let diver = p?.diverIDs.first ?? store.me?.id ?? ""
        let dives = p.flatMap { KitRules.airUse(plan: { var q = $0; q.airUse = 0; return q }($0), data: store.data, diverID: diver) }
        FormSheet(title: "Gas plan", onSave: save) {
            Card {
                Heading("Gas plan", symbol: "gauge.with.needle")
                NumberRow("Air use at the surface", value: $air, unit: "L/min")
                if let dives { Text("Empty = the average from your own dives: \(Num.text(dives.value)) L/min (calculated).").font(.footnote).foregroundStyle(Look.quiet) }
                else { Text("Type your air use to have the gas worked out.").font(.footnote).foregroundStyle(Look.quiet) }
                NoteRow("Your gas plan, in your own words", text: $text, minHeight: 100)
                if let p, let a = KitRules.airUse(plan: { var q = p; q.airUse = air; return q }(), data: store.data, diverID: diver) {
                    let need = KitRules.gasNeed(maxDepth: p.divePlan.maxDepth, bottomMinutes: p.divePlan.bottomMinutes, stops: p.divePlan.stops, air: a.value)
                    if need.total > 0 {
                        Button("Write the calculation into the note") {
                            let line = "Gas needed about \(Num.grouped(Int(need.total.rounded()))) L at \(Num.text(a.value)) L/min (calculated)."
                            text = text.isEmpty ? line : text + "\n" + line
                        }.buttonStyle(SmallButtonStyle())
                    }
                }
            }
        }
        .onAppear { guard !loaded else { return }; loaded = true; air = p?.airUse ?? 0; text = p?.gasPlan ?? "" }
    }
    private func save() { if var p = store.data.events.first(where: { $0.id == planID }) { p.airUse = air; p.gasPlan = text; store.put(p, in: \.events) } }
}

struct KitScheduleEditor: View {
    @EnvironmentObject var store: Store
    let planID: String
    @State private var rows: [ScheduleRow] = []
    @State private var loaded = false
    var body: some View {
        FormSheet(title: "Schedule", onSave: { if var p = store.data.events.first(where: { $0.id == planID }) { p.schedule = rows; store.put(p, in: \.events) } }) {
            Card {
                Heading("Schedule", symbol: "clock")
                KitEditableList(items: $rows, addWord: "Add a time", make: { var r = ScheduleRow(); r.time = "09:00"; return r }) { $r in
                    VStack(alignment: .leading, spacing: 4) { TimeRow("Time", time: $r.time); TextRow("What", text: $r.what) }
                }
            }
        }
        .onAppear { guard !loaded else { return }; loaded = true; rows = store.data.events.first { $0.id == planID }?.schedule ?? [] }
    }
}

/// The fields of ONE checklist: its name, the days before, and its items (arranged by drag and drop).
struct KitChecklistFields: View {
    @Binding var list: Checklist
    var showDays = true
    var body: some View {
        TextRow("Name", text: $list.title)
        if showDays && KitRules.role(of: list) == .before {
            IntRow("Days before the dive day", value: $list.daysBefore, unit: "days")
            Text("0 = at the site, 1 = the evening before.").font(.footnote).foregroundStyle(Look.quiet)
        }
        KitEditableList(items: $list.items, addWord: "Add an item", make: { ChecklistItem("") }) { $item in TextRow("Item", text: $item.text, prompt: "What to check") }
    }
}

struct KitChecklistEditor: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let planID: String
    let listID: String
    @State private var c = Checklist()
    @State private var loaded = false
    var body: some View {
        FormSheet(title: "Checklist", onSave: save) {
            Card { KitHeading(title: "Checklist", symbol: "checklist", tint: KitLook.list(c).tint); KitChecklistFields(list: $c) }
            Button { remove() } label: { Label("Remove this list", systemImage: "minus.circle") }.buttonStyle(SmallButtonStyle())
        }
        .onAppear { guard !loaded else { return }; loaded = true; c = store.data.events.first { $0.id == planID }?.checklists.first { $0.id == listID } ?? Checklist() }
    }
    private func save() {
        guard var p = store.data.events.first(where: { $0.id == planID }), let i = p.checklists.firstIndex(where: { $0.id == listID }) else { return }
        p.checklists[i] = c; store.put(p, in: \.events)
    }
    private func remove() {
        guard var p = store.data.events.first(where: { $0.id == planID }) else { return }
        let before = p
        p.checklists.removeAll { $0.id == listID }
        store.put(p, in: \.events); store.kitUndo(before, in: \.events, word: "List"); dismiss()
    }
}

// MARK: - Checklist templates

struct KitTemplatesPage: View {
    @EnvironmentObject var store: Store
    @State private var editing: KitTemplateTarget?
    var body: some View {
        let templates = store.data.live(store.data.templates).sorted { ($0.order, $0.name) < ($1.order, $1.name) }
        Page {
            Button { editing = KitTemplateTarget(templateID: nil) } label: { Label("Add a template", systemImage: "plus") }
                .buttonStyle(MainButtonStyle()).accessibilityIdentifier("templates.add")
            if templates.isEmpty { EmptyInvite(symbol: "doc.on.doc", title: "A template is a starting set of lists for a dive day. Make one and every new plan can start from it.") }
            ForEach(templates) { t in
                Card {
                    let free = t.section == "freediving"
                    Button { editing = KitTemplateTarget(templateID: t.id) } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 8) {
                                IconBadge(symbol: free ? "lungs.fill" : "water.waves", tint: free ? .pink : .royal, size: 38)
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(t.name.isEmpty ? "Template" : t.name).font(.headline)
                                    Text(free ? "Freediving" : "Scuba").font(.subheadline.weight(.medium)).foregroundStyle((free ? Tint.pink : Tint.royal).color)
                                }
                                Spacer(minLength: 4)
                                KitChevron()
                            }
                            FactGrid {
                                Fact("Lists", Num.grouped(t.checklists.count))
                                Fact("Checklist items", Num.grouped(t.checklists.reduce(0) { $0 + $1.items.count }))
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    .accessibilityIdentifier("templates.row.\(t.id)")
                }
            }
        }
        .navigationTitle("Checklist templates")
        .sheet(item: $editing) { KitTemplateEditor(templateID: $0.templateID) }
    }
}
struct KitTemplateTarget: Identifiable { let id = UUID(); let templateID: String? }

struct KitTemplateEditor: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let templateID: String?
    @State private var t = ChecklistTemplate()
    @State private var loaded = false
    var body: some View {
        FormSheet(title: templateID == nil ? "Add a template" : "Change the template", canSave: !t.name.trimmingCharacters(in: .whitespaces).isEmpty, onSave: { store.put(t, in: \.templates) }) {
            Card {
                Heading("Template", symbol: "doc.on.doc")
                FieldGrid {
                    TextRow("Name", text: $t.name, prompt: "Technical dive day")
                    ChoiceRow("For", selection: $t.section, options: [("scuba", "Scuba"), ("freediving", "Freediving")], none: nil)
                }
            }
            Card {
                Heading("Lists", symbol: "checklist")
                KitEditableList(items: $t.checklists, addWord: "Add a list", make: { var c = Checklist(); c.title = "New list"; return c }) { $c in
                    VStack(alignment: .leading, spacing: 4) { KitChecklistFields(list: $c) }
                }
            }
            Card {
                Heading("Schedule", symbol: "clock")
                KitEditableList(items: $t.schedule, addWord: "Add a time", make: { var r = ScheduleRow(); r.time = "09:00"; return r }) { $r in
                    VStack(alignment: .leading, spacing: 4) { TimeRow("Time", time: $r.time); TextRow("What", text: $r.what) }
                }
            }
            if templateID != nil { Button { remove() } label: { Label("Remove this template", systemImage: "minus.circle") }.buttonStyle(SmallButtonStyle()) }
        }
        .onAppear {
            guard !loaded else { return }; loaded = true
            if let id = templateID, let have = store.data.templates.first(where: { $0.id == id }) { t = have } else { t.section = "scuba"; t.order = store.data.templates.count }
        }
    }
    private func remove() { store.remove(t.id, in: \.templates, undoWord: "Template"); dismiss() }
}
