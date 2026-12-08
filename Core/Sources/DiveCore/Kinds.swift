import Foundation

// The choices a stored text field can hold, with their words and symbols (SF Symbol names — the app's own
// icons are Apple's). The file stores the raw text; an unknown value from a newer version stays as it is.

/// The water of a dive: its one main kind and its ONE colour in the whole app
/// (tropical = sun yellow, home = green, deep and caves = ocean blue, ice = white, pool = light blue).
public enum Water: String, CaseIterable, Identifiable {
    case tropical, home, deep, ice, pool
    public var id: String { rawValue }
    public var title: String {
        switch self { case .tropical: "Tropical"; case .home: "Home waters"; case .deep: "Deep and caves"; case .ice: "Ice"; case .pool: "Pool" }
    }
    public var symbol: String {
        switch self { case .tropical: "sun.max"; case .home: "leaf"; case .deep: "arrow.down.to.line"; case .ice: "snowflake"; case .pool: "figure.pool.swim" }
    }
    public static func of(_ raw: String) -> Water? { Water(rawValue: raw) }
}

/// What else applies to a scuba dive. The panels of the dive page follow these.
public enum DiveTick: String, CaseIterable, Identifiable {
    case deco, trimix, nitrox, wreck, cave, night, drift, boat, liveaboard, teaching, photo, altitude, drysuit
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .deco: "Decompression"; case .trimix: "Trimix"; case .nitrox: "Nitrox"; case .wreck: "Wreck"; case .cave: "Cave or mine"
        case .night: "Night"; case .drift: "Drift"; case .boat: "Boat"; case .liveaboard: "Liveaboard"; case .teaching: "Teaching"
        case .photo: "Photo"; case .altitude: "Altitude"; case .drysuit: "Drysuit"
        }
    }
    public var symbol: String {
        switch self {
        case .deco: "stairs"; case .trimix: "aqi.medium"; case .nitrox: "o.circle"; case .wreck: "ferry"; case .cave: "mountain.2"
        case .night: "moon"; case .drift: "wind"; case .boat: "sailboat"; case .liveaboard: "bed.double"; case .teaching: "graduationcap"
        case .photo: "camera"; case .altitude: "mountain.2.circle"; case .drysuit: "figure.arms.open"
        }
    }
}

