import Foundation

// Everything AMS Dive Log stores. The records live in ONE file in the app's iCloud folder (`divelog.json`),
// merged record by record; photos, scans, sketches and dive-computer files are plain files beside it,
// each pointed to by a `FileRef`.
//
// 🚨 Rules for every stored field (see `D` in Decoding.swift):
//   • written `@D public var name: Type = default` — a missing key then reads as the default, never as a failure;
//   • never renamed, never removed, never given another meaning;
//   • choices (water, discipline, card …) are stored as plain text, so a value a newer version wrote survives
//     an older device untouched. The typed helpers live in Kinds.swift.
//   • a new stored field: raise `AppData.currentFormat` by one in the same version.
// 🚨 Nothing real ever lives in this repository: invented divers, places and numbers only.

/// What every record carries.
public struct Meta: Codable, Equatable {
    @D public var createdAt: Date = .distantPast
    @D public var modifiedAt: Date = .distantPast
    /// Removed records stay as a tombstone so the removal reaches the other devices.
    @D public var deletedAt: Date? = nil
    @D public var changedBy: String = ""
    /// Where it came from: "" = typed here, "logbook" = typed from a scanned page, "notion", "shearwater", "apnea", "photo".
    @D public var origin: String = ""
    /// A fingerprint of the record as an import wrote it, so a second import never overwrites what was edited here.
    @D public var importMark: String = ""
    /// Names of fields that hold a best guess and still have to be checked by a person ("depth", "minutes").
    @D public var toCheck: [String] = []
    public init() {}
    public init(now: Date, origin: String = "") { createdAt = now.toMillisecond; modifiedAt = now.toMillisecond; self.origin = origin }
    /// For a record whose file entry carries no bookkeeping at all: older than anything, so it never wins a merge by accident.
    public static var unknown: Meta { Meta() }
}

// MARK: - Divers (the two people whose logbook this is)

public struct EmergencyContact: Codable, Equatable, Identifiable {
    @D public var id: String = newID("ec")
    @D public var name: String = ""
    @D public var relation: String = ""
    @D public var phone: String = ""
    public init() {}
}

/// What a helper needs at once. Typed by the diver; the app never works any of it out and never says "fit to dive".
public struct EmergencyCard: Codable, Equatable {
    @D public var bloodType: String = ""
    @D public var allergies: String = ""
    @D public var medicines: String = ""
    @D public var conditions: String = ""
    @D public var contacts: [EmergencyContact] = []
    @D public var insurance: String = ""
    @D public var insuranceNumber: String = ""
    @D public var insurancePhone: String = ""
    @D public var doctor: String = ""
    @D public var doctorPhone: String = ""
    /// Emergency numbers to call where the diver usually dives, as the diver wrote them.
    @D public var emergencyNumbers: String = ""
    @D public var notes: String = ""
    public init() {}
}

public struct Diver: Record {
    public static let kindName = "Diver"
    @D public var id: String = newID("diver")
    @D public var meta: Meta = Meta()
    @D public var name: String = ""
    /// The diver this device's owner is ("me"); exactly one diver has it.
    @D public var isOwner: Bool = false
    @D public var order: Int = 0
    @D public var born: String = ""
    /// The year of the first dive, for "years as a diver".
    @D public var firstDiveYear: String = ""
    @D public var emergency: EmergencyCard = EmergencyCard()
    public init() {}
    public var firstName: String { name.components(separatedBy: " ").first ?? name }
}

// MARK: - Scuba dives

/// One cylinder or gas a diver used on a dive.
public struct GasUse: Codable, Equatable, Identifiable {
    @D public var id: String = newID("gas")
    /// "back gas", "stage", "deco" — as the diver calls it.
    @D public var role: String = ""
    /// Oxygen and helium in whole per cent. 21 / 0 is air.
    @D public var o2: Int = 21
    @D public var he: Int = 0
    /// The water volume of the cylinder(s) in litres (a twin 2 × 12 is 24).
    @D public var litres: Double = 0
    @D public var startBar: Double = 0
    @D public var endBar: Double = 0
    public init() {}
}

