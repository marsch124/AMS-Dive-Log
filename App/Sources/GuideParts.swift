import SwiftUI

// The parts of "How it works". One table: key, title, symbol and a few one-sentence lines.
// A part's picture is the asset "guide-<key>" in the asset catalog; without it the part shows no picture and no gap.
// The numbered circles drawn on a picture come from ONE table (`GuideCircles.table`, below), at fractional positions
// (x and y from 0 to 1, from the top left of the picture). A part with no circles shows its lines without numbers.

struct GuidePart: Identifiable {
    let key: String
    let title: String
    let symbol: String
    let lines: [String]
    var id: String { key }
    var pictureName: String { "guide-\(key)" }
}

struct GuideCircle: Identifiable {
    let n: Int
    let x: Double
    let y: Double
    var id: Int { n }
}

enum GuideCircles {
    /// part key -> circles, numbered 1, 2, 3 ... to match the lines of that part. Empty until the pictures exist.
    static let table: [String: [GuideCircle]] = [
        "board": [GuideCircle(n: 1, x: 0.5, y: 0.43), GuideCircle(n: 2, x: 0.96, y: 0.354), GuideCircle(n: 3, x: 0.04, y: 0.80), GuideCircle(n: 4, x: 0.5, y: 0.146), GuideCircle(n: 5, x: 0.25, y: 0.28), GuideCircle(n: 6, x: 0.5, y: 0.927)], "logdive": [], "scubalist": [], "divepage": [], "logmore": [], "books": [], "free": [], "bests": [],
        "highlights": [], "sites": [], "life": [], "people": [], "trips": [], "certificates": [], "career": [],
        "equipment": [], "planning": [], "due": [], "numbers": [], "print": [], "medical": [], "import": [], "settings": [],
    ]
}