/// The panels of a scuba dive page. Only the ones that fit the dive are shown — and any panel that holds
/// something is ALWAYS shown, so changing a tick never hides what was typed.
public enum Panel: String, CaseIterable, Identifiable {
    case basics, conditions, team, gas, plan, deco, wreck, cave, ice, altitude, teaching, pulse, equipment, seaLife, notes, media, scan, signatures, nearMiss, symptoms, details
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .basics: "Dive"; case .conditions: "Conditions"; case .team: "Team"; case .gas: "Gas"; case .plan: "Plan and what happened"
        case .deco: "Stops"; case .wreck: "Wreck"; case .cave: "Cave or mine"; case .ice: "Ice"; case .altitude: "Altitude"
        case .teaching: "Teaching"; case .pulse: "Pulse and oxygen"; case .equipment: "Equipment"; case .seaLife: "Sea life"
        case .notes: "Notes"; case .media: "Photos, videos and sketches"; case .scan: "Logbook page"; case .signatures: "Signatures"
        case .nearMiss: "Near miss"; case .symptoms: "Unwell after the dive"; case .details: "More details"
        }
    }

    /// The panels shown for a dive, in page order.
    public static func shown(for d: Dive) -> [Panel] {
        let ticks = Set(d.ticks)
        let water = Water.of(d.water)
        var on: Set<Panel> = [.basics, .conditions, .team, .gas, .notes, .media]
        let technical = ticks.contains("deco") || ticks.contains("trimix") || water == .deep
        if technical { on.formUnion([.deco, .plan, .pulse]) }
        if ticks.contains("wreck") { on.insert(.wreck) }
        if ticks.contains("cave") { on.insert(.cave) }
        if water == .ice { on.insert(.ice) }
        if ticks.contains("altitude") { on.insert(.altitude) }
        if ticks.contains("teaching") { on.insert(.teaching) }
        if water != .pool { on.insert(.seaLife) }
        // Whatever holds something is shown, whatever the ticks say.
        if !d.plan.isEmpty || !d.notesPlanned.isEmpty { on.insert(.plan) }
        if d.parts.contains(where: { !$0.stops.isEmpty }) { on.insert(.deco) }
        if !d.wreckName.isEmpty || !d.penetration.isEmpty { on.insert(.wreck) }
        if !d.lineUsed.isEmpty { on.insert(.cave) }
        if d.iceThicknessCm > 0 || !d.iceNotes.isEmpty { on.insert(.ice) }
        if d.altitudeM > 0 { on.insert(.altitude) }
        if !d.teachingCourse.isEmpty || d.teachingStudents > 0 || !d.teachingNotes.isEmpty { on.insert(.teaching) }
        if d.parts.contains(where: { $0.pulseBefore + $0.pulseAfter + $0.oxygenBefore + $0.oxygenAfter > 0 }) { on.insert(.pulse) }
        if d.parts.contains(where: { !$0.equipmentIDs.isEmpty }) { on.insert(.equipment) }
        if !d.speciesIDs.isEmpty { on.insert(.seaLife) }
        if d.scan.isSet || d.parts.contains(where: { $0.scan.isSet }) { on.insert(.scan) }
        if !d.signatureFileIDs.isEmpty || d.parts.contains(where: { !$0.signatureFileID.isEmpty }) { on.insert(.signatures) }
        if d.parts.contains(where: { !$0.nearMiss.isEmpty }) { on.insert(.nearMiss) }
        if d.parts.contains(where: { !$0.symptoms.isEmpty }) { on.insert(.symptoms) }
        if d.details.keys.contains(where: { !JoinedDiveRules.isWrittenBuddy($0) && !MapSpots.keys.contains($0) }) { on.insert(.details) }
        return Panel.allCases.filter { on.contains($0) }
    }
    /// The panels that can be added by hand to this dive ("Add a panel").
    public static func addable(for d: Dive) -> [Panel] {
        let shown = Set(Panel.shown(for: d))
        return Panel.allCases.filter { !shown.contains($0) }
    }
}

/// What a freediving number is measured in.
public enum Measure { case seconds, distance, depth }

public enum Discipline: String, CaseIterable, Identifiable {
    case STA, DYN, DYNB, DNF, CWT, CWTB, CNF, FIM, VWT
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .STA: "Static apnea"; case .DYN: "Dynamic with fins"; case .DYNB: "Dynamic with bi-fins"; case .DNF: "Dynamic without fins"
        case .CWT: "Constant weight"; case .CWTB: "Constant weight bi-fins"; case .CNF: "Constant weight without fins"
        case .FIM: "Free immersion"; case .VWT: "Variable weight"
        }
    }
    public var measure: Measure {
        switch self { case .STA: .seconds; case .DYN, .DYNB, .DNF: .distance; default: .depth }
    }
    /// AIDA points for one whole unit (rules 17.4): 0.2 per second, 0.5 per metre of distance, 1 per metre of depth.
    public var aidaPointsPerUnit: Double {
        switch measure { case .seconds: 0.2; case .distance: 0.5; case .depth: 1 }
    }
    public static func of(_ raw: String) -> Discipline? { Discipline(rawValue: raw) }
}

public enum SessionKind: String, CaseIterable, Identifiable {
    case depth, pool, staticHold = "static", dry
    public var id: String { rawValue }
    public var title: String { switch self { case .depth: "Depth"; case .pool: "Pool"; case .staticHold: "Static"; case .dry: "Dry training" } }
    public var symbol: String { switch self { case .depth: "arrow.down.to.line"; case .pool: "figure.pool.swim"; case .staticHold: "timer"; case .dry: "figure.mind.and.body" } }
    public var disciplines: [Discipline] {
        switch self { case .depth: [.CWT, .CWTB, .CNF, .FIM, .VWT]; case .pool: [.DYN, .DYNB, .DNF, .STA]; case .staticHold: [.STA]; case .dry: [.STA] }
    }
}