/// One stop on the way up: planned or really made.
public struct Stop: Codable, Equatable, Identifiable {
    @D public var id: String = newID("stop")
    @D public var depth: Double = 0
    @D public var minutes: Double = 0
    @D public var gas: String = ""
    public init() {}
}

/// What was planned before the dive. Shown side by side with what really happened.
public struct DivePlan: Codable, Equatable {
    @D public var maxDepth: Double = 0
    @D public var bottomMinutes: Double = 0
    @D public var runtimeMinutes: Double = 0
    @D public var gases: [GasUse] = []
    @D public var stops: [Stop] = []
    @D public var turnPressure: Double = 0
    @D public var notes: String = ""
    public init() {}
    public var isEmpty: Bool { self == DivePlan() }
}

/// A fast note about something that nearly went wrong. Private, no blame; finished later.
public struct NearMiss: Codable, Equatable {
    /// The quick buttons pressed: "gas", "equipment", "buddy", "navigation", "ascent", "entanglement", "other".
    @D public var kinds: [String] = []
    @D public var what: String = ""
    @D public var learned: String = ""
    /// False = written fast at the surface, still to be finished.
    @D public var finished: Bool = false
    public init() {}
    public var isEmpty: Bool { kinds.isEmpty && what.isEmpty && learned.isEmpty }
}

/// How a diver felt after the dive, when unwell. The app never judges it; the emergency card is one tap away.
public struct Symptoms: Codable, Equatable {
    @D public var what: String = ""
    /// Minutes after surfacing when it started; 0 = not said.
    @D public var afterMinutes: Double = 0
    @D public var action: String = ""
    @D public var followUpDay: String = ""
    public init() {}
    public var isEmpty: Bool { what.isEmpty && action.isEmpty }
}

/// The page of a scanned paper logbook a dive was typed from.
public struct ScanRef: Codable, Equatable {
    @D public var bookID: String = ""
    /// 1 = the first page of the scan.
    @D public var page: Int = 0
    public init() {}
    public var isSet: Bool { !bookID.isEmpty && page > 0 }
}

/// One diver's own facts of a dive. A dive with Anna has two of these and is entered once.
public struct DiverPart: Codable, Equatable, Identifiable {
    @D public var id: String = newID("part")
    @D public var diverID: String = ""
    /// The dive number exactly as written in the logbook ("1412"). The count by date is worked out, never stored.
    @D public var number: String = ""
    @D public var maxDepth: Double = 0
    @D public var avgDepth: Double = 0
    /// Dive time in minutes.
    @D public var minutes: Double = 0
    @D public var gases: [GasUse] = []
    @D public var weightKg: Double = 0
    @D public var suit: String = ""
    @D public var pulseBefore: Int = 0
    @D public var pulseAfter: Int = 0
    @D public var oxygenBefore: Int = 0
    @D public var oxygenAfter: Int = 0
    /// Air use at the surface in litres per minute, typed by the diver. 0 = not typed (then the app works it out).
    @D public var sacTyped: Double = 0
    /// The stops really made.
    @D public var stops: [Stop] = []
    @D public var equipmentIDs: [String] = []
    /// Dive-computer files (kept untouched) and the signature drawn on screen.
    @D public var computerFileIDs: [String] = []
    @D public var signatureFileID: String = ""
    /// This diver's own page in an old logbook, when it is not the dive's page (Anna's page of a dive joined with Martin's).
    @D public var scan: ScanRef = ScanRef()
    @D public var notes: String = ""
    @D public var nearMiss: NearMiss = NearMiss()
    @D public var symptoms: Symptoms = Symptoms()
    public init() {}
    public init(diverID: String) { self.diverID = diverID }
}