enum GuideParts {
    static let all: [GuidePart] = [
        GuidePart(key: "board", title: "The board", symbol: "square.grid.2x2", lines: [
            "The board is the first page: one full-colour tile for each part, every part in its own colour.",
            "Press and hold a tile, then drag it, to put the tiles in your own order.",
            "Settings can hide a tile you do not use.",
            "Dives and \"With <partner>\" show the logbook of one diver or of the other.",
            "\"On this day\" shows up only when you dived on this day in an earlier year.",
            "Two big buttons at the bottom: Log a dive (royal blue) and Log freediving (pink).",
            "On an iPad and a Mac the tiles sit in a list at the side.",
        ]),
        GuidePart(key: "logdive", title: "Logging a scuba dive", symbol: "square.and.pencil", lines: [
            "Press Log a dive (royal blue). A new dive starts from your last dive in the same water.",
            "Place, water, ticks, buddies, guide, centre and boat are copied; so are each diver's gases, suit, weights and equipment.",
            "The dive number is the highest number you wrote, plus one.",
            "Pick the water first: the form starts again from your last dive in that water, as long as you have not typed yet.",
            "Ticks (decompression, trimix, nitrox, wreck, cave or mine, night, drift, boat, liveaboard, teaching, photo, altitude, drysuit) open the panels that belong to them.",
            "Under \"Add more\" you find every other panel; a panel with something in it always stays open.",
            "Pick a quick gas (Air, EAN32, EAN36, EAN40, EAN50, Oxygen, Tx 21/35, Tx 18/45, Tx 10/70) or type the mix.",
            "Calculated lines (MOD, pO2, END, air use, OTU) carry the mark \"calculated\".",
            "Only the air use can be typed over by hand.",
            "Switch on \"<Partner> dived too\" to log the second diver; depth, time, stops and gas are copied from the first diver.",
            "Cancel leaves the dive as it was; Save (or Command-Return on the Mac) keeps it.",
        ]),
        GuidePart(key: "logmore", title: "More ways to log", symbol: "camera", lines: [
            "Photo of wet notes: the phone reads the page and fills only empty fields; each is marked \"To check\".",
            "Photos from this day: pick the photos of the day and press Keep.",
            "Draw a sketch with a finger or a pencil (a mouse on the Mac).",
            "Signatures of others: a buddy or an instructor signs on the screen.",
            "Near miss and \"Unwell after the dive\" are private notes; they are never printed unless you ask.",
            "Star this dive puts a golden star on it by hand.",
        ]),
        GuidePart(key: "scubalist", title: "The scuba logbook", symbol: "water.waves", lines: [
            "Dives are grouped by year, newest first.",
            "The switch at the top shows the dives of one diver, of the other, or of both.",
            "Search finds place, country, boat, wreck, notes, names of buddies, guides and centres, numbers and suits; every word must fit.",
            "\"Filter by water and tick\": a dive must have ANY of the waters you pick, and EVERY tick you pick.",
            "The count line says how many dives there are, how many are shown and how many are yours.",
            "Each row shows the water dot, the star, \"To check\" and how complete the dive is.",
            "Where the number you wrote and the count by date differ, both show: \"412 (410 by date)\".",
        ]),
        GuidePart(key: "divepage", title: "A dive's page", symbol: "doc.text", lines: [
            "A photo stands on top; without one, a band in the colour of the water.",
            "The head card holds the date, the place, depth and time.",
            "Each diver has a side; the plan stands beside what happened.",
            "A card \"To check\" lists what is still a best guess; press Checked when you have looked.",
            "\"First seen on this dive\" lists sea life you saw here for the first time.",
            "A star explains itself: \"Why this dive has a star\".",
            "The completeness card says what is still missing.",
            "Change (Command-E), Print or share, and Remove (with Undo for a moment) sit in the top bar.",
        ]),
        GuidePart(key: "books", title: "Old logbooks", symbol: "books.vertical", lines: [
            "Add a scanned paper logbook as a PDF (on the Mac you can drop the file on the page).",
            "Books are grouped by diver and can be dragged into your order.",
            "Open a book: the scanned page is above (iPhone) or at the left (wide screens), the form for typing beside it.",
            "A step button goes page by page; \"Mark page done\" ticks the page; \"Next page not done\" jumps ahead.",
            "A new dive on the next page keeps day, place, trip, ticks, buddies and gases, and the number goes on by one.",
            "The tab \"To check\" lists the dives that still need a look.",
            "Mac keys: Option-Command with the left or right arrow, down arrow and Return.",
            "The total line reads for example \"2 of 5 books finished · 140 dives typed\".",
            "Remove this logbook keeps the dives you typed.",
        ]),
        GuidePart(key: "free", title: "Freediving", symbol: "figure.pool.swim", lines: [
            "Four buttons: Sessions, Personal bests, Competitions and Training plans.",
            "A session is of a kind: depth, pool, static or dry; filter by kind and by diver.",
            "Readiness holds four marks from 1 to 5 and a note.",
            "Each dive of a session has a discipline, a value, quick marks, the first contractions, \"Not clean\", an event and a note.",
            "The disciplines are STA, DYN, DYNB, DNF, CWT, CWTB, CNF, FIM and VWT.",
            "A blackout or loss of motor control is a private fact; it makes one calm reminder to look back at the session, by default the next day.",
            "Competitions: your role is Athlete, Organiser, Judge or Safety diver; rules AIDA, CMAS, the Swedish federation or Club.",
            "Points are calculated from the result and the cards; you can change them by hand, and then they say \"changed by hand\".",
        ]),
        GuidePart(key: "bests", title: "Personal bests and plans", symbol: "trophy", lines: [
            "Personal bests come in three lists: every dive, clean training and competition.",
            "Every dive: any training dive without an event.",
            "Clean training: the same, without the dives marked \"Not clean\".",
            "Competition: only starts with a white card and a result above zero.",
            "Dry sessions never count.",
            "A training plan has weeks and days; each day has a Done chip.",
            "\"Log this session\" opens a session already filled from the plan, and marks the day done once saved.",
            "Cancel on such a session removes the draft.",
        ]),
        GuidePart(key: "highlights", title: "Highlights", symbol: "sparkles", lines: [
            "Highlights are the stories of your diving: a trip, a record, a course, an expedition.",
            "A story page has a map, a PDF book, a journal, photos and video, dives, sessions, people and links.",
            "Under \"Stars\" every starred dive is listed by itself.",
            "Add (Option-Command-N on the Mac) starts a new highlight.",
        ]),
        GuidePart(key: "sites", title: "Dive sites", symbol: "mappin.and.ellipse", lines: [
            "List or Map: on the map each pin has the colour of the water of that site.",
            "A site has a name, a country, a kind (shore, boat, pool, quarry, mine, cave, lake or wreck) and notes.",
            "A site's page shows your dives there and can be printed.",
        ]),
        GuidePart(key: "life", title: "Sea life", symbol: "fish", lines: [
            "A list of every species you have written down, with search and a sort.",
            "Groups: fish, rays and sharks, reptiles, mammals, invertebrates, corals and plants, other.",
            "A dive page says which species you saw there for the first time.",
        ]),
        GuidePart(key: "people", title: "People", symbol: "person.2", lines: [
            "Buddies, guides, instructors, students and centres in one list, grouped by role.",
            "A person can have more than one role: pick the chips.",
            "A person is picked in a dive from a list; nobody has to be typed twice.",
        ]),
        GuidePart(key: "trips", title: "Trips", symbol: "airplane", lines: [
            "A trip has a first and a last day.",
            "\"Add the dives between these days\" puts your dives of those days into the trip.",
        ]),
        GuidePart(key: "certificates", title: "Certificates", symbol: "rosette", lines: [
            "Four ladders: Diver levels, Professional levels, Technical and Freediving.",
            "Ladder, Wall or List shows the same papers in three ways; a switch shows one diver or the other.",
            "The kind of a certificate is guessed from the words of its title.",
            "A certificate is valid through the last day of its expiry date.",
            "Papers are grouped: Diving certificates, Instructor ratings, Other papers.",
            "Courses taken name the teacher and the certificate they led to.",
            "Print certificates puts them on a page.",
        ]),
        GuidePart(key: "career", title: "Instructor career", symbol: "graduationcap", lines: [
            "Big numbers at the top: students, certifications, years teaching.",
            "Below them: how many by level and by year, as a chart.",
            "A timeline lists what you typed: Courses taught, Worked at, Milestone.",
            "Every line is typed by you; nothing is added by itself.",
            "Print career makes the instructor record as a page.",
        ]),
        GuidePart(key: "equipment", title: "Equipment", symbol: "wrench.and.screwdriver", lines: [
            "Gear is grouped by kind; each piece shows its use and its next day.",
            "The next service, visual or hydro day is the last note of that kind (or the day bought) plus the months you set.",
            "A service note holds a cost and papers.",
            "Retire a piece when you stop using it; it stays in your records.",
        ]),
        GuidePart(key: "planning", title: "Planning and checklists", symbol: "checklist", lines: [
            "Plans are listed as coming and past.",
            "A dive plan and a gas plan: gas need is air use times bar times minutes, with the ascent at 9 metres a minute and stops at their own pressure.",
            "No reserve is added; the gas plan is for your log, not a promise.",
            "\"Write the calculation into the note\" copies the figures into the plan.",
            "Checklists are grouped by the days before; a tick means done.",
            "There are also a schedule, a charging list and to-dos for after the dive.",
            "Templates start you with \"Dive day\" or \"Freediving day\".",
            "\"Log this dive\" turns a plan into a dive.",
        ]),
        GuidePart(key: "due", title: "Due soon", symbol: "bell", lines: [
            "Three groups: Overdue (before today), Next 60 days, Later.",
            "A reminder has a Done button; a repeating reminder moves to its next day.",
            "Remind me: a notice a number of days before, on this device only.",
            "Medical and insurance reminders say only \"A reminder from Dive Log\" on the lock screen.",
        ]),
        GuidePart(key: "numbers", title: "Numbers and records", symbol: "chart.bar", lines: [
            "One calm sentence stands above each chart.",
            "Dives by year, with years without a dive shown as empty.",
            "Depth bands: 0 to 10, 10 to 20, 20 to 30, 30 to 40, 40 to 60, 60 and deeper (the lower end belongs to the band).",
            "By water: each bar has the colour of its water; the other charts have their own colours.",
            "Top lists (sites, countries, buddies) are numbered 1, 2, 3.",
            "Records: deepest, longest, coldest water, warmest water.",
            "Top 8 sites, top 6 countries, top 6 buddies.",
        ]),
        GuidePart(key: "print", title: "Print or share", symbol: "printer", lines: [
            "A dive, a highlight, a site, certificates and the instructor record each have a Print or share button.",
            "Two looks: \"Logbook page\" and \"Plain\".",
            "The paper is A4 with dark ink on white.",
            "Share makes a PDF; Print sends it to a printer.",
        ]),
        GuidePart(key: "medical", title: "Medical and emergency", symbol: "cross.case", lines: [
            "The emergency card is always open: numbers you can call with one tap.",
            "The medical notes are locked with the device's own unlock (face, finger or code).",
            "They lock again when the app leaves the front.",
            "A device without any lock opens them with a note saying so.",
        ]),
        GuidePart(key: "import", title: "Import", symbol: "square.and.arrow.down", lines: [
            "Files to import: record files in the app's own format, from the Import folder or chosen by you.",
            "Each record is new, updated, the same, kept (you changed it here) or skipped.",
            "A folder \"<file name> files\" beside the file brings its scans and pictures along.",
            "Dive computer files (UDDF and Shearwater CSV) are matched to a dive by day and start time within 30 minutes.",
            "Without a time, depth and minutes are used; when it is not clear, you choose Join, Make new dive or Leave out.",
            "Only empty fields are filled; the depth curve is drawn on the dive page.",
            "A file can also say a dive is gone: it is removed only if it came from an import and you never changed it.",
            "A file that changed since it was listed is read again.",
            "AMS Apnea sessions come in as static sessions with their holds; a second import adds nothing.",
            "Earlier imports lists every import that was done.",
        ]),
        GuidePart(key: "settings", title: "Settings and safety copies", symbol: "gearshape", lines: [
            "The two divers: who you are, and who the other diver is.",
            "Sync and storage: the data lives in iCloud; every device keeps its own full copy as well.",
            "Make a copy writes a safety copy; \"Prove a copy\" reads one back byte for byte.",
            "A copy is also made once a day; the last 60 daily copies are kept.",
            "Put back from this copy: first a copy of today is made, then the old state returns.",
            "The change log lists who changed what and when.",
            "The board: hide the tiles you do not use.",
            "A device whose app is older than the data stays read-only: \"Update this device first.\"",
        ]),
        GuidePart(key: "keys", title: "The keys on the Mac", symbol: "command", lines: [
            "Command-N: log a scuba dive. Shift-Command-N: log a freediving session.",
            "Option-Command-N: add a new item in the list you are looking at.",
            "Command-E: change this dive. Command-Return: save. Escape: cancel.",
            "Command-S: save in the form beside a scanned page.",
            "Option-Command with arrows and Return: move through the pages of an old logbook.",
            "Shift-Command-?: the window with all keys.",
        ]),
        GuidePart(key: "widget", title: "The Log a dive button", symbol: "rectangle.on.rectangle", lines: [
            "Add the Log a dive widget to the home screen of the iPhone.",
            "Small: one button. Medium: two buttons, Log a dive and Log freediving.",
            "The lock screen has a round and a wide version.",
            "A tap opens the form for a new dive at once.",
        ]),
    ]
}
