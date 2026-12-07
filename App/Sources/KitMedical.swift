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
    private func cardView(_ d: Diver) -> some View {
        let e = d.emergency
        let empty = e == EmergencyCard()
        return Card {
            HStack {
                Heading("Emergency card · \(d.firstName)", symbol: "cross.case")
                Spacer()
                Button("Change") { editingCard = true }.buttonStyle(SmallButtonStyle()).frame(minHeight: 44).accessibilityIdentifier("medical.changeCard")
            }
            if empty {
                Text("Write down who to call, the insurance and the doctor. It opens without unlocking, so a helper can read it.").font(.subheadline).foregroundStyle(Look.quiet)
            }
            if !e.contacts.isEmpty {
                big("Who to call")
                ForEach(e.contacts) { c in phoneRow(c.name + (c.relation.isEmpty ? "" : " (\(c.relation))"), c.phone) }
            }
            if !e.emergencyNumbers.isEmpty { big("Emergency numbers where I dive"); Text(e.emergencyNumbers).font(.title3) }
            if !e.insurance.isEmpty || !e.insuranceNumber.isEmpty || !e.insurancePhone.isEmpty {
                big("Insurance")
                if !e.insurance.isEmpty { Text(e.insurance).font(.title3) }
                if !e.insuranceNumber.isEmpty { Text("Number \(e.insuranceNumber)").font(.title3) }
                if !e.insurancePhone.isEmpty { phoneRow("Emergency line", e.insurancePhone) }
            }
            if !e.doctor.isEmpty || !e.doctorPhone.isEmpty { big("Doctor"); phoneRow(e.doctor.isEmpty ? "Doctor" : e.doctor, e.doctorPhone) }
            if !e.bloodType.isEmpty { big("Blood group"); Text(e.bloodType).font(.title3) }
            if !e.allergies.isEmpty { big("Allergies"); Text(e.allergies).font(.title3) }
            if !e.medicines.isEmpty { big("Medicines"); Text(e.medicines).font(.title3) }
            if !e.conditions.isEmpty { big("Conditions"); Text(e.conditions).font(.title3) }
            if !e.notes.isEmpty { big("Notes"); Text(e.notes).font(.title3) }
        }
        .accessibilityIdentifier("medical.card")
    }
    private func big(_ t: String) -> some View { Text(t).font(.subheadline.weight(.semibold)).foregroundStyle(Look.quiet).padding(.top, 4) }
    @ViewBuilder private func phoneRow(_ name: String, _ phone: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(name).font(.title3)
            if !phone.isEmpty, let url = URL(string: "tel:" + phone.filter { $0.isNumber || $0 == "+" }) {
                Link(destination: url) { Label(phone, systemImage: "phone").font(.title3.weight(.semibold)).frame(minHeight: 44) }
                    .accessibilityLabel("Call \(name) on \(phone)")
            }
        }
    }

    // The private notes -------------------------------------------------------
    @ViewBuilder private func notesView(_ d: Diver) -> some View {
        if !unlocked {
            Card {
                HStack { Heading("Medical notes · \(d.firstName)", symbol: "lock"); Spacer(); PrivateMark() }
                Text("Dive medicals, conditions, injuries and incidents. They open with Face ID, Touch ID or the device code, and lock again when you leave the app.").font(.subheadline).foregroundStyle(Look.quiet)
                if !lockNote.isEmpty { Text(lockNote).font(.footnote) }
                Button { Task { await unlock() } } label: { Label("Open the medical notes", systemImage: "lock.open") }
                    .buttonStyle(MainButtonStyle()).accessibilityIdentifier("medical.unlock")
            }
        } else {
            let notes = KitRules.medicalOrder(store.data.live(store.data.medical).filter { $0.diverID == d.id })
            Card {
                HStack {
                    Heading("Medical notes · \(d.firstName)", symbol: "lock.open")
                    Spacer(); PrivateMark()
                }
                if !lockNote.isEmpty { Text(lockNote).font(.footnote).foregroundStyle(Look.quiet) }
                Button { noteEditor = KitMedicalTarget(noteID: nil) } label: { Label("Add a medical note", systemImage: "plus") }
                    .buttonStyle(MainButtonStyle()).accessibilityIdentifier("medical.add")
                if notes.isEmpty { Text("No notes yet. Dive medicals, conditions, injuries and incidents go here, with their papers.").font(.subheadline).foregroundStyle(Look.quiet) }
                ForEach(notes) { n in
                    Divider().overlay(Look.line)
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
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) { Text(KitRules.medicalKindWord(n.kind)).font(.subheadline).foregroundStyle(Look.quiet); if !n.day.isEmpty { Text(Day.shown(n.day)).font(.subheadline) }; Spacer(); PrivateMark() }
            if !n.title.isEmpty { Text(n.title).font(.headline) }
            if !n.doctor.isEmpty { Text(n.doctor).font(.subheadline).foregroundStyle(Look.quiet) }
            if Day.isValid(n.validUntil) {
                HStack(spacing: 6) { Text("Valid until \(Day.shown(n.validUntil))").font(.subheadline); if expired { OverdueMark() } }
            }
            if !n.text.isEmpty { Text(n.text).font(.subheadline).foregroundStyle(Look.quiet) }
            if !n.fileIDs.isEmpty { HStack { ForEach(n.fileIDs, id: \.self) { FileThumb(id: $0, side: 40) } } }
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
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
                    VStack(alignment: .leading, spacing: 4) { TextRow("Name", text: $c.name); TextRow("Who they are", text: $c.relation, prompt: "Wife, brother, friend"); TextRow("Phone", text: $c.phone) }
                }
            }
            Card {
                Heading("Insurance", symbol: "shield")
                TextRow("Company", text: $e.insurance); TextRow("Policy number", text: $e.insuranceNumber); TextRow("Emergency phone", text: $e.insurancePhone)
                TextRow("Emergency numbers where I dive", text: $e.emergencyNumbers, prompt: "112 (Sweden)")
            }
            Card {
                Heading("Doctor and health", symbol: "stethoscope")
                TextRow("Doctor", text: $e.doctor); TextRow("Doctor's phone", text: $e.doctorPhone)
                TextRow("Blood group", text: $e.bloodType)
                NoteRow("Allergies", text: $e.allergies, minHeight: 50)
                NoteRow("Medicines", text: $e.medicines, minHeight: 50)
                NoteRow("Conditions a helper should know", text: $e.conditions, minHeight: 50)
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
                HStack { PrivateMark(); Spacer() }
                ChoiceRow("Kind", selection: $n.kind, options: Self.kinds, none: nil)
                DayRow("Day", day: $n.day, allowPartial: true)
                TextRow("Title", text: $n.title, prompt: "Dive medical")
                TextRow("Doctor", text: $n.doctor)
                if n.kind == "exam" { DayRow("Valid until", day: $n.validUntil) }
                NoteRow("What it says", text: $n.text)
                FileStrip(title: "Papers", ids: $n.fileIDs, kind: "pdf", day: n.day)
            }
            if noteID != nil { Button("Remove this note") { remove() }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("medical.remove") }
        }
        .onAppear {
            guard !loaded else { return }; loaded = true
            if let id = noteID, let have = store.data.medical.first(where: { $0.id == id }) { n = have }
            else { n.diverID = diverID; n.kind = "exam"; n.day = Day.today }
        }
    }
    private func remove() { store.remove(n.id, in: \.medical, undoWord: "Note"); dismiss() }
}
