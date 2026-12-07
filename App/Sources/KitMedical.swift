import SwiftUI
import LocalAuthentication
import DiveCore

// MARK: - Medical and emergency

/// Two parts: the emergency card (always open, for a helper) and the private medical notes (locked).
struct KitMedicalScreen: View {
    @EnvironmentObject var store: Store
    @Environment(\.scenePhase) private var phase
    @State private var diverID = ""
    @State private var unlocked = false
    @State private var lockNote = ""
    @State private var editingCard = false
    @State private var noteEditor: KitMedicalTarget?

    private var diver: Diver? { store.data.diver(diverID) ?? store.me }
    var body: some View {
        Page {
            KitDiverChips(diverID: $diverID)
            if let d = diver { cardView(d); notesView(d) }
        }
        .onAppear {
            if diverID.isEmpty { diverID = store.me?.id ?? "" }
            if RunMode.isUITest { unlocked = true }
        }
        // It locks again as soon as the app is not in front.
        .onChange(of: phase) { _, p in if p != .active { unlocked = false } }
        .sheet(isPresented: $editingCard) { if let d = diver { KitEmergencyEditor(diverID: d.id) } }
        .sheet(item: $noteEditor) { KitMedicalEditor(diverID: diverID, noteID: $0.noteID) }
    }

