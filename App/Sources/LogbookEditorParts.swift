import SwiftUI
import DiveCore

// The pieces the dive editor is made of. Most-used fields come first (number, depth, time, gas); the rest follow.

/// A whole number typed on a number pad (the dive number as written).
struct LogbookNumberField: View {
    let name: String
    @Binding var text: String
    var body: some View {
        FieldBox(name: name) {
            TextField("", text: $text)
                .textFieldStyle(.plain)
                .multilineTextAlignment(.leading)
                #if os(iOS)
                .keyboardType(.numberPad)
                #endif
                .padding(.horizontal, 8).frame(minHeight: 36)
                .background(Look.field, in: RoundedRectangle(cornerRadius: 8))
        }
    }
}

/// A small line with the app's own working-out and its mark.
struct LogbookCalcLine: View {
    let name: String
    let value: String
    var body: some View {
        HStack(spacing: 6) { Fact(name, value); CalculatedMark() }
    }
}

/// One cylinder or gas: a quick pick of the mix, then the figures. Worked-out values show live under it.
struct LogbookGasRow: View {
    @Binding var gas: GasUse
    let maxDepth: Double
    let onRemove: () -> Void
    private let roles: [(value: String, title: String)] = [("back gas", "Back gas"), ("stage", "Stage"), ("deco", "Deco gas"), ("bailout", "Bailout"), ("travel", "Travel gas")]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Menu {
                    ForEach(LogbookRules.mixes, id: \.name) { m in Button(m.name) { gas.o2 = m.o2; gas.he = m.he } }
                } label: {
                    HStack(spacing: 4) { Text(Calc.mixName(o2: gas.o2, he: gas.he)).font(.subheadline.weight(.semibold)); Image(systemName: "chevron.up.chevron.down").font(.footnote).foregroundStyle(Look.quiet) }
                        .padding(.horizontal, 10).frame(minHeight: 36).background(Look.field, in: RoundedRectangle(cornerRadius: 8)).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                #if os(macOS)
                .menuStyle(.borderlessButton).fixedSize()
                #endif
                .accessibilityLabel("Pick the mix")
                ChoiceRow("", selection: $gas.role, options: roles, none: "Role not said")
                Button("Remove", action: onRemove).buttonStyle(SmallButtonStyle())
            }
            HStack(spacing: 8) {
                IntRow("Oxygen", value: $gas.o2, unit: "%")
                IntRow("Helium", value: $gas.he, unit: "%")
                NumberRow("Cylinder", value: $gas.litres, unit: "l")
            }
            HStack(spacing: 8) {
                NumberRow("Start", value: $gas.startBar, unit: "bar")
                NumberRow("End", value: $gas.endBar, unit: "bar")
            }
            if let mod = Calc.mod(o2: gas.o2) { LogbookCalcLine(name: "Deepest for 1.4 bar oxygen (MOD)", value: Num.text(mod) + " m") }
            if maxDepth > 0 {
                LogbookCalcLine(name: "Oxygen pressure at max depth", value: String(format: "%.2f bar", Calc.pO2(o2: gas.o2, depth: maxDepth)))
                if gas.he > 0 { LogbookCalcLine(name: "Narcotic depth (END)", value: Num.text(Calc.end(he: gas.he, depth: maxDepth).rounded()) + " m") }
            }
        }
        .padding(8)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Look.line, lineWidth: 1))
    }
}

/// One diver's own part of the dive.
struct LogbookPartEditor: View {
    @EnvironmentObject var store: Store
    @Binding var part: DiverPart
    let heading: String
    let panels: Set<Panel>
    /// Opens the drawing page for this diver's signature.
    let sign: () -> Void

