import SwiftUI
import DiveCore

// The edit pages of the papers part: a certificate, a course taken, an instructor-career entry.

/// A certificate or other paper, new or changed.
struct CertificateEditor: View {
    @EnvironmentObject var store: Store
    let certificateID: String?
    let diverID: String
    @State private var c = Certificate()
    @State private var loaded = false

    var body: some View {
        FormSheet(title: certificateID == nil ? "Add a certificate" : "Change certificate", canSave: !(c.title.isEmpty && c.kind.isEmpty), onSave: save) {
            Card {
                ChoiceRow("Whose", selection: $c.diverID, options: store.data.liveDivers.map { ($0.id, $0.name) }, none: nil)
                ChoiceRow("Kind of paper", selection: $c.kind, options: PaperKind.allCases.map { ($0.rawValue, $0.title) }, none: nil)
                FieldGrid {
                    ChoiceRow("Agency", selection: $c.agency, options: Papers.agencies.map { ($0, $0) }, none: "Not said")
                    TextRow("Agency, if not in the list", text: $c.agency)
                    ChoiceRow("Level", selection: $c.title, options: levels.map { ($0, $0) }, none: "Not said")
                    TextRow("Level or name, in your own words", text: $c.title)
                }
                TextRow("Number", text: $c.number)
            }
            Card {
                FieldGrid(minimum: 260) {
                    DayRow("Day it was given", day: $c.issueDay, allowPartial: true)
                    DayRow("Valid until", day: $c.expiryDay, allowPartial: true)
                }
                Label(c.expiryDay.isEmpty ? "Leave “Valid until” empty if it never runs out." : "A paper that runs out turns up in Due soon.", systemImage: "calendar.badge.clock").font(.footnote).foregroundStyle(Tint.coral.color)
            }
            Card {
                ContactsRow(name: "Instructor who signed (from People)", ids: instructorBinding, roles: [.teacher])
                FieldGrid {
                    if c.instructorID.isEmpty { TextRow("Instructor, as written", text: $c.instructor) }
                    TextRow("Place", text: $c.place)
                    TextRow("Dive centre", text: $c.centre)
                }
            }
            Card {
                FileStrip(title: "Pictures: front, then back, or a scanned PDF", ids: $c.fileIDs, kind: "scan", day: c.issueDay)
                NoteRow("Notes", text: $c.notes)
            }
        }
        .onAppear(perform: load)
    }

    /// One instructor only: choosing another chip replaces the first.
    private var instructorBinding: Binding<[String]> {
        Binding(get: { c.instructorID.isEmpty ? [] : [c.instructorID] },
                set: { new in c.instructorID = new.first { $0 != c.instructorID } ?? "" })
    }
    private var levels: [String] {
        switch PaperKind(rawValue: c.kind) {
        case .instructor: ["Assistant Instructor", "Open Water Scuba Instructor", "Specialty Instructor", "Master Instructor", "Course Director"]
        case .firstAid: ["First aid and oxygen provider", "Emergency First Response", "Oxygen provider"]
        case .gasBlender: ["Gas blender", "Enriched Air Gas Blender", "Trimix Gas Blender"]
        case .diver, .none, .diploma:
            ["Scuba Diver", "Open Water Diver", "Advanced Open Water Diver", "Rescue Diver", "Master Scuba Diver", "Divemaster", "Enriched Air Diver", "Advanced Nitrox", "Decompression Procedures",
             "Normoxic Trimix Diver", "Full Cave Diver", "Rebreather Diver", "Freediver", "Advanced Freediver"]
        default: []
        }
    }
    private func load() {
        guard !loaded else { return }
        loaded = true
        if let id = certificateID, let old = store.data.certificates.first(where: { $0.id == id }) { c = old }
        else { c.diverID = diverID; c.kind = PaperKind.diver.rawValue; c.agency = "PADI" }
    }
    private func save() {
        var out = c
        if let p = store.data.contact(out.instructorID) { out.instructor = p.name }
        store.put(out, in: \.certificates)
    }
}

/// A course the diver took.
struct CourseEditor: View {
    @EnvironmentObject var store: Store
    let courseID: String?
    let diverID: String
    @State private var c = CourseTaken()
    @State private var loaded = false

