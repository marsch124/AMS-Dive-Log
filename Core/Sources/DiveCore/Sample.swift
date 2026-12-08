import Foundation

// Invented divers, places and dives for tests, guide pictures and the "-sample" run. 🚨 Nothing here is real.

public enum Sample {
    public static let erik = "diver_erik"
    public static let maria = "diver_maria"

    /// A fixed "now" so the sample is the same on every run.
    static let now = Date(timeIntervalSince1970: 1_796_000_000).toMillisecond

    static func meta(_ origin: String = "") -> Meta { Meta(now: now, origin: origin) }

    static func gas(_ o2: Int, _ he: Int = 0, litres: Double = 12, start: Double = 200, end: Double = 60, role: String = "back gas") -> GasUse {
        var g = GasUse(); g.o2 = o2; g.he = he; g.litres = litres; g.startBar = start; g.endBar = end; g.role = role; return g
    }
    static func part(_ diver: String, number: String, depth: Double, minutes: Double, avg: Double = 0, gases: [GasUse] = []) -> DiverPart {
        var p = DiverPart(diverID: diver); p.number = number; p.maxDepth = depth; p.minutes = minutes; p.avgDepth = avg; p.gases = gases; return p
    }
    static func dive(_ id: String, _ day: String, _ time: String, site: String, water: Water, ticks: [DiveTick] = [], parts: [DiverPart],
                     temp: Double? = nil, vis: Double? = nil, notes: String = "") -> Dive {
        var d = Dive(); d.id = id; d.meta = meta(); d.day = day; d.timeIn = time; d.siteID = site; d.water = water.rawValue
        d.ticks = ticks.map(\.rawValue); d.parts = parts; d.waterTemp = temp; d.visibility = vis; d.notes = notes
        return d
    }
    static func stop(_ depth: Double, _ minutes: Double, _ gas: String = "") -> Stop { var s = Stop(); s.depth = depth; s.minutes = minutes; s.gas = gas; return s }