public struct Dive: Record {
    public static let kindName = "Dive"
    @D public var id: String = newID("dive")
    @D public var meta: Meta = Meta()
    /// "2026-08-14"; an old dive may only have "2019-06" or "2019".
    @D public var day: String = ""
    /// "09:40" local time into the water; "" = not known.
    @D public var timeIn: String = ""
    @D public var siteID: String = ""
    /// The place as written, when no dive-site page is linked.
    @D public var siteName: String = ""
    @D public var tripID: String = ""
    /// The water of the dive — the one main kind, and the colour of the dive: see `Water`.
    @D public var water: String = ""
    /// What else applies — see `DiveTick`. The panels shown follow these.
    @D public var ticks: [String] = []
    @D public var parts: [DiverPart] = []
    // Conditions (shared by everyone on the dive)
    @D public var waterTemp: Double? = nil
    @D public var airTemp: Double? = nil
    @D public var visibility: Double? = nil
    @D public var current: String = ""
    @D public var waves: String = ""
    @D public var weather: String = ""
    @D public var entry: String = ""
    // Team
    @D public var buddyIDs: [String] = []
    @D public var guideID: String = ""
    @D public var centreID: String = ""
    @D public var boat: String = ""
    // Words — kept exactly as written (Swedish stays Swedish)
    @D public var notes: String = ""
    @D public var notesPlanned: String = ""
    @D public var notesPerformed: String = ""
    // Plan
    @D public var plan: DivePlan = DivePlan()
    // Panels that follow the ticks
    @D public var wreckName: String = ""
    @D public var penetration: String = ""
    @D public var lineUsed: String = ""
    @D public var iceThicknessCm: Double = 0
    @D public var iceNotes: String = ""
    @D public var altitudeM: Double = 0
    @D public var teachingCourse: String = ""
    @D public var teachingStudents: Int = 0
    @D public var teachingRole: String = ""
    @D public var teachingNotes: String = ""
    // Media
    @D public var photoFileIDs: [String] = []
    @D public var sketchFileIDs: [String] = []
    @D public var scan: ScanRef = ScanRef()
    /// Signatures and stamps of others (buddy, instructor, centre), drawn on screen.
    @D public var signatureFileIDs: [String] = []
    // Sea life seen (ids of `Species`)
    @D public var speciesIDs: [String] = []
    /// A star set by hand; round numbers and firsts get theirs by rule (see `Milestones`).
    @D public var starred: Bool = false
    /// Any other detail, by its name ("Tide": "rising") — the escape hatch for "all properties imaginable".
    @D public var details: [String: String] = [:]
    /// 0.10: the pre-dive checklist as ticked for this dive (a copy, so later list changes leave it alone).
    @D public var checklist: [ChecklistItem] = []
    /// 0.10: names of the fields the app filled in from a weather service ("waterTemp", "airTemp", "weather").
    /// They show the calculated mark until the diver changes them.
    @D public var fetched: [String] = []
    public init() {}
}

// MARK: - Freediving

/// How ready the diver was before a session. Always shown; 0 = not said, 1…5.
public struct Readiness: Codable, Equatable {
    @D public var sleep: Int = 0
    @D public var food: Int = 0
    @D public var body: Int = 0
    @D public var mind: Int = 0
    @D public var note: String = ""
    public init() {}
}

/// One dive, hold or swim inside a freediving session.
public struct FreeDive: Codable, Equatable, Identifiable {
    @D public var id: String = newID("fd")
    /// See `Discipline` ("STA", "DYN", "CWT" …).
    @D public var discipline: String = ""
    @D public var depth: Double = 0
    @D public var distance: Double = 0
    /// Seconds: the hold for STA, the dive time otherwise.
    @D public var seconds: Double = 0
    // A few quick marks, 0 = not said, 1…5.
    @D public var equalising: Int = 0
    @D public var mind: Int = 0
    @D public var body: Int = 0
    /// When the first contraction came: seconds for STA, metres otherwise. 0 = not said.
    @D public var contractionsAt: Double = 0
    /// True when something was not clean (pulled, turned early, bad surface protocol).
    @D public var unclean: Bool = false
    /// "" , "lmc" (shaky surfacing) or "blackout". Facts only, private, never a personal best.
    @D public var event: String = ""
    @D public var eventNotes: String = ""
    @D public var note: String = ""
    public init() {}
}

