import SwiftUI
import DiveCore

// MARK: - The list of equipment

struct KitEquipmentList: View {
    @EnvironmentObject var store: Store
    @State private var adding = false
    var body: some View {
        let use = Numbers.gearUse(store.data)
        let groups = KitRules.gearGroups(store.data.live(store.data.gear))
        Page {
            KitTop(button: "Add equipment", id: "equipment.add") { adding = true }
            if groups.isEmpty {
                EmptyInvite(symbol: "gauge.open.with.lines.needle.33percent", title: "Add your first piece of equipment, and the app keeps its service days and counts its dives.", button: "Add equipment") { adding = true }
            }
            ForEach(groups, id: \.title) { g in
                let kind = g.retired ? nil : GearKind.allCases.first { $0.title == g.title }
                Card {
                    if let kind {
                        KitHeading(title: g.title, symbol: KitLook.gear(kind.rawValue).symbol, tint: KitLook.gear(kind.rawValue).tint)
                    } else {
                        KitHeading(title: g.title, symbol: "archivebox", tint: .paper)
                    }
                    ForEach(g.items) { item in
                        NavigationLink(value: Route.gear(item.id)) { row(item, use: use[item.id]) }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("equipment.row.\(item.id)")
                    }
                }
            }
        }
        .sheet(isPresented: $adding) { KitGearEditor(gearID: nil) }
    }

    private func row(_ g: Gear, use: (dives: Int, minutes: Double)?) -> some View {
        let next = g.retired ? nil : KitRules.nextGearDay(g)
        let overdue = next.map { $0.day < Day.today } ?? false
        let owner = store.name(of: g.ownerID)
        let words = KitRules.useWords(dives: use?.dives ?? 0, minutes: use?.minutes ?? 0)
        let look = KitLook.gear(g.kind)
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 8) {
                IconBadge(symbol: look.symbol, tint: look.tint, size: 38)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 6) {
                        Text(g.name.isEmpty ? "Unnamed" : g.name).font(.headline)
                        if !owner.isEmpty { Text("· \(owner)").font(.subheadline).foregroundStyle(Look.quiet) }
                    }
                    Text(words).font(.subheadline).foregroundStyle(Look.quiet)
                }
                Spacer(minLength: 4)
                KitChevron()
            }
            if let next {
                HStack(spacing: 8) {
                    Fact(next.what, "\(Day.shown(next.day)), \(KitRules.inWords(next.day))")
                    if overdue { OverdueMark() }
                }
            }
        }
        .kitRow()
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(g.name), \(owner), \(words)" + (next.map { ", \($0.what) \(Day.shown($0.day))" + (overdue ? ", overdue" : "") } ?? ""))
    }
}

// MARK: - One piece of equipment

