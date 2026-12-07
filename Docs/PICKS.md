# What the owner picked — the brief every screen is built from

The owner answered 93 questions. This is what he chose. Build exactly this, not something close to it.
"The owner" and "the partner" are the two divers of the app (`store.me`, `store.partner`). Sample data calls them Erik and Maria Testsson.

## The app
- iPhone, iPad and Mac. The owner was a dive instructor with thousands of students; diving is one of the most important parts of his life. The app must honour that: careful, complete, calm, proud.
- Scuba (recreational, technical with deco and trimix, wreck, cave, ice, travel) AND freediving (all nine disciplines, static apnea, competitions). Scuba and freediving are SEPARATE sections.
- 1,500–3,000 scuba dives and 100–500 freediving sessions will live here: lists must stay fast and easy to scan at that size (group by year, search, filters).
- "All properties imaginable, but only the ones that are adequate are shown at any given moment": a panel shows only when the dive's kind calls for it or it already holds something (`Panel.shown(for:)`); the rest hides behind "Add more" (`Panel.addable(for:)`).
- Rebreather: never shown.
- Parts: Logbook, Certificates, Instructor career, Highlights, Dive sites, People, Equipment, Trips, Numbers and records, Planning and checklists (+ Sea life, Old logbooks, Due soon, Medical and emergency, Settings).

## Look
- ALWAYS deep blue, like deep water. There is no bright look.
- Start = a board of tiles. The owner opens the app mostly TO LOG A NEW DIVE: that path must be the fastest thing in the app.
- Colours mean the WATER of a dive and nothing else: tropical = sun yellow, home water = nature green, deep and caves = ocean blue, ice = white, pool = light blue. Parts and scuba/freediving are told apart by name and symbol.
- A dive's page has its photo on top.
- Cover numbers: Dives, Dives with the partner.
- A round-number dive or a first (first ice dive, first cave…) gets a white star on the dive and joins Highlights by itself.
- "On this day" is shown.

## Logging a dive (scuba)
- A dive with the partner is entered ONCE: the shared facts once (day, time, place, water, conditions, buddies, notes); each diver has an own dive number, depth, time, gas, weights, suit, notes.
- One main kind (the water) plus ticks (deco, trimix, nitrox, wreck, cave, night, drift, boat, liveaboard, teaching, photo, altitude, drysuit).
- A new dive starts from the last dive of that kind (place, gas, suit, weights, equipment, buddies).
- Plan and what really happened stand side by side.
- Everything that can be calculated is calculated (air use, best mix depth, oxygen pressure…), marked "calculated", and can be changed by hand.
- Pulse and oxygen (before/after) for both divers.
- A near-miss is noted fast with buttons and finished later. Symptoms after a dive have their own place, with the emergency card one tap away.
- Signatures: signed on the screen. Sketches: drawn with Apple Pencil on the iPad AND photographed from paper.
- A photographed wet-notes page: the picture is kept AND its numbers are read into the fields, marked "to check".
- Photos taken that day are offered; he confirms which to keep.
- Sea life: a life list with the first sighting of each kind.
- Thin dives count; each dive shows how complete it is. Both numbers are kept: the number as written in the logbook, and the count by date.

## Old logbooks
- He TYPES the old dives himself with the scanned page beside the fields — book by book, in the order he picks. (27 scanned logbook PDFs for him; the partner's logbooks the same way.)
- A value that is hard to read: the best guess, marked "to check". The scan page always stays on the dive. Swedish notes stay as written.

## Freediving
- A freediving day = one session with its dives inside. Kinds of session: depth, pool, static, dry training.
- Athlete AND organiser. AIDA, CMAS and the Swedish federation. A competition is an event with starts; keep announced, reached, card, penalties, points, place.
- Three personal-best lists side by side: every dive, clean training dives, competition.
- Quick marks per dive (equalising, mind, body), contractions, readiness before every session.
- A blackout or loss of motor control: plain facts, private, with a reminder to follow up.
- Statics come from the owner's own apnea app (a backup file) and can be typed. Full training plans with weeks.

## Papers and career
- Certificates (PADI only for teaching; he has finished teaching) shown three ways: a ladder, a wall of cards, a list. The partner's certificates too.
- Other papers: first aid and oxygen, gas blender, boat, radio, memberships, competition licence, insurance. Courses taken, with teacher, place and notes, linked to their certificate.
- Instructor years: numbers and milestones (students, courses, levels, places, years) — a proud, quiet record.

## Stories, places, people
- Highlights are story pages. A project highlight has: a map to zoom into, a book to read (PDF), a project journal, photos and video, the project's dives linked.
- Every dive site keeps its own text. People have pages. Trips he makes himself.

## Equipment, planning, due
- Equipment with service dates and dives/hours per item.
- Reminders: service, cylinder tests, medical and insurance, memberships and licences, first aid and oxygen.
- Planning = dive plan, checklists by days before, schedule, charging list, gas plan, after-dive to-dos. Checklists start from templates.
- Medical is detailed and PRIVATE (locked behind Face ID / Touch ID / password where the device has it).

## Numbers, print, in and out
- Numbers and records with charts.
- Print / PDF: one dive as a page, a year as a book, the whole logbook as a book, a highlight story, certificates on one sheet, a dive-site page, the instructor record — in two looks to choose from ("Logbook page" classic paper logbook, and "Plain").
- Dive computer (Shearwater) files: every dive joined to its matching logbook dive.
- Only the owner's devices for now; build so the partner's devices can be added later.
- iPhone home screen: a "Log a dive" button (opens `amsdivelog://log/scuba`).

## Every app of this owner
- Settings has "How it works" (with "Signs in this app") and "What's new"; the version shows.
- Compact, Apple's standard text sizes, the main button full colour, Cancel + Save on every edit page (Escape = Cancel on the Mac).
- "Remove", never "Delete", for a line leaving a list. Arrange by drag and drop, never arrows; a drag or press-and-hold step is said in words on the screen. A figure stands beside its name. One mark means one thing in the whole app.