public enum Card: String, CaseIterable, Identifiable {
    case white, yellow, red
    public var id: String { rawValue }
    public var title: String { switch self { case .white: "White card"; case .yellow: "Yellow card"; case .red: "Red card" } }
}

/// Certificates and other papers.
public enum PaperKind: String, CaseIterable, Identifiable {
    case diver, instructor, firstAid, gasBlender, boat, radio, membership, licence, insurance, medical, diploma
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .diver: "Diver certificate"; case .instructor: "Instructor rating"; case .firstAid: "First aid and oxygen"; case .gasBlender: "Gas blender"
        case .boat: "Boat licence"; case .radio: "Radio licence"; case .membership: "Club membership"; case .licence: "Competition licence"
        case .insurance: "Insurance"; case .medical: "Dive medical"; case .diploma: "Diploma"
        }
    }
    public var symbol: String {
        switch self {
        case .diver: "person.text.rectangle"; case .instructor: "graduationcap"; case .firstAid: "cross.case"; case .gasBlender: "aqi.medium"
        case .boat: "sailboat"; case .radio: "antenna.radiowaves.left.and.right"; case .membership: "person.3"; case .licence: "flag.checkered"
        case .insurance: "shield"; case .medical: "stethoscope"; case .diploma: "rosette"
        }
    }
    /// Papers that climb the certificate ladder.
    public var onLadder: Bool { self == .diver || self == .instructor }
}

public enum HighlightKind: String, CaseIterable, Identifiable {
    case exploration, book, record, first, talk, trip, teaching, person
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .exploration: "Explorations and maps"; case .book: "Books"; case .record: "Records and medals"; case .first: "Firsts and round numbers"
        case .talk: "Talks and articles"; case .trip: "Great trips"; case .teaching: "Teaching milestones"; case .person: "People who shaped my diving"
        }
    }
    public var symbol: String {
        switch self {
        case .exploration: "map"; case .book: "book"; case .record: "medal"; case .first: "star"; case .talk: "mic"
        case .trip: "airplane"; case .teaching: "graduationcap"; case .person: "person.2"
        }
    }
}

public enum ContactRole: String, CaseIterable, Identifiable {
    case buddy, teacher, student, centre, club, boat, guide
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .buddy: "Buddy"; case .teacher: "Teacher or mentor"; case .student: "Student"; case .centre: "Dive centre"
        case .club: "Club"; case .boat: "Boat"; case .guide: "Guide"
        }
    }
    public var plural: String {
        switch self {
        case .buddy: "Buddies"; case .teacher: "Teachers and mentors"; case .student: "Special students"; case .centre: "Dive centres"
        case .club: "Clubs"; case .boat: "Boats"; case .guide: "Guides"
        }
    }
    public var isPlace: Bool { self == .centre || self == .club || self == .boat }
}

public enum GearKind: String, CaseIterable, Identifiable {
    case regulator, cylinder, computer, suit, bcd, light, fins, mask, reel, camera, other
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .regulator: "Regulator"; case .cylinder: "Cylinder"; case .computer: "Dive computer"; case .suit: "Suit"; case .bcd: "Wing or jacket"
        case .light: "Light"; case .fins: "Fins"; case .mask: "Mask"; case .reel: "Reel or spool"; case .camera: "Camera"; case .other: "Other"
        }
    }
    public var symbol: String {
        switch self {
        case .regulator: "gauge.with.dots.needle.67percent"; case .cylinder: "cylinder"; case .computer: "applewatch"; case .suit: "figure.arms.open"; case .bcd: "backpack"
        case .light: "flashlight.on.fill"; case .fins: "water.waves"; case .mask: "eyeglasses"; case .reel: "circle.dotted"; case .camera: "camera"; case .other: "shippingbox"
        }
    }
}