public struct FreeSession: Record {
    public static let kindName = "Freediving session"
    @D public var id: String = newID("free")
    @D public var meta: Meta = Meta()
    @D public var diverID: String = ""
    @D public var day: String = ""
    @D public var timeStart: String = ""
    /// "depth", "pool", "static", "dry" — see `SessionKind`.
    @D public var kind: String = ""
    @D public var water: String = ""
    @D public var siteID: String = ""
    @D public var siteName: String = ""
    @D public var tripID: String = ""
    @D public var readiness: Readiness = Readiness()
    @D public var dives: [FreeDive] = []
    @D public var buddyIDs: [String] = []
    @D public var safetyID: String = ""
    @D public var waterTemp: Double? = nil
    @D public var visibility: Double? = nil
    @D public var suit: String = ""
    @D public var weightKg: Double = 0
    @D public var notes: String = ""
    /// The day to look back at a blackout or shaky surfacing in this session ("" = none).
    @D public var followUpDay: String = ""
    @D public var followUpDone: Bool = false
    /// The plan week this session belongs to.
    @D public var planID: String = ""
    /// The id of the AMS Apnea session this was read from ("" = typed here).
    @D public var apneaID: String = ""
    @D public var photoFileIDs: [String] = []
    @D public var sketchFileIDs: [String] = []
    @D public var starred: Bool = false
    public init() {}
}

/// One start of one diver at a competition.
public struct CompStart: Codable, Equatable, Identifiable {
    @D public var id: String = newID("start")
    @D public var diverID: String = ""
    @D public var day: String = ""
    @D public var discipline: String = ""
    /// Announced and reached: seconds for STA, metres otherwise.
    @D public var announced: Double = 0
    @D public var reached: Double = 0
    /// "white", "yellow", "red" — see `Card`.
    @D public var card: String = ""
    /// Each penalty as the judges wrote it, with its points ("Early start": 1).
    @D public var penalties: [String: Double] = [:]
    @D public var points: Double = 0
    @D public var place: Int = 0
    @D public var note: String = ""
    public init() {}
}

public struct Competition: Record {
    public static let kindName = "Competition"
    @D public var id: String = newID("comp")
    @D public var meta: Meta = Meta()
    @D public var name: String = ""
    @D public var startDay: String = ""
    @D public var endDay: String = ""
    @D public var place: String = ""
    @D public var siteID: String = ""
    /// "AIDA", "CMAS", "Swedish federation", "Club".
    @D public var rules: String = ""
    /// The version of the rules that applied, as printed ("17.4").
    @D public var rulesVersion: String = ""
    /// "athlete", "organiser", "judge", "safety" — one or more.
    @D public var roles: [String] = []
    @D public var starts: [CompStart] = []
    @D public var notes: String = ""
    @D public var fileIDs: [String] = []
    /// People of the event (organiser team, judges, safety divers) — Contact ids.
    @D public var contactIDs: [String] = []
    public init() {}
}

public struct PlannedSession: Codable, Equatable, Identifiable {
    @D public var id: String = newID("ps")
    /// 1 = Monday … 7 = Sunday.
    @D public var weekday: Int = 1
    @D public var what: String = ""
    @D public var done: Bool = false
    public init() {}
}
public struct PlanWeek: Codable, Equatable, Identifiable {
    @D public var id: String = newID("pw")
    @D public var title: String = ""
    @D public var goal: String = ""
    @D public var sessions: [PlannedSession] = []
    public init() {}
}
public struct TrainingPlan: Record {
    public static let kindName = "Training plan"
    @D public var id: String = newID("plan")
    @D public var meta: Meta = Meta()
    @D public var diverID: String = ""
    @D public var name: String = ""
    @D public var goal: String = ""
    /// The Monday of week 1.
    @D public var startDay: String = ""
    @D public var weeks: [PlanWeek] = []
    @D public var notes: String = ""
    public init() {}
}

// MARK: - Certificates, courses, career

public struct Certificate: Record {
    public static let kindName = "Certificate"
    @D public var id: String = newID("cert")
    @D public var meta: Meta = Meta()
    @D public var diverID: String = ""
    /// "diver", "instructor", "firstAid", "gasBlender", "boat", "radio", "membership", "licence", "insurance", "medical", "diploma" — see `PaperKind`.
    @D public var kind: String = ""
    @D public var agency: String = ""
    @D public var title: String = ""
    @D public var number: String = ""
    @D public var issueDay: String = ""
    /// "" = never runs out.
    @D public var expiryDay: String = ""
    @D public var instructor: String = ""
    @D public var instructorID: String = ""
    @D public var centre: String = ""
    @D public var place: String = ""
    /// The step on the ladder: 1 = first certificate; 0 = not on the ladder.
    @D public var step: Int = 0
    @D public var courseID: String = ""
    @D public var fileIDs: [String] = []
    @D public var notes: String = ""
    public init() {}
}

