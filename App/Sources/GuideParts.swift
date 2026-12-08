import SwiftUI

// The parts of "How it works". One table: key, title, symbol and a few one-sentence lines.
// A part's picture is the asset "guide-<key>" in the asset catalog, and a second one "guide-<key>-2" when one picture cannot show every line;
// without them the part shows no picture and no gap.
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
    /// picture key -> circles, numbered 1, 2, 3 ... to match the lines of that part. "<key>-2" is the second picture of a part;
    /// its circles go on where the first picture stops. Every line of a part with a picture has its own circle.
    static let table: [String: [GuideCircle]] = [
        "board": [GuideCircle(n: 1, x: 0.5, y: 0.43), GuideCircle(n: 2, x: 0.96, y: 0.3), GuideCircle(n: 3, x: 0.04, y: 0.74), GuideCircle(n: 4, x: 0.5, y: 0.17), GuideCircle(n: 5, x: 0.4, y: 0.225), GuideCircle(n: 6, x: 0.5, y: 0.927), GuideCircle(n: 7, x: 0.03, y: 0.085), GuideCircle(n: 8, x: 0.3, y: 0.345)],
        "logdive": [GuideCircle(n: 1, x: 0.660, y: 0.078), GuideCircle(n: 2, x: 0.902, y: 0.453), GuideCircle(n: 3, x: 0.357, y: 0.950), GuideCircle(n: 4, x: 0.720, y: 0.345), GuideCircle(n: 5, x: 0.960, y: 0.515), GuideCircle(n: 6, x: 0.839, y: 0.780), GuideCircle(n: 7, x: 0.760, y: 0.078)],
        "scubalist": [GuideCircle(n: 1, x: 0.450, y: 0.273), GuideCircle(n: 2, x: 0.589, y: 0.123), GuideCircle(n: 3, x: 0.857, y: 0.172), GuideCircle(n: 4, x: 0.585, y: 0.222), GuideCircle(n: 5, x: 0.785, y: 0.222), GuideCircle(n: 6, x: 0.660, y: 0.715), GuideCircle(n: 7, x: 0.598, y: 0.318)],
        "divepage": [GuideCircle(n: 1, x: 0.640, y: 0.190), GuideCircle(n: 2, x: 0.536, y: 0.316), GuideCircle(n: 3, x: 0.339, y: 0.598), GuideCircle(n: 4, x: 0.690, y: 0.081)],
        "books": [GuideCircle(n: 1, x: 0.870, y: 0.190), GuideCircle(n: 2, x: 0.910, y: 0.137), GuideCircle(n: 3, x: 0.470, y: 0.249), GuideCircle(n: 4, x: 0.730, y: 0.303)],
        "free": [GuideCircle(n: 1, x: 0.500, y: 0.154), GuideCircle(n: 2, x: 0.920, y: 0.305), GuideCircle(n: 3, x: 0.550, y: 0.526), GuideCircle(n: 4, x: 0.393, y: 0.182)],
        "bests": [GuideCircle(n: 1, x: 0.973, y: 0.127), GuideCircle(n: 2, x: 0.536, y: 0.305), GuideCircle(n: 3, x: 0.589, y: 0.816)],
        "highlights": [GuideCircle(n: 1, x: 0.66, y: 0.05), GuideCircle(n: 2, x: 0.4, y: 0.165), GuideCircle(n: 3, x: 0.72, y: 0.295), GuideCircle(n: 4, x: 0.3, y: 0.865), GuideCircle(n: 5, x: 0.82, y: 0.119)],
        "highlights-2": [GuideCircle(n: 6, x: 0.74, y: 0.165), GuideCircle(n: 7, x: 0.45, y: 0.53), GuideCircle(n: 8, x: 0.53, y: 0.725), GuideCircle(n: 9, x: 0.7, y: 0.876), GuideCircle(n: 10, x: 0.48, y: 0.925)],
        "highlights-3": [GuideCircle(n: 11, x: 0.73, y: 0.365), GuideCircle(n: 12, x: 0.18, y: 0.629), GuideCircle(n: 13, x: 0.62, y: 0.897), GuideCircle(n: 14, x: 0.30, y: 0.44), GuideCircle(n: 15, x: 0.08, y: 0.30), GuideCircle(n: 16, x: 0.93, y: 0.505)],
        "sites": [GuideCircle(n: 1, x: 0.500, y: 0.179), GuideCircle(n: 2, x: 0.839, y: 0.353), GuideCircle(n: 3, x: 0.620, y: 0.667)],
        "life": [GuideCircle(n: 1, x: 0.955, y: 0.198), GuideCircle(n: 2, x: 0.060, y: 0.366), GuideCircle(n: 3, x: 0.893, y: 0.372)],
        "people": [GuideCircle(n: 1, x: 0.304, y: 0.251), GuideCircle(n: 2, x: 0.384, y: 0.312), GuideCircle(n: 3, x: 0.800, y: 0.287)],
        "trips": [GuideCircle(n: 1, x: 0.240, y: 0.290), GuideCircle(n: 2, x: 0.714, y: 0.304)],
        "certificates": [GuideCircle(n: 1, x: 0.384, y: 0.280), GuideCircle(n: 2, x: 0.655, y: 0.169), GuideCircle(n: 3, x: 0.750, y: 0.315), GuideCircle(n: 4, x: 0.589, y: 0.834), GuideCircle(n: 5, x: 0.929, y: 0.084)],
        "career": [GuideCircle(n: 1, x: 0.455, y: 0.198), GuideCircle(n: 2, x: 0.786, y: 0.650), GuideCircle(n: 3, x: 0.348, y: 0.809), GuideCircle(n: 4, x: 0.970, y: 0.764), GuideCircle(n: 5, x: 0.929, y: 0.086)],
        "equipment": [GuideCircle(n: 1, x: 0.357, y: 0.186), GuideCircle(n: 2, x: 0.650, y: 0.290)],
        "planning": [GuideCircle(n: 1, x: 0.286, y: 0.177), GuideCircle(n: 2, x: 0.536, y: 0.217), GuideCircle(n: 3, x: 0.440, y: 0.348), GuideCircle(n: 4, x: 0.536, y: 0.399)],
        "due": [GuideCircle(n: 1, x: 0.491, y: 0.186), GuideCircle(n: 2, x: 0.929, y: 0.456), GuideCircle(n: 3, x: 0.800, y: 0.288)],
        "numbers": [GuideCircle(n: 1, x: 0.768, y: 0.838), GuideCircle(n: 2, x: 0.871, y: 0.907), GuideCircle(n: 3, x: 0.339, y: 0.446)],
        "print": [GuideCircle(n: 1, x: 0.700, y: 0.078), GuideCircle(n: 2, x: 0.589, y: 0.238), GuideCircle(n: 3, x: 0.800, y: 0.184), GuideCircle(n: 4, x: 0.857, y: 0.426)],
        "medical": [GuideCircle(n: 1, x: 0.625, y: 0.228), GuideCircle(n: 2, x: 0.786, y: 0.484)],
        "import": [GuideCircle(n: 1, x: 0.464, y: 0.151), GuideCircle(n: 2, x: 0.536, y: 0.352), GuideCircle(n: 3, x: 0.554, y: 0.595), GuideCircle(n: 4, x: 0.446, y: 0.775)],
        "settings": [GuideCircle(n: 1, x: 0.455, y: 0.132), GuideCircle(n: 2, x: 0.518, y: 0.392), GuideCircle(n: 3, x: 0.500, y: 0.788), GuideCircle(n: 4, x: 0.357, y: 0.825), GuideCircle(n: 5, x: 0.650, y: 0.901), GuideCircle(n: 6, x: 0.384, y: 0.968)],
        "keys": [GuideCircle(n: 1, x: 0.489, y: 0.306), GuideCircle(n: 2, x: 0.722, y: 0.284), GuideCircle(n: 3, x: 0.300, y: 0.404), GuideCircle(n: 4, x: 0.728, y: 0.552), GuideCircle(n: 5, x: 0.778, y: 0.489), GuideCircle(n: 6, x: 0.622, y: 0.618)],
        "widget": [GuideCircle(n: 1, x: 0.095, y: 0.090), GuideCircle(n: 2, x: 0.500, y: 0.244), GuideCircle(n: 3, x: 0.389, y: 0.890), GuideCircle(n: 4, x: 0.271, y: 0.462)],
        "logmore": [GuideCircle(n: 1, x: 0.540, y: 0.467), GuideCircle(n: 2, x: 0.570, y: 0.563), GuideCircle(n: 3, x: 0.440, y: 0.769), GuideCircle(n: 4, x: 0.400, y: 0.875), GuideCircle(n: 5, x: 0.370, y: 0.919)],
        // Second pictures ("guide-<key>-2"): their circles number on from the first picture.
        "equipment-2": [GuideCircle(n: 3, x: 0.880, y: 0.828), GuideCircle(n: 4, x: 0.655, y: 0.928)],
        "due-2": [GuideCircle(n: 4, x: 0.400, y: 0.794), GuideCircle(n: 5, x: 0.700, y: 0.907)],
        "free-2": [GuideCircle(n: 5, x: 0.560, y: 0.496), GuideCircle(n: 6, x: 0.660, y: 0.790), GuideCircle(n: 7, x: 0.330, y: 0.938)],
        "bests-2": [GuideCircle(n: 4, x: 0.250, y: 0.650), GuideCircle(n: 5, x: 0.600, y: 0.650)],
        "planning-2": [GuideCircle(n: 5, x: 0.720, y: 0.298), GuideCircle(n: 6, x: 0.930, y: 0.830), GuideCircle(n: 7, x: 0.755, y: 0.755)],
        "numbers-2": [GuideCircle(n: 4, x: 0.300, y: 0.490), GuideCircle(n: 5, x: 0.450, y: 0.780)],
        "settings-2": [GuideCircle(n: 7, x: 0.380, y: 0.339), GuideCircle(n: 8, x: 0.500, y: 0.767)],
        "divepage-2": [GuideCircle(n: 5, x: 0.33, y: 0.255), GuideCircle(n: 6, x: 0.64, y: 0.787), GuideCircle(n: 7, x: 0.54, y: 0.9)],
        "logdive-2": [GuideCircle(n: 8, x: 0.40, y: 0.403), GuideCircle(n: 9, x: 0.41, y: 0.296), GuideCircle(n: 10, x: 0.54, y: 0.775)],
        "books-2": [GuideCircle(n: 5, x: 0.930, y: 0.286), GuideCircle(n: 6, x: 0.500, y: 0.372), GuideCircle(n: 7, x: 0.430, y: 0.486), GuideCircle(n: 8, x: 0.930, y: 0.486)],
    ]
}

