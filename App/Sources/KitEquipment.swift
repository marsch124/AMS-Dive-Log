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
            KitTop(title: "Equipment", symbol: Part.equipment.symbol, button: "Add equipment", id: "equipment.add") { adding = true }
            if groups.isEmpty {
                EmptyInvite(symbol: "wrench.and.screwdriver", title: "Add your first piece of equipment, and the app keeps its service days and counts its dives.", button: "Add equipment") { adding = true }
            }
            ForEach(groups, id: \.title) { g in
                Card {
                    Heading(g.title, symbol: g.symbol)
                    ForEach(g.items) { item in
                        NavigationLink(value: Route.gear(item.id)) { row(item, use: use[item.id]) }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("equipment.row.\(item.id)")
                        if item.id != g.items.last?.id { Divider().overlay(Look.line) }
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
        return HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(g.name.isEmpty ? "Unnamed" : g.name).font(.headline)
                    if !owner.isEmpty { Text("· \(owner)").font(.subheadline).foregroundStyle(Look.quiet) }
                }
                Text(words).font(.subheadline).foregroundStyle(Look.quiet)
                if let next {
                    HStack(spacing: 6) {
                        Text("\(next.what) \(Day.shown(next.day)), \(KitRules.inWords(next.day))").font(.footnote)
                        if overdue { OverdueMark() }
                    }
                }
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Look.quiet)
        }
        .frame(minHeight: 44)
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
            Page { EmptyInvite(symbol: "wrench.and.screwdriver", title: "This equipment is no longer in the list.") }
        }
    }

    private func page(_ g: Gear) -> some View {
        let use = Numbers.gearUse(store.data)[g.id]
        return Page {
            Card {
                HStack(alignment: .top, spacing: 10) {
                    if let first = g.fileIDs.first { FileThumb(id: first, side: 96) }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(g.name.isEmpty ? "Unnamed" : g.name).font(.title3.weight(.semibold))
                        Text((GearKind(rawValue: g.kind)?.title ?? "Equipment") + (store.name(of: g.ownerID).isEmpty ? "" : " · " + store.name(of: g.ownerID))).font(.subheadline).foregroundStyle(Look.quiet)
                        if g.retired { Label("Retired", systemImage: "archivebox").font(.footnote).foregroundStyle(Look.quiet) }
                    }
                }
                if !g.brand.isEmpty { Fact("Maker", g.brand) }
                if !g.model.isEmpty { Fact("Model", g.model) }
                if !g.serial.isEmpty { Fact("Serial number", g.serial) }
                if !g.boughtDay.isEmpty { Fact("Bought", Day.shown(g.boughtDay)) }
                if !g.note.isEmpty { Text(g.note).font(.subheadline) }
                if g.fileIDs.count > 1 { FileStrip(title: "Photos and papers", ids: .constant(Array(g.fileIDs.dropFirst())), editable: false) }
            }
            Card {
                Heading("Used", symbol: "water.waves")
                Fact("Dives", Num.grouped(use?.dives ?? 0))
                Fact("Hours in the water", Num.text((use?.minutes ?? 0) / 60))
            }
            if g.serviceEveryMonths > 0 || g.visualEveryMonths > 0 || g.hydroEveryMonths > 0 { planCard(g) }
            notesCard(g)
            HStack(spacing: 8) {
                Button("Change") { changing = true }.buttonStyle(MainButtonStyle()).frame(minHeight: 44).accessibilityIdentifier("gear.change")
                Button { retire(g) } label: { Text(g.retired ? "Put back in use" : "Retire").frame(maxWidth: .infinity, minHeight: 44) }.buttonStyle(SmallButtonStyle())
                Button { remove(g) } label: { Text("Remove").frame(maxWidth: .infinity, minHeight: 44) }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("gear.remove")
            }
        }
        .navigationTitle(g.name)
        .sheet(isPresented: $changing) { KitGearEditor(gearID: g.id) }
        .sheet(item: $noteEditor) { t in KitServiceEditor(gearID: g.id, noteID: t.noteID) }
    }

    private func planCard(_ g: Gear) -> some View {
        Card {
            HStack { Heading("Next days", symbol: "calendar"); Spacer(); CalculatedMark() }
            ForEach([("service", "Service", g.serviceEveryMonths), ("visual test", "Visual test", g.visualEveryMonths), ("hydro test", "Pressure test", g.hydroEveryMonths)], id: \.0) { what, word, months in
                if months > 0 {
                    let day = DueRules.nextDay(g, what: what, everyMonths: months)
                    HStack(spacing: 6) {
                        Text("\(word) every \(months) months").foregroundStyle(Look.quiet)
                        if day.isEmpty { Text("add a first one below") } else {
                            Text("next \(Day.shown(day)), \(KitRules.inWords(day))")
                            if day < Day.today { OverdueMark() }
                        }
                    }.font(.subheadline)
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
                Button { noteEditor = KitServiceTarget(noteID: n.id) } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(Day.shown(n.day)).font(.subheadline.weight(.semibold))
                            Text(n.what.isEmpty ? "Note" : n.what.prefix(1).uppercased() + n.what.dropFirst()).font(.subheadline)
                            if !n.by.isEmpty { Text("by \(n.by)").font(.subheadline).foregroundStyle(Look.quiet) }
                            if n.cost > 0 { Text("\(Num.grouped(Int(n.cost.rounded()))) cost").font(.subheadline).foregroundStyle(Look.quiet) }
                        }
                        if !n.note.isEmpty { Text(n.note).font(.footnote).foregroundStyle(Look.quiet) }
                        if !n.fileIDs.isEmpty { HStack { ForEach(n.fileIDs, id: \.self) { FileThumb(id: $0, side: 40) } } }
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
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
                TextRow("Name", text: $g.name, prompt: "Regulator set 1").accessibilityIdentifier("gearEditor.name")
                ChoiceRow("Kind", selection: $g.kind, options: GearKind.allCases.map { ($0.rawValue, $0.title) }, none: nil)
                ChoiceRow("Whose", selection: $g.ownerID, options: store.data.liveDivers.map { ($0.id, $0.name) }, none: "Nobody in particular")
                TextRow("Maker", text: $g.brand)
                TextRow("Model", text: $g.model)
                TextRow("Serial number", text: $g.serial)
                DayRow("Bought", day: $g.boughtDay, allowPartial: true)
            }
            Card {
                Heading("Service and tests", symbol: "calendar")
                IntRow("Service every (empty = no plan)", value: $g.serviceEveryMonths, unit: "months")
                if g.kind == GearKind.cylinder.rawValue {
                    IntRow("Visual test every", value: $g.visualEveryMonths, unit: "months")
                    IntRow("Pressure (hydro) test every", value: $g.hydroEveryMonths, unit: "months")
                }
                Text("The next day is worked out from your last service or test note.").font(.footnote).foregroundStyle(Look.quiet)
            }
            Card {
                FileStrip(title: "Photo and papers (the first picture is the photo)", ids: $g.fileIDs, kind: "photo")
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
                DayRow("Day", day: $n.day)
                ChoiceRow("What", selection: $n.what, options: Self.kinds, none: nil)
                TextRow("Done by", text: $n.by, prompt: "Workshop or person")
                NumberRow("Cost", value: $n.cost)
                NoteRow("Note", text: $n.note, minHeight: 60)
                FileStrip(title: "Paper (invoice, certificate)", ids: $n.fileIDs, kind: "pdf", day: n.day)
            }
            if noteID != nil {
                Button("Remove this note") { remove() }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("service.remove")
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