/// A course the diver took.
public struct CourseTaken: Record {
    public static let kindName = "Course"
    @D public var id: String = newID("course")
    @D public var meta: Meta = Meta()
    @D public var diverID: String = ""
    @D public var title: String = ""
    @D public var agency: String = ""
    @D public var startDay: String = ""
    @D public var endDay: String = ""
    @D public var teacher: String = ""
    @D public var teacherID: String = ""
    @D public var place: String = ""
    @D public var certificateID: String = ""
    @D public var notes: String = ""
    @D public var fileIDs: [String] = []
    public init() {}
}

/// The instructor years: numbers (a year or a course with its count of students) and milestones.
public struct CareerEntry: Record {
    public static let kindName = "Instructor career entry"
    @D public var id: String = newID("career")
    @D public var meta: Meta = Meta()
    @D public var diverID: String = ""
    /// "numbers" or "milestone".
    @D public var kind: String = ""
    /// A day, a month or just a year.
    @D public var day: String = ""
    @D public var title: String = ""
    @D public var agency: String = ""
    /// The course level taught ("Open Water Diver").
    @D public var level: String = ""
    @D public var students: Int = 0
    @D public var certifications: Int = 0
    @D public var place: String = ""
    @D public var text: String = ""
    @D public var fileIDs: [String] = []
    public init() {}
}

// MARK: - Highlights

public struct Highlight: Record {
    public static let kindName = "Highlight"
    @D public var id: String = newID("hl")
    @D public var meta: Meta = Meta()
    /// See `HighlightKind`: "exploration", "book", "record", "first", "talk", "trip", "teaching", "person".
    @D public var kind: String = ""
    @D public var title: String = ""
    @D public var subtitle: String = ""
    @D public var day: String = ""
    /// The story, as written.
    @D public var story: String = ""
    @D public var coverFileID: String = ""
    /// The map to zoom into, the book to read, journals, photos and video — in the order shown.
    @D public var fileIDs: [String] = []
    @D public var diveIDs: [String] = []
    @D public var sessionIDs: [String] = []
    @D public var contactIDs: [String] = []
    @D public var siteIDs: [String] = []
    @D public var links: [String] = []
    /// True for a highlight the app made by itself from a star (a round number, a first).
    @D public var automatic: Bool = false
    @D public var order: Int = 0
    /// The project journal: dated entries, text exactly as written.
    @D public var journal: [JournalEntry] = []
    /// 0.10: the cave survey table, in the order surveyed.
    @D public var survey: [SurveyStation] = []
    /// 0.10: the project team with each one's role.
    @D public var team: [TeamMember] = []
    public init() {}
}

/// One survey station of a cave project (0.10). Distance is from the station before; compass in degrees.
public struct SurveyStation: Codable, Equatable, Identifiable {
    @D public var id: String = newID("st")
    @D public var name: String = ""
    @D public var depth: Double = 0
    @D public var distance: Double = 0
    @D public var compass: Double = 0
    @D public var note: String = ""
    public init() {}
}

/// One person on a project team (0.10): a People contact or just a written name, and a role ("Surveyor").
public struct TeamMember: Codable, Equatable, Identifiable {
    @D public var id: String = newID("tm")
    @D public var contactID: String = ""
    @D public var name: String = ""
    @D public var role: String = ""
    public init() {}
}

/// One dated entry of a project highlight's journal.
public struct JournalEntry: Codable, Equatable, Identifiable {
    @D public var id: String = newID("jr")
    @D public var day: String = ""
    @D public var text: String = ""
    public init() {}
}

// MARK: - Places, people, trips, sea life