struct KitGearPage: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let gearID: String
    @State private var changing = false
    @State private var noteEditor: KitServiceTarget?
    var body: some View {
        if let g = store.data.gearItem(gearID) { page(g) } else {
            Page { EmptyInvite(symbol: "gauge.open.with.lines.needle.33percent", title: "This equipment is no longer in the list.") }
        }
    }

    private func page(_ g: Gear) -> some View {
        let use = Numbers.gearUse(store.data)[g.id]
        let look = KitLook.gear(g.kind)
        let owner = store.name(of: g.ownerID)
        return Page {
            Card {
                HStack(alignment: .center, spacing: 8) {
                    if let first = g.fileIDs.first { FileThumb(id: first, side: 72) } else { IconBadge(symbol: look.symbol, tint: look.tint, size: 56) }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(g.name.isEmpty ? "Unnamed" : g.name).font(.title3.weight(.semibold))
                        Text((GearKind(rawValue: g.kind)?.title ?? "Equipment") + (owner.isEmpty ? "" : " · " + owner)).font(.subheadline.weight(.medium)).foregroundStyle(look.tint.color)
                        if g.retired { Label("Retired", systemImage: "archivebox.fill").font(.footnote.weight(.semibold)).foregroundStyle(Tint.paper.color) }
                    }
                }
                FactGrid {
                    if !g.brand.isEmpty { Fact("Maker", g.brand) }
                    if !g.model.isEmpty { Fact("Model", g.model) }
                    if !g.serial.isEmpty { Fact("Serial number", g.serial) }
                    if !g.boughtDay.isEmpty { Fact("Bought", Day.shown(g.boughtDay)) }
                }
                if !g.note.isEmpty { Text(g.note).font(.subheadline) }
                if g.fileIDs.count > 1 { FileStrip(title: "Photos and papers", ids: .constant(Array(g.fileIDs.dropFirst())), editable: false) }
            }
            Card {
                Heading("Used", symbol: "water.waves")
                FactGrid {
                    Fact("Dives", Num.grouped(use?.dives ?? 0))
                    Fact("Hours in the water", Num.text((use?.minutes ?? 0) / 60))
                }
            }
            if g.serviceEveryMonths > 0 || g.visualEveryMonths > 0 || g.hydroEveryMonths > 0 { planCard(g) }
            notesCard(g)
            // Three buttons of one height and one width.
            HStack(spacing: 8) {
                Button { changing = true } label: { Label("Change", systemImage: "pencil").lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity, minHeight: 44) }
                    .buttonStyle(MainButtonStyle()).accessibilityIdentifier("gear.change")
                Button { retire(g) } label: { Label(g.retired ? "Put back" : "Retire", systemImage: g.retired ? "arrow.uturn.backward" : "archivebox").lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity, minHeight: 44) }
                    .buttonStyle(SmallButtonStyle())
                Button { remove(g) } label: { Label("Remove", systemImage: "minus.circle").lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity, minHeight: 44) }
                    .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("gear.remove")
            }
        }
        .navigationTitle(g.name)
        .sheet(isPresented: $changing) { KitGearEditor(gearID: g.id) }
        .sheet(item: $noteEditor) { t in KitServiceEditor(gearID: g.id, noteID: t.noteID) }
    }

    private func planCard(_ g: Gear) -> some View {
        Card {
            HStack { Heading("Next days", symbol: "calendar"); Spacer(); CalculatedMark() }
            FactGrid(minimum: 220) {
                ForEach([("service", "Service", g.serviceEveryMonths), ("visual test", "Visual test", g.visualEveryMonths), ("hydro test", "Pressure test", g.hydroEveryMonths)], id: \.0) { what, word, months in
                    if months > 0 {
                        let day = DueRules.nextDay(g, what: what, everyMonths: months)
                        HStack(spacing: 6) {
                            Fact(word, day.isEmpty ? "Every \(months) months, add a first one below" : "\(Day.shown(day)), \(KitRules.inWords(day)) · every \(months) months")
                            if !day.isEmpty && day < Day.today { OverdueMark() }
                        }
                    }
                }
            }
            Text("Worked out from the last note of each kind (or the day it was bought).").font(.footnote).foregroundStyle(Look.quiet)
        }
    }

    private func notesCard(_ g: Gear) -> some View {
        let notes = g.service.sorted { ($0.day, $0.id) > ($1.day, $1.id) }
        return Card {
            HStack {
                Heading("Service and tests", symbol: "wrench.and.screwdriver")
                Spacer()
                Button { noteEditor = KitServiceTarget(noteID: nil) } label: { Label("Add a note", systemImage: "plus") }
                    .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("gear.addNote")
            }
            if notes.isEmpty { Text("No service or test written down yet.").font(.subheadline).foregroundStyle(Look.quiet) }
            ForEach(notes) { n in
                let look = KitLook.service(n.what)
                Button { noteEditor = KitServiceTarget(noteID: n.id) } label: {
                    HStack(alignment: .top, spacing: 8) {
                        IconBadge(symbol: look.symbol, tint: look.tint, size: 38)
                        VStack(alignment: .leading, spacing: 1) {
                            HStack(spacing: 6) {
                                Text(Day.shown(n.day)).font(.subheadline.weight(.semibold))
                                Text(n.what.isEmpty ? "Note" : n.what.prefix(1).uppercased() + n.what.dropFirst()).font(.subheadline.weight(.medium)).foregroundStyle(look.tint.color)
                            }
                            if !n.by.isEmpty || n.cost > 0 {
                                Text([n.by.isEmpty ? "" : "by \(n.by)", n.cost > 0 ? "\(Num.grouped(Int(n.cost.rounded()))) cost" : ""].filter { !$0.isEmpty }.joined(separator: " · ")).font(.footnote).foregroundStyle(Look.quiet)
                            }
                            if !n.note.isEmpty { Text(n.note).font(.footnote).foregroundStyle(Look.quiet) }
                            if !n.fileIDs.isEmpty { HStack(spacing: 4) { ForEach(n.fileIDs, id: \.self) { FileThumb(id: $0, side: 40) } } }
                        }
                        Spacer(minLength: 0)
                    }
                    .kitRow().contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the note to change it")
            }
            if !notes.isEmpty { Text("Tap a note to change or remove it.").font(.footnote).foregroundStyle(Look.quiet) }
        }
    }

    private func retire(_ g: Gear) {
        var n = g; n.retired.toggle()
        store.put(n, in: \.gear, action: n.retired ? "retired" : "put back in use")
    }
    private func remove(_ g: Gear) {
        store.remove(g.id, in: \.gear, undoWord: "Equipment")
        dismiss()
    }
}