    public static var data: AppData {
        var a = AppData()
        a.savedAt = now
        a.settings.templatesSeeded = true

        // Divers
        var e = Diver(); e.id = erik; e.meta = meta(); e.name = "Erik Testsson"; e.isOwner = true; e.order = 0; e.born = "1968-04-12"; e.firstDiveYear = "1991"
        e.emergency.bloodType = "A RhD positive"; e.emergency.insurance = "Example Dive Insurance"; e.emergency.insuranceNumber = "EX-000123"
        e.emergency.insurancePhone = "+00 000 000 01"; e.emergency.emergencyNumbers = "112 (Sweden)"
        var ec = EmergencyContact(); ec.name = "Maria Testsson"; ec.relation = "Wife"; ec.phone = "+00 000 000 02"; e.emergency.contacts = [ec]
        var m = Diver(); m.id = maria; m.meta = meta(); m.name = "Maria Testsson"; m.order = 1; m.born = "1970-09-03"; m.firstDiveYear = "1998"
        a.divers = [e, m]

        // Places
        func site(_ id: String, _ name: String, _ country: String, _ water: Water, lat: Double, lon: Double, depth: Double, kinds: [String], text: String) -> Site {
            var s = Site(); s.id = id; s.meta = meta(); s.name = name; s.country = country; s.water = water.rawValue; s.latitude = lat; s.longitude = lon
            s.maxDepth = depth; s.kinds = kinds; s.text = text; return s
        }
        a.sites = [
            site("site_coral", "Coral wall", "Examplia", .tropical, lat: 12.1, lon: -68.3, depth: 40, kinds: ["boat"], text: "A wall from 5 to 40 m. Go in at the buoy, drift south."),
            site("site_harbour", "Harbour wall", "Sweden", .home, lat: 58.6, lon: 16.4, depth: 22, kinds: ["shore"], text: "Easy shore dive. Parking by the pier."),
            site("site_mine", "Old mine", "Sweden", .deep, lat: 60.1, lon: 15.2, depth: 60, kinds: ["mine"], text: "Flooded mine. Line laid to 60 m. Twinset and stage."),
            site("site_lake", "Frozen lake", "Sweden", .ice, lat: 59.0, lon: 15.9, depth: 12, kinds: ["lake"], text: "Ice from January. Hole cut as a triangle."),
            site("site_pool", "Club pool", "Sweden", .pool, lat: 58.59, lon: 16.18, depth: 4, kinds: ["pool"], text: "25 m pool, 4 m deep end."),
            site("site_reef", "North reef", "Examplia", .tropical, lat: 12.3, lon: -68.4, depth: 30, kinds: ["boat"], text: "Shallow reef with a sandy channel."),
            site("site_cave", "Blue cave", "Examplia", .deep, lat: 20.3, lon: -87.4, depth: 28, kinds: ["cave"], text: "Three connected caves, mapped in the Blue cave project."),
        ]

        // People
        func person(_ id: String, _ name: String, _ roles: [ContactRole], place: String = "", note: String = "") -> Contact {
            var c = Contact(); c.id = id; c.meta = meta(); c.name = name; c.roles = roles.map(\.rawValue); c.isPlace = roles.contains { $0.isPlace }; c.place = place; c.note = note; return c
        }
        a.contacts = [
            person("person_olle", "Olle Exempel", [.buddy], note: "Mine and cave buddy since 2010."),
            person("person_ingrid", "Ingrid Exempel", [.teacher], note: "Taught my first course in 1991."),
            person("person_centre", "Example Dive Centre", [.centre], place: "Exampletown"),
            person("person_club", "Example Dive Club", [.club], place: "Norrköping"),
            person("person_boat", "M/S Example", [.boat], place: "Exampletown"),
            person("person_student", "Sam Exempel", [.student], note: "First student who became an instructor."),
        ]

        // Trips
        var t = Trip(); t.id = "trip_examplia"; t.meta = meta(); t.name = "Examplia 2026"; t.startDay = "2026-08-10"; t.endDay = "2026-08-20"
        t.place = "Exampletown"; t.country = "Examplia"; t.withIDs = [maria]; t.centreID = "person_centre"; t.boat = "M/S Example"; t.text = "Ten days of reef and wall diving."
        a.trips = [t]

        // Equipment
        func gearItem(_ id: String, _ name: String, _ kind: GearKind, bought: String, every: Int = 0, visual: Int = 0, hydro: Int = 0, last: [(String, String)] = []) -> Gear {
            var g = Gear(); g.id = id; g.meta = meta(); g.ownerID = erik; g.name = name; g.kind = kind.rawValue; g.boughtDay = bought
            g.serviceEveryMonths = every; g.visualEveryMonths = visual; g.hydroEveryMonths = hydro
            g.service = last.map { var s = ServiceNote(); s.day = $0.0; s.what = $0.1; s.by = "Example Dive Centre"; return s }
            return g
        }
        a.gear = [
            gearItem("gear_reg", "Regulator set 1", .regulator, bought: "2019-03-01", every: 12, last: [("2026-01-15", "service")]),
            gearItem("gear_twin", "Twin 2 × 12 L", .cylinder, bought: "2015-05-01", visual: 12, hydro: 60, last: [("2026-02-01", "visual test"), ("2022-02-01", "hydro test")]),
            gearItem("gear_comp", "Dive computer", .computer, bought: "2021-06-01"),
            gearItem("gear_suit", "Drysuit", .suit, bought: "2020-09-01", every: 24, last: [("2025-09-10", "service")]),
        ]

        // Sea life
        func sp(_ id: String, _ name: String, _ latin: String, _ group: String) -> Species { var s = Species(); s.id = id; s.meta = meta(); s.name = name; s.latin = latin; s.group = group; return s }
        a.species = [sp("sp_turtle", "Green turtle", "Chelonia mydas", "Reptiles"), sp("sp_cod", "Cod", "Gadus morhua", "Fish"), sp("sp_ray", "Eagle ray", "Aetobatus narinari", "Rays and sharks")]

        // Scuba dives — every water, a deco dive with a plan, dives with Maria, a thin old dive
        var d1 = dive("dive_2380", "2026-08-14", "09:40", site: "site_coral", water: .tropical, ticks: [.boat, .nitrox, .photo],
                      parts: [part(erik, number: "2380", depth: 22, minutes: 54, avg: 14, gases: [gas(32)]), part(maria, number: "612", depth: 21, minutes: 54, avg: 13, gases: [gas(32, end: 80)])],
                      temp: 27, vis: 30, notes: "Turtle at the buoy. Mild current to the south.")
        d1.tripID = "trip_examplia"; d1.speciesIDs = ["sp_turtle", "sp_ray"]; d1.buddyIDs = []; d1.centreID = "person_centre"; d1.boat = "M/S Example"
        d1.parts[0].equipmentIDs = ["gear_reg", "gear_comp"]
        var d2 = dive("dive_2379", "2026-06-02", "18:10", site: "site_harbour", water: .home, ticks: [.drysuit],
                      parts: [part(erik, number: "2379", depth: 18, minutes: 41, avg: 11, gases: [gas(21, end: 90)])], temp: 9, vis: 6, notes: "Kvällsdyk vid piren. Mycket torsk.")
        d2.speciesIDs = ["sp_cod"]; d2.parts[0].equipmentIDs = ["gear_reg", "gear_suit", "gear_comp"]
        var d3 = dive("dive_2378", "2026-04-18", "11:00", site: "site_mine", water: .deep, ticks: [.deco, .trimix, .cave, .drysuit],
                      parts: [part(erik, number: "2378", depth: 46, minutes: 72, avg: 28, gases: [gas(18, 45, litres: 24, start: 220, end: 90), gas(50, litres: 7, start: 200, end: 120, role: "deco")])],
                      temp: 4, vis: 25, notes: "Level 3 to the pump room.")
        d3.buddyIDs = ["person_olle"]; d3.lineUsed = "Main line, jump at arrow 12"
        d3.plan.maxDepth = 45; d3.plan.bottomMinutes = 25; d3.plan.runtimeMinutes = 70; d3.plan.gases = [gas(18, 45, litres: 24, start: 220, end: 100), gas(50, litres: 7, start: 200, end: 110, role: "deco")]
        d3.plan.stops = [stop(21, 3, "EAN50"), stop(12, 6, "EAN50"), stop(6, 18, "EAN50")]
        d3.parts[0].stops = [stop(21, 3, "EAN50"), stop(12, 7, "EAN50"), stop(6, 20, "EAN50")]
        d3.parts[0].pulseBefore = 62; d3.parts[0].pulseAfter = 71; d3.parts[0].oxygenBefore = 98; d3.parts[0].oxygenAfter = 97
        d3.parts[0].equipmentIDs = ["gear_reg", "gear_twin", "gear_suit", "gear_comp"]
        d3.notesPlanned = "Bottom 25 min at 45 m, turn at 150 bar."; d3.notesPerformed = "Two minutes longer on the 6 m stop."
        let d4 = dive("dive_2377", "2026-02-07", "10:30", site: "site_lake", water: .ice, ticks: [.drysuit],
                      parts: [part(erik, number: "2377", depth: 9, minutes: 28, avg: 6, gases: [gas(21, end: 120)]), part(maria, number: "611", depth: 9, minutes: 28, avg: 6, gases: [gas(21, end: 130)])],
                      temp: 2, vis: 12, notes: "Ice 35 cm. Line tender on the surface.")
        var d4b = d4; d4b.iceThicknessCm = 35; d4b.iceNotes = "Triangle hole, 2 m sides."
        let d5 = dive("dive_2376", "2026-01-20", "19:00", site: "site_pool", water: .pool, ticks: [.teaching],
                      parts: [part(erik, number: "2376", depth: 4, minutes: 35, gases: [gas(21, end: 150)])], temp: 27)
        var d5b = d5; d5b.teachingCourse = "Refresher evening"; d5b.teachingStudents = 4; d5b.teachingRole = "Instructor"
        var d6 = dive("dive_2012", "2012-12-07", "10:15", site: "site_reef", water: .tropical, ticks: [.boat],
                      parts: [part(erik, number: "1412", depth: 27, minutes: 51, avg: 16, gases: [gas(21, end: 50)]), part(maria, number: "140", depth: 26, minutes: 51, gases: [gas(21, end: 70)])],
                      temp: 28, vis: 25, notes: "North reef with Maria.")
        d6.meta.origin = "logbook"
        var d7 = dive("dive_cave", "2013-03-02", "09:00", site: "site_cave", water: .deep, ticks: [.cave],
                      parts: [part(erik, number: "1451", depth: 24, minutes: 95, avg: 15, gases: [gas(32, litres: 24, start: 210, end: 80)]), part(maria, number: "171", depth: 24, minutes: 95, gases: [gas(32, litres: 24, start: 210, end: 95)])],
                      temp: 25, vis: 60, notes: "Survey dive, stations 14 to 31.")
        d7.buddyIDs = ["person_olle"]
        d7.details = [MapSpots.spotKey: "0.6200, 0.4000", MapSpots.placeKey: "Blue Hall"]
        var d8 = Dive(); d8.id = "dive_first"; d8.meta = meta("logbook"); d8.day = "1991"; d8.siteName = ""; d8.water = Water.home.rawValue
        d8.parts = [part(erik, number: "1", depth: 0, minutes: 0)]; d8.meta.toCheck = ["day"]
        var d9 = dive("dive_1998", "1998-07-11", "", site: "site_harbour", water: .home, parts: [part(erik, number: "310", depth: 15, minutes: 38), part(maria, number: "1", depth: 12, minutes: 30)])
        d9.meta.origin = "logbook"
        a.dives = [d1, d2, d3, d4b, d5b, d6, d7, d8, d9]

        // Freediving
        func fd(_ dis: Discipline, depth: Double = 0, distance: Double = 0, seconds: Double = 0, unclean: Bool = false, event: String = "") -> FreeDive {
            var f = FreeDive(); f.discipline = dis.rawValue; f.depth = depth; f.distance = distance; f.seconds = seconds; f.unclean = unclean; f.event = event
            f.equalising = 4; f.mind = 4; f.body = 3; return f
        }
        func session(_ id: String, _ day: String, _ kind: SessionKind, site: String, water: Water, dives: [FreeDive], notes: String = "") -> FreeSession {
            var s = FreeSession(); s.id = id; s.meta = meta(); s.diverID = erik; s.day = day; s.kind = kind.rawValue; s.siteID = site; s.water = water.rawValue
            s.dives = dives; s.notes = notes; s.readiness.sleep = 4; s.readiness.food = 3; s.readiness.body = 4; s.readiness.mind = 4; return s
        }
        a.sessions = [
            session("free_1", "2026-07-05", .depth, site: "site_harbour", water: .home, dives: [fd(.FIM, depth: 18, seconds: 70), fd(.CWT, depth: 24, seconds: 85), fd(.CWT, depth: 27, seconds: 95, unclean: true)], notes: "Line at the outer buoy."),
            session("free_2", "2026-05-12", .pool, site: "site_pool", water: .pool, dives: [fd(.DYN, distance: 75, seconds: 80), fd(.DYN, distance: 100, seconds: 110), fd(.DNF, distance: 60, seconds: 85)]),
            session("free_3", "2026-03-03", .staticHold, site: "site_pool", water: .pool, dives: [fd(.STA, seconds: 180), fd(.STA, seconds: 250), fd(.STA, seconds: 312)]),
            session("free_4", "2026-02-20", .dry, site: "", water: .pool, dives: [fd(.STA, seconds: 150), fd(.STA, seconds: 165)], notes: "Dry table on the sofa."),
        ]
        var comp = Competition(); comp.id = "comp_1"; comp.meta = meta(); comp.name = "Example Pool Cup"; comp.startDay = "2025-11-08"; comp.endDay = "2025-11-09"
        comp.place = "Norrköping"; comp.rules = "AIDA"; comp.rulesVersion = "17.4"; comp.roles = ["athlete", "organiser"]
        var s1 = CompStart(); s1.diverID = erik; s1.day = "2025-11-08"; s1.discipline = "STA"; s1.announced = 270; s1.reached = 296; s1.card = "white"; s1.points = 59.2; s1.place = 3
        var s2 = CompStart(); s2.diverID = erik; s2.day = "2025-11-09"; s2.discipline = "DYN"; s2.announced = 100; s2.reached = 96; s2.card = "yellow"; s2.penalties = ["Under announced": 4]; s2.points = 44; s2.place = 5
        comp.starts = [s1, s2]
        a.competitions = [comp]
        var plan = TrainingPlan(); plan.id = "plan_1"; plan.meta = meta(); plan.diverID = erik; plan.name = "Spring static block"; plan.goal = "5:30 static"; plan.startDay = "2026-03-02"
        func week(_ title: String, _ goal: String, _ rows: [(Int, String, Bool)]) -> PlanWeek {
            var w = PlanWeek(); w.title = title; w.goal = goal
            w.sessions = rows.map { var p = PlannedSession(); p.weekday = $0.0; p.what = $0.1; p.done = $0.2; return p }; return w
        }
        plan.weeks = [week("Week 1", "Base", [(1, "CO2 table, dry", true), (3, "Pool: 3 × static", true), (6, "Stretching", false)]),
                      week("Week 2", "Build", [(1, "O2 table, dry", false), (3, "Pool: max static", false)])]
        a.plans = [plan]

        // Certificates, courses, career
        func cert(_ id: String, _ diver: String, _ kind: PaperKind, _ agency: String, _ title: String, _ day: String, step: Int = 0, expiry: String = "", number: String = "") -> Certificate {
            var c = Certificate(); c.id = id; c.meta = meta(); c.diverID = diver; c.kind = kind.rawValue; c.agency = agency; c.title = title; c.issueDay = day
            c.step = step; c.expiryDay = expiry; c.number = number; c.centre = "Example Dive Centre"; return c
        }
        a.certificates = [
            cert("cert_ow", erik, .diver, "PADI", "Open Water Diver", "1991-06-20", step: 1, number: "EX-0001"),
            cert("cert_aow", erik, .diver, "PADI", "Advanced Open Water Diver", "1992-08-02", step: 2, number: "EX-0002"),
            cert("cert_rescue", erik, .diver, "PADI", "Rescue Diver", "1994-05-15", step: 3, number: "EX-0003"),
            cert("cert_dm", erik, .diver, "PADI", "Divemaster", "1998-09-01", step: 4, number: "EX-0004"),
            cert("cert_owsi", erik, .instructor, "PADI", "Open Water Scuba Instructor", "2001-04-10", step: 5, number: "EX-0005"),
            cert("cert_trimix", erik, .diver, "IANTD", "Normoxic Trimix Diver", "2012-10-06", step: 6, number: "EX-0006"),
            cert("cert_cave", erik, .diver, "NSS-CDS", "Full Cave Diver", "2011-02-18", step: 7, number: "EX-0007"),
            cert("cert_efr", erik, .firstAid, "EFR", "First aid and oxygen provider", "2025-03-01", expiry: "2027-03-01"),
            cert("cert_ins", erik, .insurance, "Example Dive Insurance", "Dive accident insurance", "2026-01-01", expiry: "2026-12-31", number: "EX-000123"),
            cert("cert_club", erik, .membership, "Example Dive Club", "Membership 2026", "2026-01-01", expiry: "2026-12-31"),
            cert("cert_m_ow", maria, .diver, "PADI", "Open Water Diver", "1998-07-12", step: 1, number: "EX-1001"),
            cert("cert_m_aow", maria, .diver, "PADI", "Advanced Open Water Diver", "2000-06-03", step: 2, number: "EX-1002"),
        ]
        var co = CourseTaken(); co.id = "course_trimix"; co.meta = meta(); co.diverID = erik; co.title = "Normoxic Trimix"; co.agency = "IANTD"; co.startDay = "2012-10-01"; co.endDay = "2012-10-06"
        co.teacher = "Ingrid Exempel"; co.teacherID = "person_ingrid"; co.place = "Old mine"; co.certificateID = "cert_trimix"; co.notes = "Six dives, the deepest to 60 m."
        a.courses = [co]
        func career(_ id: String, _ kind: String, _ day: String, _ title: String, level: String = "", students: Int = 0, certs: Int = 0, text: String = "") -> CareerEntry {
            var c = CareerEntry(); c.id = id; c.meta = meta(); c.diverID = erik; c.kind = kind; c.day = day; c.title = title; c.agency = "PADI"; c.level = level
            c.students = students; c.certifications = certs; c.text = text; return c
        }
        a.career = [
            career("career_m1", "milestone", "2001-04-10", "Became an instructor", text: "Instructor exam passed in Exampletown."),
            career("career_n1", "numbers", "2001", "Year 2001", level: "Open Water Diver", students: 46, certs: 41),
            career("career_n2", "numbers", "2002", "Year 2002", level: "Open Water Diver", students: 88, certs: 80),
            career("career_n3", "numbers", "2003", "Year 2003", level: "Rescue Diver", students: 32, certs: 30),
            career("career_m2", "milestone", "2008-06-01", "Student number 1 000", text: "A summer course at the Harbour wall."),
        ]

        // Highlights
        var h1 = Highlight(); h1.id = "hl_cave"; h1.meta = meta(); h1.kind = HighlightKind.exploration.rawValue; h1.title = "The Blue cave project"; h1.subtitle = "Three caves mapped, 2012–2013"
        h1.day = "2013"; h1.story = "Two winters of survey dives with Maria and Olle. 4 200 m of line, 310 stations, one printed map."; h1.diveIDs = ["dive_cave"]; h1.contactIDs = ["person_olle"]; h1.siteIDs = ["site_cave"]; h1.order = 0
        var h2 = Highlight(); h2.id = "hl_book"; h2.meta = meta(); h2.kind = HighlightKind.book.rawValue; h2.title = "The Blue Cave Book"; h2.subtitle = "By Maria and Erik Testsson"; h2.day = "2014"
        h2.story = "The story of the project, with the map as a fold-out."; h2.order = 1
        var h3 = Highlight(); h3.id = "hl_1000"; h3.meta = meta(); h3.kind = HighlightKind.teaching.rawValue; h3.title = "Student number 1 000"; h3.day = "2008-06-01"; h3.story = "Seven years after the instructor exam."; h3.order = 2
        a.highlights = [h1, h2, h3]

        // Planning
        var tpl = ChecklistTemplate(); tpl.id = "tpl_scuba"; tpl.meta = meta(); tpl.name = "Technical dive day"; tpl.section = "scuba"
        func list(_ title: String, _ items: [String]) -> Checklist { var c = Checklist(); c.title = title; c.items = items.map { ChecklistItem($0) }; return c }
        tpl.checklists = [list("One week before", ["Book gas fills", "Check the weather outlook"]), list("Two days before", ["Analyse and mark cylinders", "Plan the dive with the team"]),
                          list("One day before", ["Pack the car", "Print the deco plan"]), list("Charging", ["Primary light", "Backup lights", "Dive computer", "Heating vest"]),
                          list("On site before", ["Bubble check", "Bail-out plan said aloud"]), list("After the dive", ["Rinse equipment", "Log the dive", "Sign the logbook"])]
        func row(_ time: String, _ what: String) -> ScheduleRow { var r = ScheduleRow(); r.time = time; r.what = what; return r }
        tpl.schedule = [row("07:00", "Leave home"), row("09:30", "On site, set up"), row("11:00", "In the water"), row("13:00", "Lunch")]
        a.templates = [tpl]
        var ev = PlanEvent(); ev.id = "ev_1"; ev.meta = meta(); ev.title = "Old mine, level 4"; ev.day = "2026-12-19"; ev.siteID = "site_mine"; ev.diverIDs = [erik]
        ev.checklists = tpl.checklists; ev.checklists[0].items[0].done = true; ev.schedule = tpl.schedule; ev.gasPlan = "Back gas 18/45 in the twin, EAN50 in a 7 L stage."
        ev.divePlan.maxDepth = 55; ev.divePlan.bottomMinutes = 20; ev.divePlan.runtimeMinutes = 75; ev.divePlan.stops = [stop(21, 3, "EAN50"), stop(12, 8, "EAN50"), stop(6, 22, "EAN50")]
        a.events = [ev]

        // Reminders, medical, an old logbook waiting to be typed
        var r = Reminder(); r.id = "rem_1"; r.meta = meta(); r.diverID = erik; r.title = "Renew competition licence"; r.kind = "licence"; r.dueDay = "2027-01-15"; r.repeatMonths = 12
        a.reminders = [r]
        var med = MedicalNote(); med.id = "med_1"; med.meta = meta(); med.diverID = erik; med.kind = "exam"; med.day = "2026-03-10"; med.title = "Dive medical"; med.doctor = "Dr Exempel"; med.validUntil = "2027-03-10"
        a.medical = [med]
        var b = ScanBook(); b.id = "book_1"; b.meta = meta(); b.diverID = erik; b.title = "Logbook 5 (2012–2013)"; b.pages = 40; b.firstNumber = "1400"; b.lastNumber = "1479"
        b.firstDay = "2012-11-20"; b.lastDay = "2013-04-02"; b.pagesDone = [1, 2, 3]; b.lastPage = 4
        a.books = [b]
        // The sample dives typed from that book point to their page.
        if let i = a.dives.firstIndex(where: { $0.id == "dive_2012" }) { a.dives[i].scan.bookID = "book_1"; a.dives[i].scan.page = 2 }
        return a
    }
}