public struct Site: Record {
    public static let kindName = "Dive site"
    @D public var id: String = newID("site")
    @D public var meta: Meta = Meta()
    @D public var name: String = ""
    @D public var country: String = ""
    @D public var region: String = ""
    @D public var latitude: Double? = nil
    @D public var longitude: Double? = nil
    @D public var water: String = ""
    /// "shore", "boat", "pool", "quarry", "mine", "cave", "lake", "wreck" — free words.
    @D public var kinds: [String] = []
    @D public var maxDepth: Double = 0
    /// The description as written (brought over from the old notes exactly).
    @D public var text: String = ""
    @D public var access: String = ""
    @D public var hazards: String = ""
    @D public var fileIDs: [String] = []
    public init() {}
}

public struct Contact: Record {
    public static let kindName = "Person"
    @D public var id: String = newID("person")
    @D public var meta: Meta = Meta()
    @D public var name: String = ""
    /// "buddy", "teacher", "student", "centre", "club", "boat", "guide" — see `ContactRole`.
    @D public var roles: [String] = []
    @D public var isPlace: Bool = false
    @D public var phone: String = ""
    @D public var email: String = ""
    @D public var web: String = ""
    @D public var place: String = ""
    @D public var note: String = ""
    @D public var photoFileID: String = ""
    @D public var fileIDs: [String] = []
    public init() {}
}

public struct Trip: Record {
    public static let kindName = "Trip"
    @D public var id: String = newID("trip")
    @D public var meta: Meta = Meta()
    @D public var name: String = ""
    @D public var startDay: String = ""
    @D public var endDay: String = ""
    @D public var place: String = ""
    @D public var country: String = ""
    @D public var withIDs: [String] = []
    @D public var centreID: String = ""
    @D public var boat: String = ""
    @D public var text: String = ""
    @D public var coverFileID: String = ""
    @D public var fileIDs: [String] = []
    /// 0.10: the emergency card for this trip (nearest chamber, DAN number, local emergency number).
    @D public var emergency: TripEmergency = TripEmergency()
    public init() {}
}

/// What to call in an emergency on one trip (0.10). Shown on the trip page and, if wished, on the Lock Screen.
public struct TripEmergency: Codable, Equatable {
    @D public var chamber: String = ""
    @D public var chamberPhone: String = ""
    @D public var danPhone: String = ""
    @D public var localEmergency: String = ""
    @D public var hospital: String = ""
    @D public var notes: String = ""
    public init() {}
    public var isEmpty: Bool { self == TripEmergency() }
}

/// One kind of sea life on the life list. Its first sighting is worked out from the dives.
public struct Species: Record {
    public static let kindName = "Sea life"
    @D public var id: String = newID("sp")
    @D public var meta: Meta = Meta()
    @D public var name: String = ""
    @D public var latin: String = ""
    @D public var group: String = ""
    @D public var note: String = ""
    @D public var photoFileID: String = ""
    public init() {}
}

// MARK: - Equipment and reminders

public struct ServiceNote: Codable, Equatable, Identifiable {
    @D public var id: String = newID("svc")
    @D public var day: String = ""
    /// "service", "hydro test", "visual test", "repair", "battery".
    @D public var what: String = ""
    @D public var by: String = ""
    @D public var note: String = ""
    /// What it cost, as a number in the diver's own currency; 0 = not said. (kit lane, format 2)
    @D public var cost: Double = 0
    /// The paper of it (invoice, test certificate): files kept beside the records. (kit lane, format 2)
    @D public var fileIDs: [String] = []
    public init() {}
}

public struct Gear: Record {
    public static let kindName = "Equipment"
    @D public var id: String = newID("gear")
    @D public var meta: Meta = Meta()
    @D public var ownerID: String = ""
    @D public var name: String = ""
    /// See `GearKind`: "regulator", "cylinder", "computer", "suit", "bcd", "light", "fins", "mask", "reel", "other".
    @D public var kind: String = ""
    @D public var brand: String = ""
    @D public var model: String = ""
    @D public var serial: String = ""
    @D public var boughtDay: String = ""
    /// Months between two services; 0 = no service plan.
    @D public var serviceEveryMonths: Int = 0
    /// Cylinders: months between visual tests and between pressure tests; 0 = none.
    @D public var visualEveryMonths: Int = 0
    @D public var hydroEveryMonths: Int = 0
    @D public var service: [ServiceNote] = []
    @D public var retired: Bool = false
    @D public var note: String = ""
    @D public var fileIDs: [String] = []
    public init() {}
}