struct KitServiceTarget: Identifiable { let id = UUID(); let noteID: String? }

// MARK: - Editors

struct KitGearEditor: View {
    @EnvironmentObject var store: Store
    let gearID: String?
    @State private var g = Gear()
    @State private var loaded = false
    var body: some View {
        FormSheet(title: gearID == nil ? "Add equipment" : "Change equipment", canSave: !g.name.trimmingCharacters(in: .whitespaces).isEmpty, onSave: { store.put(g, in: \.gear) }) {
            Card {
                Heading("Equipment", symbol: "gauge.open.with.lines.needle.33percent")
                TextRow("Name", text: $g.name, prompt: "Regulator set 1").accessibilityIdentifier("gearEditor.name")
                FieldGrid {
                    ChoiceRow("Kind", selection: $g.kind, options: GearKind.allCases.map { ($0.rawValue, $0.title) }, none: nil)
                    ChoiceRow("Whose", selection: $g.ownerID, options: store.data.liveDivers.map { ($0.id, $0.name) }, none: "Nobody in particular")
                    TextRow("Maker", text: $g.brand)
                    TextRow("Model", text: $g.model)
                    TextRow("Serial number", text: $g.serial)
                }
                DayRow("Bought", day: $g.boughtDay, allowPartial: true)
            }
            Card {
                Heading("Service and tests", symbol: "calendar")
                FieldGrid {
                    IntRow("Service every", value: $g.serviceEveryMonths, unit: "months")
                    if g.kind == GearKind.cylinder.rawValue {
                        IntRow("Visual test every", value: $g.visualEveryMonths, unit: "months")
                        IntRow("Pressure test every", value: $g.hydroEveryMonths, unit: "months")
                    }
                }
                Text("Empty = no plan. The next day is worked out from your last service or test note.").font(.footnote).foregroundStyle(Look.quiet)
            }
            Card {
                Heading("Photos and papers", symbol: "photo")
                FileStrip(title: "The first picture is the photo", ids: $g.fileIDs, kind: "photo")
                NoteRow("Notes", text: $g.note)
            }
        }
        .onAppear {
            guard !loaded else { return }; loaded = true
            if let id = gearID, let have = store.data.gearItem(id) { g = have } else { g.ownerID = store.me?.id ?? "" ; g.kind = GearKind.regulator.rawValue }
        }
    }
}

/// One dated service or test note of a piece of equipment: day, what, who, cost and the paper as a file.
struct KitServiceEditor: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let gearID: String
    let noteID: String?
    @State private var n = ServiceNote()
    @State private var loaded = false
    static let kinds: [(value: String, title: String)] = [("service", "Service"), ("visual test", "Visual test"), ("hydro test", "Pressure (hydro) test"), ("repair", "Repair"), ("battery", "Battery")]
    var body: some View {
        FormSheet(title: noteID == nil ? "Add a note" : "Change the note", onSave: save) {
            Card {
                Heading("Service", symbol: "wrench.and.screwdriver")
                FieldGrid {
                    ChoiceRow("What", selection: $n.what, options: Self.kinds, none: nil)
                    NumberRow("Cost", value: $n.cost)
                }
                DayRow("Day", day: $n.day)
                TextRow("Done by", text: $n.by, prompt: "Workshop or person")
                NoteRow("Note", text: $n.note, minHeight: 60)
                FileStrip(title: "Paper (invoice, certificate)", ids: $n.fileIDs, kind: "pdf", day: n.day)
            }
            if noteID != nil {
                Button { remove() } label: { Label("Remove this note", systemImage: "minus.circle") }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("service.remove")
            }
        }
        .onAppear {
            guard !loaded else { return }; loaded = true
            if let id = noteID, let have = store.data.gearItem(gearID)?.service.first(where: { $0.id == id }) { n = have }
            else { n.day = Day.today; n.what = "service" }
        }
    }
    private func save() {
        guard var g = store.data.gearItem(gearID) else { return }
        if let i = g.service.firstIndex(where: { $0.id == n.id }) { g.service[i] = n } else { g.service.append(n) }
        store.put(g, in: \.gear)
    }
    private func remove() {
        guard var g = store.data.gearItem(gearID) else { return }
        let before = g
        g.service.removeAll { $0.id == n.id }
        store.put(g, in: \.gear)
        store.kitUndo(before, in: \.gear, word: "Note")
        dismiss()
    }
}