    // The emergency card ------------------------------------------------------
    // A strong red-headed card: large icons per line, the phone numbers as big green buttons a helper can press.
    private func cardView(_ d: Diver) -> some View {
        let e = d.emergency
        let empty = e == EmergencyCard()
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "cross.case.fill").font(.title2)
                Text("Emergency card · \(d.firstName)").font(.headline)
                Spacer(minLength: 4)
                Button { editingCard = true } label: {
                    Label("Change", systemImage: "pencil").font(.subheadline.weight(.semibold)).foregroundStyle(Tint.red.color)
                        .padding(.horizontal, 8).frame(minHeight: 34)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 10)).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityIdentifier("medical.changeCard")
            }
            .foregroundStyle(Color.white)
            .padding(.horizontal, 8).padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Tint.red.color)
            .accessibilityElement(children: .contain)
            VStack(alignment: .leading, spacing: 4) {
                if empty {
                    Text("Write down who to call, the insurance and the doctor. It opens without unlocking, so a helper can read it.").font(.subheadline).foregroundStyle(Look.quiet)
                }
                ForEach(e.contacts) { c in
                    callRow(c.name, relation: c.relation, phone: c.phone, symbol: "person.fill", tint: .violet)
                }
                if !e.emergencyNumbers.isEmpty { Fact("Emergency numbers where I dive", e.emergencyNumbers) }
                if !e.doctor.isEmpty || !e.doctorPhone.isEmpty {
                    callRow(e.doctor.isEmpty ? "Doctor" : e.doctor, relation: "Doctor", phone: e.doctorPhone, symbol: "stethoscope", tint: .sky)
                }
                if !e.insurance.isEmpty || !e.insurancePhone.isEmpty {
                    callRow(e.insurance.isEmpty ? "Insurance" : e.insurance, relation: "Insurance", phone: e.insurancePhone, symbol: "shield.lefthalf.filled", tint: .green)
                }
                FactGrid(minimum: 150) {
                    if !e.insuranceNumber.isEmpty { Fact("Policy number", e.insuranceNumber) }
                    if !e.bloodType.isEmpty { Fact("Blood group", e.bloodType) }
                }
                FactGrid(minimum: 220) {
                    if !e.allergies.isEmpty { Fact("Allergies", e.allergies) }
                    if !e.medicines.isEmpty { Fact("Medicines", e.medicines) }
                    if !e.conditions.isEmpty { Fact("Health conditions", e.conditions) }
                    if !e.notes.isEmpty { Fact("Notes", e.notes) }
                }
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(CardPaint(tint: .red))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .accessibilityIdentifier("medical.card")
    }

    /// A line to call: a large badge, the name and who they are, and the number as a full-colour green button.
    @ViewBuilder private func callRow(_ name: String, relation: String, phone: String, symbol: String, tint: Tint) -> some View {
        HStack(spacing: 8) {
            IconBadge(symbol: symbol, tint: tint, size: 38)
            VStack(alignment: .leading, spacing: 0) {
                Text(name).font(.headline)
                if !relation.isEmpty && relation != name { Text(relation).font(.caption.weight(.medium)).foregroundStyle(tint.color) }
            }
            Spacer(minLength: 4)
            if !phone.isEmpty, let url = URL(string: "tel:" + phone.filter { $0.isNumber || $0 == "+" }) {
                Link(destination: url) {
                    Label(phone, systemImage: "phone.fill").font(.headline).foregroundStyle(Tint.green.ink)
                        .padding(.horizontal, 8).frame(minHeight: 40)
                        .background(Tint.green.color, in: RoundedRectangle(cornerRadius: 10))
                }
                .accessibilityLabel("Call \(name) on \(phone)")
            }
        }
        .kitRow()
    }

    // The private notes -------------------------------------------------------
    // ONE lock mark: the word "Private" with its lock. The heading carries the medical symbol, never a second padlock.
    @ViewBuilder private func notesView(_ d: Diver) -> some View {
        if !unlocked {
            Card {
                HStack { Heading("Medical notes · \(d.firstName)", symbol: "cross.case"); Spacer(); PrivateMark() }
                Text("Dive medicals, conditions, injuries and incidents. They open with Face ID, Touch ID or the device code, and lock again when you leave the app.").font(.subheadline).foregroundStyle(Look.quiet)
                if !lockNote.isEmpty { Text(lockNote).font(.footnote) }
                Button { Task { await unlock() } } label: { Label("Open the medical notes", systemImage: "key.fill") }
                    .buttonStyle(MainButtonStyle()).accessibilityIdentifier("medical.unlock")
            }
        } else {
            let notes = KitRules.medicalOrder(store.data.live(store.data.medical).filter { $0.diverID == d.id })
            Card {
                HStack {
                    Heading("Medical notes · \(d.firstName)", symbol: "cross.case")
                    Spacer(); PrivateMark()
                }
                if !lockNote.isEmpty { Text(lockNote).font(.footnote).foregroundStyle(Look.quiet) }
                Button { noteEditor = KitMedicalTarget(noteID: nil) } label: { Label("Add a medical note", systemImage: "plus") }
                    .buttonStyle(MainButtonStyle()).accessibilityIdentifier("medical.add")
                if notes.isEmpty { Text("No notes yet. Dive medicals, conditions, injuries and incidents go here, with their papers.").font(.subheadline).foregroundStyle(Look.quiet) }
                ForEach(notes) { n in
                    Button { noteEditor = KitMedicalTarget(noteID: n.id) } label: { noteRow(n) }.buttonStyle(.plain)
                        .accessibilityIdentifier("medical.note.\(n.id)")
                }
                if !notes.isEmpty { Text("Tap a note to change or remove it.").font(.footnote).foregroundStyle(Look.quiet) }
            }
            .accessibilityIdentifier("medical.notes")
        }
    }
    private func noteRow(_ n: MedicalNote) -> some View {
        let expired = Day.isValid(n.validUntil) && n.validUntil < Day.today
        let look = KitLook.medical(n.kind)
        return HStack(alignment: .top, spacing: 8) {
            IconBadge(symbol: look.symbol, tint: look.tint, size: 38)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text(KitRules.medicalKindWord(n.kind)).font(.subheadline.weight(.semibold)).foregroundStyle(look.tint.color)
                    if !n.day.isEmpty { Text(Day.shown(n.day)).font(.subheadline) }
                }
                if !n.title.isEmpty { Text(n.title).font(.headline) }
                if !n.doctor.isEmpty { Text(n.doctor).font(.subheadline).foregroundStyle(Look.quiet) }
                if Day.isValid(n.validUntil) {
                    HStack(spacing: 8) { Fact("Valid until", Day.shown(n.validUntil)); if expired { OverdueMark() } }
                }
                if !n.text.isEmpty { Text(n.text).font(.subheadline).foregroundStyle(Look.quiet) }
                if !n.fileIDs.isEmpty { HStack(spacing: 4) { ForEach(n.fileIDs, id: \.self) { FileThumb(id: $0, side: 40) } } }
            }
            Spacer(minLength: 0)
        }
        .kitRow().contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    /// Face ID / Touch ID / the device password. A device with no lock at all opens, and says so.
    private func unlock() async {
        let ctx = LAContext()
        var err: NSError?
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &err) else {
            lockNote = "This device has no code or Face ID set, so nothing locks these notes. Set a device code in Settings to protect them."
            unlocked = true
            return
        }
        do {
            if try await ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Open your private medical notes") { lockNote = ""; unlocked = true }
        } catch { lockNote = "The notes stay locked." }
    }
}
struct KitMedicalTarget: Identifiable { let id = UUID(); let noteID: String? }