    var body: some View {
        Card {
            Heading(heading, symbol: "person")
            HStack(spacing: 8) {
                LogbookNumberField(name: "Dive number", text: $part.number).accessibilityIdentifier("editor.number")
                NumberRow("Max depth", value: $part.maxDepth, unit: "m").accessibilityIdentifier("editor.depth")
                NumberRow("Dive time", value: $part.minutes, unit: "min").accessibilityIdentifier("editor.minutes")
            }
            Text("Gas").font(.subheadline.weight(.semibold)).padding(.top, 4)
            ForEach($part.gases) { $g in
                LogbookGasRow(gas: $g, maxDepth: part.maxDepth) { part.gases.removeAll { $0.id == g.id } }
            }
            Button { addGas() } label: { Label("Add a gas", systemImage: "plus") }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("editor.addGas")
            HStack(spacing: 8) {
                NumberRow("Average depth", value: $part.avgDepth, unit: "m")
                NumberRow("Weights", value: $part.weightKg, unit: "kg")
            }
            suitRow
            airUse
            if panels.contains(.deco) { stops }
            if panels.contains(.pulse) { pulse }
            if panels.contains(.equipment) { equipment }
            NoteRow("Own notes", text: $part.notes, minHeight: 60)
            if panels.contains(.nearMiss) { nearMiss }
            if panels.contains(.symptoms) { symptoms }
            if panels.contains(.signatures) { signature }
        }
    }

    private func addGas() {
        var g = GasUse()
        g.role = part.gases.isEmpty ? "back gas" : "stage"
        if let last = part.gases.last { g.litres = last.litres }
        part.gases.append(g)
    }

    @ViewBuilder private var suitRow: some View {
        let suits = LogbookRules.suits(in: store.data)
        if suits.isEmpty {
            TextRow("Suit", text: $part.suit)
        } else {
            ChoiceRow("Suit", selection: $part.suit, options: suits.map { ($0, $0) }, none: "Not said")
        }
    }

    // MARK: Calculated, and changeable by hand

    @ViewBuilder private var airUse: some View {
        VStack(alignment: .leading, spacing: 4) {
            NumberRow("Air use (SAC), typed", value: $part.sacTyped, unit: "l/min")
            if part.sacTyped == 0 {
                if let sac = Calc.sac(part) { LogbookCalcLine(name: "Air use", value: Num.text(sac.rounded(toPlaces: 1)) + " l/min") }
                else { Text("Fill in time, depth and pressures and the air use is worked out here.").font(.footnote).foregroundStyle(Look.quiet) }
            } else {
                Text("Your typed value is used. Empty the box to use the calculated one.").font(.footnote).foregroundStyle(Look.quiet)
            }
            if let otu = Calc.otu(part), otu > 0 { LogbookCalcLine(name: "Oxygen units (OTU)", value: Num.text(otu.rounded())) }
        }
    }

    // MARK: Panels