enum GuideParts {
    static let all: [GuidePart] = [
        GuidePart(key: "board", title: "The board", symbol: "square.grid.2x2", lines: [
            "The board is the first page: one full-colour tile for each part, every part in its own colour; on an iPad and a Mac the tiles sit in a list at the side.",
            "Press and hold a tile, then drag it, to put the tiles in your own order.",
            "Settings can hide a tile you do not use.",
            "Dives and \"With <partner>\" show the logbook of one diver or of the other.",
            "\"On this day\" shows up only when you dived on this day in an earlier year.",
            "Two big buttons at the bottom: Log a dive (royal blue) and Log freediving (pink).",
            "Behind the cards every page has a faint picture of deep water, with sunlight patterns, a shimmering surface and a few small bubbles; the cards stay solid, and the forms where you change something keep the plain deep blue.",
            "The \"Projects\" tile shows how many projects you have and how many of your dives are on their maps, and the project you dived last with its year (\"Last: Box Ek \u{00B7} 2016\"); a tap opens Highlights.",
        ]),
        GuidePart(key: "logdive", title: "Logging a scuba dive", symbol: "square.and.pencil", lines: [
            "Press Log a dive (royal blue). A new dive starts from your last dive in the same water.",
            "Place, water, ticks, buddies, guide, centre and boat are copied; so are each diver's gases, suit, weights and equipment.",
            "The dive number is the highest number you wrote, plus one.",
            "Pick the water first: the form starts again from your last dive in that water, as long as you have not typed yet.",
            "Ticks (decompression, trimix, nitrox, wreck, cave or mine, night, drift, boat, liveaboard, teaching, photo, altitude, drysuit) open the panels that belong to them.",
            "Switch on \"<Partner> dived too\" to log the second diver; depth, time, stops and gas are copied from the first diver.",
            "Cancel leaves the dive as it was; Save (or Command-Return on the Mac) keeps it.",
            "Pick a quick gas (Air, EAN32, EAN36, EAN40, EAN50, Oxygen, Tx 21/35, Tx 18/45, Tx 10/70) or type the mix.",
            "Calculated lines (MOD, pO2, END, air use, OTU) carry the mark \"calculated\".",
            "Only the air use can be typed over by hand.",
        ]),
        GuidePart(key: "logmore", title: "More ways to log", symbol: "camera", lines: [
            "Photo of wet notes: the phone reads the page and fills only empty fields; each is marked \"To check\".",
            "Photos from this day: pick the photos of the day and press Keep.",
            "Draw a sketch with a finger or a pencil (a mouse on the Mac).",
            "Star this dive puts a golden star on it by hand.",
            "Add more opens every other panel, such as signatures of others, near miss and \"Unwell after the dive\" (private notes, never printed unless you ask); a panel with something in it stays open.",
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
            "The place stands on the water's colour with your first three photos beside it (under it on the iPhone); a tap shows one bigger, and photos or videos dragged onto the page (Mac, iPad) are added.",
            "The head card holds the date, the place, depth and time.",
            "Each diver has a side; the plan stands beside what happened. In Team, a tap on a name under \"Dived together\" jumps to that diver's side.",
            "Change (Command-E), Print or share, and Remove (with Undo for a moment) sit in the top bar.",
            "Sea life: \"First seen on this dive\" lists what you saw here for the first time.",
            "A star explains itself: \"Why this dive has a star\".",
            "The completeness card says what is still missing, \"To check\" lists best guesses, and \"Let your buddy sign\" takes a signature or comment.",
        ]),
        GuidePart(key: "books", title: "Old logbooks", symbol: "books.vertical", lines: [
            "Add a scanned logbook: a PDF (on the Mac you can also drop the file on the page).",
            "The total line reads for example \"2 of 5 books finished · 140 dives typed\".",
            "Books are grouped by diver and can be dragged into your order.",
            "Edit renames a book; \"Remove this logbook\" keeps the dives you typed.",
            "Open a book: Previous and Next go page by page (on the Mac Option-Command with the left or right arrow).",
            "\"Mark page done\" ticks the page (Option-Command-Return); \"Next page not done\" jumps ahead (Option-Command-down arrow).",
            "Typing: the scanned page stands above the form (at the left on wide screens); a new dive on the next page keeps day, place, trip, ticks, buddies and gases, and its number goes on by one.",
            "To check lists the dives that still need a look.",
        ]),
        GuidePart(key: "free", title: "Freediving", symbol: "figure.pool.swim", lines: [
            "Four buttons: Sessions, Personal bests, Competitions and Training plans.",
            "A session is of a kind: depth, pool, static or dry; filter by kind and by diver.",
            "The disciplines are STA, DYN, DYNB, DNF, CWT, CWTB, CNF, FIM and VWT.",
            "Competitions: your role is Athlete, Organiser, Judge or Safety diver; rules AIDA, CMAS, the Swedish federation or Club. Points come from the result and the cards; changed by hand, they say \"changed by hand\".",
            "Readiness holds four marks from 1 to 5 and a note.",
            "Each dive of a session has a discipline, a value, quick marks, the first contractions, an event and a note.",
            "\"Not clean\" marks a dive; a blackout or loss of motor control is a private fact and makes one calm reminder to look back, by default the next day.",
        ]),
        GuidePart(key: "bests", title: "Personal bests and plans", symbol: "trophy", lines: [
            "Personal bests come in three lists: every dive, clean training and competition (only starts with a white card and a result above zero).",
            "Every dive: any training dive without an event; dry sessions never count.",
            "Clean training: the same, without the dives marked \"Not clean\".",
            "A training plan has weeks and days; each day has a Done chip.",
            "\"Log this session\" opens a session filled from the plan and marks the day done once saved; Cancel removes the draft.",
        ]),
        GuidePart(key: "highlights", title: "Highlights", symbol: "sparkles", lines: [
            "Highlights are the stories of your diving: a trip, a record, a course, an expedition.",
            "The \"Projects\" shelf comes first: every exploration with how many dives it has and how many are on its map; the other stories follow under \"Stories\".",
            "Each card shows its kind, title and year; open one for its page with a map, a PDF book, a journal, photos and video, dives, sessions, people and links.",
            "Under \"Stars\" every starred dive is listed by itself.",
            "Add (Option-Command-N on the Mac) starts a new highlight.",
            "A project's first map shows its dives as numbered rose pins; dives at the same spot share one pin.",
            "Tap a numbered pin: it gets a yellow ring and a rose panel under the map shows its dives; swipe a photo for the next one (\"1 of 3\"), tap it to open the dive.",
            "Under the map, \"Dives on the map\" lists each pin with its dives; tap a rose place name for \"Dives in this place\": every dive there, also from other pins with that name.",
            "\"Move\" (or \"Place\" for a dive not on the map) lets you tap the map where the dive was; \"Take off the map\" removes the pin.",
            "\"Not on the map yet\" lists the dives without a pin.",
            "A \"Book to read\" (a PDF book or a scanned map) has tools under its page: \"Turn left\" and \"Turn right\" turn it a quarter.",
            "\"Adjust\" opens a page with Cancel and Save: drag the corners of the frame to cut away the edges.",
            "On the same page, \"Brighter\" and \"Contrast\" make faint pencil lines stand out; \"Back to the original\" undoes it all.",
            "Zoom with a pinch or with \"Zoom in\", \"Zoom out\" and \"Fit\"; drag to move around when zoomed.",
            "Drag the grip under the page box to make it taller or lower; this device remembers the height.",
            "The turn, the cut and the light are kept for each page and show on every device; the scanned file never changes, and \"Read it big\" shows the same.",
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
            "A person shows how many dives you did together; in a dive you pick them from this list, so nobody has to be typed twice.",
        ]),
        GuidePart(key: "trips", title: "Trips", symbol: "airplane", lines: [
            "A trip has a first and a last day.",
            "\"Add the dives between these days\" puts your dives of those days into the trip.",
        ]),
        GuidePart(key: "certificates", title: "Certificates", symbol: "rosette", lines: [
            "Papers are grouped in four ladders: Diver levels, Professional levels, Technical and Freediving.",
            "Ladder, Wall or List shows the same papers in three ways; a switch shows one diver or the other.",
            "The kind of a certificate is guessed from the words of its title; a certificate is valid through the last day of its expiry date.",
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
        GuidePart(key: "equipment", title: "Equipment", symbol: "ams.equipment", lines: [
            "Gear (marked with a tank, a light and a computer) is grouped by kind; each piece shows its use and its next day.",
            "The next service, visual or hydro day is the last note of that kind (or the day bought) plus the months you set.",
            "Service and tests: a note holds a cost and papers.",
            "Retire a piece when you stop using it; it stays in your records.",
        ]),
        GuidePart(key: "planning", title: "Planning and checklists", symbol: "checklist", lines: [
            "Plans are listed as coming and past.",
            "A plan holds a dive plan and a gas plan.",
            "Checklists are grouped by the days before; a tick means done. A plan can also hold a schedule, a charging list and to-dos for after the dive.",
            "Templates start you with \"Dive day\" or \"Freediving day\".",
            "\"Log this dive\" turns a plan into a dive.",
            "Gas need is air use times bar times minutes, with the ascent at 9 metres a minute and stops at their own pressure; no reserve is added.",
            "Change on the gas plan: \"Write the calculation into the note\" copies the figures into the plan.",
        ]),
        GuidePart(key: "due", title: "Due soon", symbol: "bell", lines: [
            "Three groups: Overdue (before today), Next 60 days, Later.",
            "A reminder has a Done button; a repeating reminder moves to its next day.",
            "Each row says what runs out or is due, and how many days are left.",
            "Remind me: a notice a number of days before, on this device only.",
            "The notice shows the words of the reminder; medical and insurance reminders say only \"A reminder from Dive Log\" on the lock screen.",
        ]),
        GuidePart(key: "numbers", title: "Numbers and records", symbol: "chart.bar", lines: [
            "One calm sentence stands above each chart; in By water each bar has the colour of its water, the other charts have their own colours.",
            "Dives by year, with years without a dive shown as empty.",
            "Records: deepest, longest, coldest water, warmest water.",
            "Depth bands: 0 to 10, 10 to 20, 20 to 30, 30 to 40, 40 to 60, 60 and deeper (the lower end belongs to the band).",
            "Top lists are numbered 1, 2, 3: top 8 sites, top 6 countries, top 6 buddies.",
        ]),
        GuidePart(key: "print", title: "Print or share", symbol: "printer", lines: [
            "A dive, a highlight, a site, certificates and the instructor record each have a Print or share button.",
            "Two looks: \"Logbook page\" and \"Plain\".",
            "The paper is A4 with dark ink on white.",
            "Share makes a PDF; Print sends it to a printer.",
        ]),
        GuidePart(key: "medical", title: "Medical and emergency", symbol: "cross.case", lines: [
            "The emergency card is always open: numbers you can call with one tap.",
            "The medical notes are locked with the device's own unlock (face, finger or code); they lock again when the app leaves the front, and a device without any lock opens them with a note saying so.",
        ]),
        GuidePart(key: "import", title: "Import", symbol: "square.and.arrow.down", lines: [
            "Files to import: record files in the app's own format, from the Import folder or chosen by you; each record is new, updated, the same, kept (you changed it here) or skipped.",
            "Dive computer files (UDDF and Shearwater CSV) are matched to a dive by day and start time within 30 minutes.",
            "AMS Apnea sessions come in as static sessions with their holds; a second import adds nothing.",
            "Earlier imports lists every import that was done.",
        ]),
        GuidePart(key: "settings", title: "Settings and safety copies", symbol: "gearshape", lines: [
            "The two divers: who you are, and who the other diver is.",
            "Sync and storage: the data lives in iCloud; every device keeps its own full copy as well. A device whose app is older than the data stays read-only: \"Update this device first.\"",
            "Make a copy writes a safety copy; \"Prove a copy\" reads one back byte for byte.",
            "A copy is also made once a day; the last 60 daily copies are kept, and the list shows 8 of them with what each holds (dives, dive sites) beside it.",
            "Put back from this copy: first a copy of today is made, then the old state returns.",
            "The change log lists who changed what and when.",
            "The board: hide the tiles you do not use.",
            "Bring in and help: Import, How it works (from here it opens at the top), What's new and the version number. \"How it works\" at the top of every part opens this guide at that part.",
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