    var body: some View {
        FormSheet(title: courseID == nil ? "Add a course taken" : "Change course", canSave: !c.title.isEmpty, onSave: save) {
            Card {
                FieldGrid {
                    ChoiceRow("Course", selection: $c.title, options: Papers.courseLevels.map { ($0, $0) }, none: "Not said")
                    TextRow("Course, in your own words", text: $c.title)
                    ChoiceRow("Agency", selection: $c.agency, options: Papers.agencies.map { ($0, $0) }, none: "Not said")
                    TextRow("Agency, if not in the list", text: $c.agency)
                }
            }
            Card {
                FieldGrid(minimum: 260) {
                    DayRow("First day", day: $c.startDay, allowPartial: true)
                    DayRow("Last day", day: $c.endDay, allowPartial: true)
                }
                TextRow("Place", text: $c.place)
            }
            Card {
                ContactsRow(name: "Teacher (from People)", ids: teacherBinding, roles: [.teacher])
                if c.teacherID.isEmpty { TextRow("Teacher, as written", text: $c.teacher) }
                ChoiceRow("Certificate it led to", selection: $c.certificateID,
                          options: store.data.live(store.data.certificates).filter { $0.diverID == diverID }.map { ($0.id, Papers.shownTitle($0) + (Day.year($0.issueDay).isEmpty ? "" : " " + Day.year($0.issueDay))) },
                          none: "None yet")
                FileStrip(title: "Pictures and papers", ids: $c.fileIDs, kind: "scan", day: c.startDay)
                NoteRow("Notes", text: $c.notes)
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            if let id = courseID, let old = store.data.courses.first(where: { $0.id == id }) { c = old } else { c.diverID = diverID }
        }
    }
    private var teacherBinding: Binding<[String]> {
        Binding(get: { c.teacherID.isEmpty ? [] : [c.teacherID] }, set: { new in c.teacherID = new.first { $0 != c.teacherID } ?? "" })
    }
    private func save() {
        var out = c
        if let p = store.data.contact(out.teacherID) { out.teacher = p.name }
        store.put(out, in: \.courses)
    }
}

/// One entry of the instructor years: courses taught with counts, a place worked at, or a milestone.
struct CareerEditor: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let entryID: String?
    let diverID: String
    @State private var e = CareerEntry()
    @State private var loaded = false

    var body: some View {
        FormSheet(title: entryID == nil ? "Add to the career" : "Change entry", canSave: !e.day.isEmpty && (e.kind != "milestone" || !e.title.isEmpty), onSave: save) {
            Card {
                ChoiceRow("What it is", selection: $e.kind, options: Papers.careerKinds.map { ($0.value, $0.title) }, none: nil)
                DayRow("Day, month or year", day: $e.day, allowPartial: true)
                if e.kind == "numbers" {
                    FieldGrid {
                        ChoiceRow("Course level taught", selection: $e.level, options: Papers.courseLevels.map { ($0, $0) }, none: "Not said")
                        TextRow("Level, in your own words", text: $e.level)
                        IntRow("Students taught", value: $e.students)
                        IntRow("Certifications issued", value: $e.certifications)
                    }
                } else {
                    TextRow(e.kind == "post" ? "Dive centre or school" : "Title", text: $e.title)
                }
                FieldGrid {
                    ChoiceRow("Agency", selection: $e.agency, options: Papers.agencies.map { ($0, $0) }, none: "Not said")
                    TextRow("Place", text: $e.place)
                }
                NoteRow("Words about it", text: $e.text)
                FileStrip(title: "Pictures and papers", ids: $e.fileIDs, kind: "photo", day: e.day)
            }
            if entryID != nil {
                Button {
                    if let id = entryID { store.remove(id, in: \.career, undoWord: "Entry") }
                    dismiss()
                } label: { Label("Remove this entry", systemImage: "minus.circle.fill") }
                .buttonStyle(SmallButtonStyle()).part(.coral)
                .accessibilityIdentifier("career.remove")
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            if let id = entryID, let old = store.data.career.first(where: { $0.id == id }) { e = old }
            else { e.diverID = diverID; e.kind = "numbers"; e.agency = "PADI"; e.day = String(Day.today.prefix(4)) }
        }
    }
    private func save() {
        var out = e
        if out.kind == "numbers" && out.title.isEmpty { out.title = "Year " + Day.year(out.day) }
        store.put(out, in: \.career)
    }
}