    private var stops: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Stops made").font(.subheadline.weight(.semibold))
            ForEach($part.stops) { $s in
                HStack(spacing: 8) {
                    NumberRow("Depth", value: $s.depth, unit: "m")
                    NumberRow("Time", value: $s.minutes, unit: "min")
                    TextRow("Gas", text: $s.gas)
                    Button("Remove") { part.stops.removeAll { $0.id == s.id } }.buttonStyle(SmallButtonStyle())
                }
            }
            Button { part.stops.append(Stop()) } label: { Label("Add a stop", systemImage: "plus") }.buttonStyle(SmallButtonStyle())
        }
    }

    private var pulse: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Pulse and oxygen in the blood").font(.subheadline.weight(.semibold))
            HStack(spacing: 8) {
                IntRow("Pulse before", value: $part.pulseBefore)
                IntRow("Pulse after", value: $part.pulseAfter)
            }
            HStack(spacing: 8) {
                IntRow("Oxygen before", value: $part.oxygenBefore, unit: "%")
                IntRow("Oxygen after", value: $part.oxygenAfter, unit: "%")
            }
        }
    }

    private var equipment: some View {
        let items = store.data.live(store.data.gear).filter { !$0.retired && ($0.ownerID == part.diverID || $0.ownerID.isEmpty) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        return FieldBox(name: "Equipment used") {
            Flow {
                ForEach(items) { g in
                    Chip(title: g.name, symbol: GearKind(rawValue: g.kind)?.symbol, on: part.equipmentIDs.contains(g.id)) {
                        if let i = part.equipmentIDs.firstIndex(of: g.id) { part.equipmentIDs.remove(at: i) } else { part.equipmentIDs.append(g.id) }
                    }
                }
                if items.isEmpty { Text("Add equipment in the Equipment part first.").font(.footnote).foregroundStyle(Look.quiet) }
            }
        }
    }

    private var nearMiss: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack { Text("Near miss").font(.subheadline.weight(.semibold)); PrivateMark() }
            Text("Press what it was now. Write the rest later.").font(.footnote).foregroundStyle(Look.quiet)
            Flow {
                ForEach(LogbookRules.nearMissKinds, id: \.value) { k in
                    Chip(title: k.title, on: part.nearMiss.kinds.contains(k.value)) {
                        if let i = part.nearMiss.kinds.firstIndex(of: k.value) { part.nearMiss.kinds.remove(at: i) } else { part.nearMiss.kinds.append(k.value) }
                    }
                }
            }
            NoteRow("What happened", text: $part.nearMiss.what, minHeight: 50)
            NoteRow("What I learned", text: $part.nearMiss.learned, minHeight: 50)
            ToggleRow("I have finished writing this", isOn: $part.nearMiss.finished)
        }
    }

    private var symptoms: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack { Text("Unwell after the dive").font(.subheadline.weight(.semibold)); PrivateMark() }
            NoteRow("What I felt", text: $part.symptoms.what, minHeight: 50)
            NumberRow("Started after surfacing", value: $part.symptoms.afterMinutes, unit: "min")
            TextRow("What was done", text: $part.symptoms.action)
            DayRow("Follow up on", day: $part.symptoms.followUpDay)
            Text("The emergency card is in Medical and emergency, and one tap away on the dive page.").font(.footnote).foregroundStyle(Look.quiet)
        }
    }

    private var signature: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Signature").font(.subheadline.weight(.semibold))
            HStack(spacing: 8) {
                if !part.signatureFileID.isEmpty { FileThumb(id: part.signatureFileID, side: 72) }
                Button { sign() } label: { Label(part.signatureFileID.isEmpty ? "Sign on the screen" : "Sign again", systemImage: "signature") }.buttonStyle(SmallButtonStyle())
                if !part.signatureFileID.isEmpty { Button("Remove") { part.signatureFileID = "" }.buttonStyle(SmallButtonStyle()) }
            }
        }
    }
}

extension Double {
    func rounded(toPlaces p: Int) -> Double { let m = pow(10.0, Double(p)); return (self * m).rounded() / m }
}

/// Sea life: the kinds picked from the life list, or a new kind added by name.
struct LogbookSeaLifeEditor: View {
    @EnvironmentObject var store: Store
    @Binding var ids: [String]
    @State private var newName = ""

    var body: some View {
        let all = store.data.live(store.data.species).sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        VStack(alignment: .leading, spacing: 6) {
            Flow {
                ForEach(ids, id: \.self) { id in
                    if let s = store.data.speciesItem(id) { Chip(title: s.name, on: true) { ids.removeAll { $0 == id } } }
                }
            }
            if ids.isEmpty { Text("Nothing seen yet.").font(.footnote).foregroundStyle(Look.quiet) }
            let rest = all.filter { !ids.contains($0.id) }
            if !rest.isEmpty {
                Menu {
                    ForEach(rest) { s in Button(s.name) { ids.append(s.id) } }
                } label: {
                    Label("Pick from the life list", systemImage: "list.bullet").font(.subheadline).foregroundStyle(Look.text)
                        .padding(.horizontal, 10).frame(minHeight: 36).background(Look.field, in: RoundedRectangle(cornerRadius: 8)).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                #if os(macOS)
                .menuStyle(.borderlessButton).fixedSize()
                #endif
            }
            HStack(spacing: 8) {
                TextRow("A new kind", text: $newName, prompt: "Name, e.g. Green turtle")
                Button("Add") { add() }.buttonStyle(SmallButtonStyle()).disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty).padding(.top, 14)
            }
        }
    }

    private func add() {
        let name = newName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        if let have = store.data.live(store.data.species).first(where: { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }) {
            if !ids.contains(have.id) { ids.append(have.id) }
        } else {
            var s = Species(); s.name = name
            store.put(s, in: \.species)
            ids.append(s.id)
        }
        newName = ""
    }
}