// MARK: - Editors

struct KitEmergencyEditor: View {
    @EnvironmentObject var store: Store
    let diverID: String
    @State private var e = EmergencyCard()
    @State private var loaded = false
    var body: some View {
        FormSheet(title: "Emergency card", onSave: { if var d = store.data.diver(diverID) { d.emergency = e; store.put(d, in: \.divers) } }) {
            Card {
                Heading("Who to call", symbol: "phone")
                KitEditableList(items: $e.contacts, addWord: "Add a person", make: { EmergencyContact() }) { $c in
                    VStack(alignment: .leading, spacing: 4) {
                        TextRow("Name", text: $c.name)
                        FieldGrid { TextRow("Who they are", text: $c.relation, prompt: "Wife, brother, friend"); TextRow("Phone", text: $c.phone) }
                    }
                }
            }
            Card {
                Heading("Insurance", symbol: "shield")
                FieldGrid { TextRow("Company", text: $e.insurance); TextRow("Policy number", text: $e.insuranceNumber) }
                TextRow("Emergency phone", text: $e.insurancePhone)
                TextRow("Emergency numbers where I dive", text: $e.emergencyNumbers, prompt: "112 (Sweden)")
            }
            Card {
                Heading("Doctor and health", symbol: "stethoscope")
                FieldGrid { TextRow("Doctor", text: $e.doctor); TextRow("Doctor's phone", text: $e.doctorPhone) }
                TextRow("Blood group", text: $e.bloodType)
                NoteRow("Allergies", text: $e.allergies, minHeight: 50)
                NoteRow("Medicines", text: $e.medicines, minHeight: 50)
                NoteRow("Health conditions", text: $e.conditions, minHeight: 50)
                NoteRow("Notes", text: $e.notes, minHeight: 50)
                Text("This card opens without unlocking. Write only what a helper needs.").font(.footnote).foregroundStyle(Look.quiet)
            }
        }
        .onAppear { guard !loaded else { return }; loaded = true; e = store.data.diver(diverID)?.emergency ?? EmergencyCard() }
    }
}

struct KitMedicalEditor: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let diverID: String
    let noteID: String?
    @State private var n = MedicalNote()
    @State private var loaded = false
    static let kinds: [(value: String, title: String)] = [("exam", "Dive medical"), ("condition", "Condition"), ("injury", "Injury"), ("incident", "Incident"), ("medicine", "Medicine"), ("other", "Something else")]
    var body: some View {
        FormSheet(title: noteID == nil ? "Add a medical note" : "Change the note", onSave: { store.put(n, in: \.medical) }) {
            Card {
                HStack { Heading("Medical note", symbol: "cross.case"); Spacer(); PrivateMark() }
                FieldGrid {
                    ChoiceRow("Kind", selection: $n.kind, options: Self.kinds, none: nil)
                    TextRow("Doctor", text: $n.doctor)
                }
                DayRow("Day", day: $n.day, allowPartial: true)
                TextRow("Title", text: $n.title, prompt: "Dive medical")
                if n.kind == "exam" { DayRow("Valid until", day: $n.validUntil) }
                NoteRow("What it says", text: $n.text)
                FileStrip(title: "Papers", ids: $n.fileIDs, kind: "pdf", day: n.day)
            }
            if noteID != nil { Button { remove() } label: { Label("Remove this note", systemImage: "minus.circle") }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("medical.remove") }
        }
        .onAppear {
            guard !loaded else { return }; loaded = true
            if let id = noteID, let have = store.data.medical.first(where: { $0.id == id }) { n = have }
            else { n.diverID = diverID; n.kind = "exam"; n.day = Day.today }
        }
    }
    private func remove() { store.remove(n.id, in: \.medical, undoWord: "Note"); dismiss() }
}