/// A reminder the diver typed (medical, insurance, membership, first aid course …). Service and test reminders
/// are worked out from the equipment; expiry reminders from the certificates.
public struct Reminder: Record {
    public static let kindName = "Reminder"
    @D public var id: String = newID("rem")
    @D public var meta: Meta = Meta()
    @D public var diverID: String = ""
    @D public var title: String = ""
    /// "medical", "insurance", "membership", "licence", "firstAid", "other".
    @D public var kind: String = ""
    @D public var dueDay: String = ""
    @D public var repeatMonths: Int = 0
    @D public var note: String = ""
    @D public var doneDay: String = ""
    /// "Remind me" on this device's notifications, this many days before the day. (kit lane, format 2)
    @D public var remind: Bool = false
    @D public var remindDays: Int = 0
    public init() {}
}

// MARK: - Planning and checklists

public struct ChecklistItem: Codable, Equatable, Identifiable {
    @D public var id: String = newID("ci")
    @D public var text: String = ""
    @D public var done: Bool = false
    public init() {}
    public init(_ text: String) { self.text = text }
}
public struct Checklist: Codable, Equatable, Identifiable {
    @D public var id: String = newID("cl")
    /// "One week before", "Two days before", "One day before", "Charging", "On site before", "On site after", "After the dive".
    @D public var title: String = ""
    @D public var items: [ChecklistItem] = []
    /// How many days before the dive day it is done; 0 = at the site (or the title says it). (kit lane, format 2)
    @D public var daysBefore: Int = 0
    public init() {}
}
public struct ScheduleRow: Codable, Equatable, Identifiable {
    @D public var id: String = newID("sr")
    @D public var time: String = ""
    @D public var what: String = ""
    public init() {}
}

/// The plan for a dive day: dive plan, checklists by days before, the schedule, charging, gas, after-dive to-dos.
public struct PlanEvent: Record {
    public static let kindName = "Dive day plan"
    @D public var id: String = newID("ev")
    @D public var meta: Meta = Meta()
    @D public var title: String = ""
    @D public var day: String = ""
    @D public var siteID: String = ""
    @D public var tripID: String = ""
    @D public var diverIDs: [String] = []
    @D public var divePlan: DivePlan = DivePlan()
    @D public var gasPlan: String = ""
    @D public var checklists: [Checklist] = []
    @D public var schedule: [ScheduleRow] = []
    @D public var notes: String = ""
    /// The dives logged from this plan.
    @D public var diveIDs: [String] = []
    /// "dive" (a planned dive), "day" (a dive day) or "trip"; "" reads as a dive. (kit lane, format 2)
    @D public var kind: String = ""
    /// Air use at the surface in litres per minute for the gas worked out; 0 = not said. (kit lane, format 2)
    @D public var airUse: Double = 0
    public init() {}
}

/// The diver's own starting lists; a new plan copies them.
public struct ChecklistTemplate: Record {
    public static let kindName = "Checklist template"
    @D public var id: String = newID("tpl")
    @D public var meta: Meta = Meta()
    @D public var name: String = ""
    /// "scuba" or "freediving".
    @D public var section: String = ""
    @D public var checklists: [Checklist] = []
    @D public var schedule: [ScheduleRow] = []
    @D public var order: Int = 0
    public init() {}
}

// MARK: - Medical (private)

public struct MedicalNote: Record {
    public static let kindName = "Medical note"
    @D public var id: String = newID("med")
    @D public var meta: Meta = Meta()
    @D public var diverID: String = ""
    /// "exam" (a dive medical), "condition", "medicine", "injury", "other".
    @D public var kind: String = ""
    @D public var day: String = ""
    @D public var title: String = ""
    @D public var text: String = ""
    @D public var doctor: String = ""
    /// The day a dive medical runs out ("" = none).
    @D public var validUntil: String = ""
    @D public var fileIDs: [String] = []
    public init() {}
}

// MARK: - Old paper logbooks and files

/// One scanned paper logbook (a PDF). Its dives are typed with the page beside the fields.
public struct ScanBook: Record {
    public static let kindName = "Scanned logbook"
    @D public var id: String = newID("book")
    @D public var meta: Meta = Meta()
    @D public var diverID: String = ""
    @D public var title: String = ""
    @D public var fileID: String = ""
    @D public var pages: Int = 0
    @D public var firstNumber: String = ""
    @D public var lastNumber: String = ""
    @D public var firstDay: String = ""
    @D public var lastDay: String = ""
    /// Pages the diver has marked as done (every dive on them typed).
    @D public var pagesDone: [Int] = []
    /// The page last worked on, so typing continues where it stopped.
    @D public var lastPage: Int = 1
    @D public var order: Int = 0
    @D public var notes: String = ""
    public init() {}
}

/// A file kept beside the records: a photo, a scan, a sketch, a dive-computer file, a signature, a PDF, a video.
/// The bytes are at `Files/<id>.<ext>` in the app's iCloud folder and are never changed.
public struct FileRef: Record {
    public static let kindName = "File"
    @D public var id: String = newID("file")
    @D public var meta: Meta = Meta()
    /// "photo", "scan", "sketch", "drawing" (PencilKit data), "computer", "signature", "pdf", "video", "other".
    @D public var kind: String = ""
    @D public var ext: String = ""
    /// The name it had when it was brought in.
    @D public var name: String = ""
    @D public var caption: String = ""
    @D public var day: String = ""
    @D public var bytes: Int = 0
    @D public var sha: String = ""
    /// For a sketch: the id of the PencilKit drawing file it was rendered from, so it can be drawn on again.
    @D public var drawingFileID: String = ""
    /// For a PDF: how each page is shown (turned, cut, brighter, contrast), key = page number. The file itself never changes.
    @D public var pageLooks: [String: PageLook] = [:]
    /// 0.10: bookmarks, key = page number, value = the bookmark's name ("" = unnamed).
    @D public var bookmarks: [String: String] = [:]
    /// 0.10: pencil notes drawn over a page, key = page number, value = id of the PencilKit drawing file.
    /// The scan itself never changes.
    @D public var pageNotes: [String: String] = [:]
    /// 0.10: a map's scale, key = page number, value = metres across the full width of the UNTURNED page.
    @D public var mapScales: [String: Double] = [:]
    /// 0.10: sea life seen on this photo (ids of `Species`).
    @D public var speciesIDs: [String] = []
    public init() {}
    public var fileName: String { ext.isEmpty ? id : id + "." + ext }
}

// MARK: - Settings shared by all devices

public struct AppSettings: Codable, Equatable {
    @D public var modifiedAt: Date = .distantPast
    @D public var lastRestoreProofAt: Date? = nil
    /// The starting lists were made once (so removing them all does not bring them back).
    @D public var templatesSeeded: Bool = false
    /// The day the Notion dives and places were last brought in ("" = never).
    @D public var notionImportedDay: String = ""
    /// Medical notes ask for Face ID / the device code before they show.
    @D public var lockMedical: Bool = false
    /// 0.10: no monthly "make a safety copy" reminder (stored as the opposite so the reminder is on by default).
    @D public var copyReminderOff: Bool = false
    /// 0.10: the emergency card of a trip is shown on the Lock Screen during its days (see `EmergencyRules`).
    @D public var emergencyOnLockScreen: Bool = false
    public init() {}
}

// The nested values that are stored fields themselves.
extension Meta: Fallback { public static var fallback: Meta { Meta() } }
extension EmergencyCard: Fallback { public static var fallback: EmergencyCard { EmergencyCard() } }
extension DivePlan: Fallback { public static var fallback: DivePlan { DivePlan() } }
extension NearMiss: Fallback { public static var fallback: NearMiss { NearMiss() } }
extension Symptoms: Fallback { public static var fallback: Symptoms { Symptoms() } }
extension ScanRef: Fallback { public static var fallback: ScanRef { ScanRef() } }
extension TripEmergency: Fallback { public static var fallback: TripEmergency { TripEmergency() } }
extension Readiness: Fallback { public static var fallback: Readiness { Readiness() } }
