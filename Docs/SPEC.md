# AMS Dive Log - specification (version 0.10.4)

Platforms: iPhone, iPad (iOS 26) and Mac (macOS 26). SwiftUI. Built with XcodeGen (`project.yml`).
Rules live in the Swift package `Core/Sources/DiveCore` (no screens; `swift test --package-path Core`). Screens live in `App/Sources`.
A widget target (`Widget/LogWidget.swift`) is embedded on iOS only. The AMSKeys package supplies the all-keys window (Shift-Command-?).
All example names in the app and in tests are invented (Erik and Maria Testsson).

## 1. Look

- The page is always deep blue (no day look). Since 0.6 a faint deep-water picture lies behind the cards (`PageBackdrop`, `Backdrop.swift`, asset "Water"; sun light patterns, a shimmering surface at the top, a few bubbles; owner's pick of ten versions). It is the background of the main frame and of the sidebar list; cards stay solid on top; editing forms (`FormSheet`) keep the plain `071E3D`. The image fills the page from the top (`scaledToFill`, top-aligned) so the shimmer is always at the top edge. Picture runs only (`RunMode.isUITest`, iOS): `-backdropFile:<path>` shows another picture instead of "Water"; `-mapFile:<path>` gives the sample project "hl_cave" a map picture (`MacLookHooks.giveMap`). Colours: page `071E3D`, card `11325C`, field `194174`, line `2A5288`, quiet text `A9C3E4`. Everything on the page is in strong, full colour from the paint box `Tint` (never teal, never grey fills).
- Every part has its own colour (`Part.tint`): its board tile, headings, buttons, chips and cards. Every field and fact has a large icon in its own colour (`FieldIcon`). These colours are decoration and carry no meaning; "How it works" shows all 16 part badges and says so.
- Colours that DO mean something: the round dot is the water of a dive (tropical `F6C21A`, home waters `3DBB63`, deep and caves `2F8CFF`, ice white, pool `9CCBFF`), shown by `WaterDot` / `WaterLabel` (an unknown water is a hollow ring). The "By water" bars and the site pins use the same colours. Other charts use their own `Tint` colours.
- Marks (one meaning each): the golden star `StarMark` (round number, a first, or set by hand; joins Highlights); amber `ToCheckMark` ("To check": a best guess); red `OverdueMark` ("Overdue": the day has passed); `PrivateMark` (lock, "Private"); `CalculatedMark` (function, "calculated": worked out by the app, can be typed over); `CompletenessMark` (a battery: battery.25percent, battery.50percent, battery.100percent; never a round dot).
- Icons are SF Symbols. Text uses Apple text styles; padding is small (page and card 8, rows as tall as their icon, 34 to 40 pt); the owner's rule is more colour, less padding, large icons.
- "Signs in this app" (`GuideSigns.swift`) shows the real marks beside one plain sentence each: the part badges, field colours, the water dot, the star, "To check", "Overdue", "Private", "calculated", the completeness battery, chips, checklists, buttons.
- Building blocks: `Page` (scrolling page), `Card`, `Heading(title, symbol)`, `Fact(name, value)` (the figure stands beside its name), `Flow` (wrapping row), `Chip` (on or off; a tick when on), `EmptyInvite`, `FormSheet` (Cancel and Save), `MarkRow` (five diamonds, 1 to 5; pressing the set dot again clears it), `MainButtonStyle` (full colour), `SmallButtonStyle` (outline).
- A page where something is changed has Cancel and Save (or Done). Escape is Cancel on the Mac; Command-Return saves.
- Marks (one meaning each): `WaterDot` / `WaterLabel` (an unknown or empty water shows a hollow ring and "Water not said"); `StarMark` (white star); `ToCheckMark` (questionmark.circle, "To check"); `CompletenessMark` (a battery: battery.25percent, battery.50percent, battery.100percent; never a round dot); `CalculatedMark` (function, "calculated"); `OverdueMark` (exclamationmark.circle, "Overdue"); `PrivateMark` (lock, "Private").
- Other symbols: checkmark on a picked chip; checkmark.square.fill / square on a checklist item; checkmark.circle.fill / circle for a done page or a finished book; line.3.horizontal for a drag grip; a progress bar for a training plan; coloured bars in Numbers (only "By water" bars and the sites map pins use water colours); top lists in Numbers have numbered coloured badges.

## 2. Structure

The board (`MainView`) has tiles: Dives, With <partner>, On this day (a wide tile, only when there is a dive on this day in an earlier year), Freediving, Old logbooks (with "N dives to check"), Highlights, Dive sites, Sea life, Certificates, Instructor career, People, Trips, Equipment, Planning, Due soon, Numbers and records, Medical and emergency, Settings.
Tiles are put in order by press-and-hold and drag; order, hidden tiles, who is at the keyboard and the last section are device-only settings (UserDefaults). iPad and Mac show a sidebar with the same parts.
The board has two full-colour buttons at the bottom: "Log a dive" (royal blue, a scuba dive) and "Log freediving" (pink, a freediving session). The URL `amsdivelog://log/scuba` or `amsdivelog://log/free` opens the matching form (used by the widget).

## 3. Scuba logbook

### 3.1 The list (`LogbookList`)
- A switch: me / partner / both (whose dives). Search. A "Filter by water and tick" button. A count line (Dives / Shown / Mine). Year headings, newest first. A row shows: the water dot, the star, "To check" and the completeness mark.
- Search matches place, country, boat, wreck, notes, names of buddies, guides and centres, numbers and suits; all words must match.
- Water filter: a dive matches if it has ANY of the picked waters. Tick filter: a dive matches only if it has EVERY picked tick.
- The `LogbookIndex` (grouping and the by-date count) is built once per data change.
- "Log a dive" is the full-colour button (Option-Command-N on the Mac).

### 3.1b A dive with both divers (0.5)
- `DiverPart.scan` (a `ScanRef`) holds a diver's own old-logbook page when it differs from the dive's page (Anna's page of a dive joined with Martin's). Empty by default; old files read fine.
- `JoinedDiveRules.pages(dive)`: the dive's own page first, then each part's page that differs from every page already listed. The dive page shows all of them in one card ("Logbook page" / "Logbook pages"); a part's page has the caption "Page N · <name>'s page". `Panel.shown` shows the card when the dive or any part has a page.
- `JoinedDiveRules.writtenBuddies(dive)`: the details "Buddy" and "Buddy (<name>)" (non-empty), shown in Team as "Buddy as written" / "Buddy as written (<name>)". These keys are left out of More details; More details shows only when another detail exists. `JoinedDiveRules.divedTogether(dive)`: the different divers of a dive whose parts hold two or more divers; when no buddy is picked and none is written, Team shows "Dived together" with each first name as a button (0.5.2), in the colours of the divers' columns (first violet, second pink), with the line "Tap a name to see what that diver logged." A tap scrolls the dive page to that diver's column in the Dive card, marked by `JoinedDiveRules.sideKey(diverID)` ("side-<id>"; `LogbookSides(anchors: true)`). Chosen over opening a People page because a diver is not a People contact (divers and contacts are separate lists), so the scroll always works. "Nobody written." shows only when Team has nothing at all.

### 3.2 Dive number
- The number as written is stored (`number`). The count by date (position among the dives of that diver, ordered by day and time, starting at 1) is calculated.
- `numberWords` shows "412" when they agree and "412 (410 by date)" when they differ.

### 3.3 Water and ticks
- Waters: Tropical, Home waters, Deep and caves, Ice, Pool (raw values tropical, home, deep, ice, pool).
- Ticks (13): Decompression, Trimix, Nitrox, Wreck, Cave or mine, Night, Drift, Boat, Liveaboard, Teaching, Photo, Altitude, Drysuit.
- A panel is shown when the dive's ticks ask for it or when it holds something (`Panel.shown(for:)`); the rest are listed under "Add more" (`Panel.addable(for:)`). There are 21 panels.

### 3.4 The editor
- Sheet "Log a dive" / "Change dive" (Cancel and Save; Command-S saves in the embedded variant that sits beside a scanned page).
- Panels: The dive (day, time, water chips, place, ticks), "<Partner> dived too" toggle, a part for each diver, Conditions, Team, Plan, Wreck, Cave, Ice, Altitude, Teaching, Sea life, Notes, Photos and sketches, Signatures of others, More details, "Star this dive".
- Each diver has: depth, average depth, minutes, stops, gases (start and end bar, cylinder litres, mix, role), suit, weights, equipment.
- Quick mixes: Air, EAN32, EAN36, EAN40, EAN50, Oxygen, Tx 21/35, Tx 18/45, Tx 10/70. `mixName` names a mix: Air, EAN32, Tx 18/45, Oxygen.
- New dive: copies place, water, ticks, buddies, guide, centre, boat and, per diver, gases (end bar emptied), suit, weights and equipment from the last dive of the same water. Number = highest written number + 1, or the count + 1 when none is written.
- Choosing a water on an untouched form starts again from the last dive in that water.
- Second diver: `partnerPart` copies depth, time, stops and gas from the main diver.
- Old books: `nextDive` keeps day, place, trip, ticks, buddies, scan reference and gases and goes on with number + 1.

### 3.5 Calculations (`Calc`, for the log only, never for planning a dive)
- Pressure in bar at depth d (m): bar = d / 10 + 1.
- Litres from a cylinder: litres = max(0, start - end) x cylinder litres.
- SAC (air use at the surface, l/min) = litres used from gases whose role is not "deco" and not "stage", divided by minutes, divided by bar at the average depth (or at two thirds of the deepest point when no average). Litres count only from a cylinder with both a start and an end pressure (an empty end pressure means "not said", never "breathed empty"). Nil when minutes, litres or depth are missing. The page writes the pressures as "200 to 50 bar", "from 200 bar" or "down to 50 bar". A typed SAC overrides the calculated one (the only calculated line that can be typed over).
- pO2 = O2 / 100 x bar.
- MOD (m) = floor((1.4 / (O2 / 100) - 1) x 10).
- END (m) = max(0, (1 - He / 100) x (depth + 10) - 10).
- OTU = minutes x ((pO2 - 0.5) / 0.5)^0.83 when pO2 > 0.5.
- MOD, pO2, END, SAC and OTU carry the "calculated" mark.

### 3.6 Stars
A dive gets a star (shown white) when: its number is round (1, 100, 250, 500, 750, 1000, then every 500); or it is the first dive of a water kind other than home waters and pool; or the first decompression, trimix, wreck, cave or night dive; or a star was set by hand. The dive page says why ("Why this dive has a star"). Starred dives are listed under "Stars" in Highlights.

### 3.7 Completeness (`Completeness.of`)
- skeleton: day not valid, or no place, or no part with depth and minutes above zero ("Only a number or a date").
- basic: valid day, place, depth and time ("Date, place, depth and time").
- full: basic plus a gas with a start or end pressure, water temperature, visibility, notes or notes performed ("Basic, plus gas pressures, conditions or notes").

### 3.8 To check
- A dive carries a list of field names that are a best guess: day, time, place, depth, average depth, minutes, gas, pressure, weights, suit, water temperature, visibility, notes, number.
- Set by: reading wet notes (every field read), and a new dive made from a computer import (day, depth, minutes). Cleared with the "Checked" button on the dive page.

### 3.9 The dive page (`LogbookDivePage`)
Hero photo (or a band in the water colour), head card, a "To check" card with the "Checked" main button, a side for each diver, the plan beside what happened, "first seen on this dive" sea life, near-miss and unwell cards (private), "Open the emergency card" (inside the unwell card only), the scan page, "Why this dive has a star", and a completeness card with "Still missing: ...". Top bar: Change (Command-E), Print or share, Remove (with Undo toast).

### 3.10 Near miss, unwell, signatures, sketch, photos
- Near-miss kinds: Gas, Equipment, Buddy, Navigation, Ascent, Entanglement, Other. Near-miss and unwell notes are private (lock mark; not printed unless asked). The lock means "Private" only; a refused photo permission shows a raised hand.
- Sketch: PencilKit (finger or Pencil on iOS, mouse on the Mac), stored as a file.
- Day photos: pick photos of the day, then "Keep N".
- Wet notes: a photo is read with Vision on the device; `WetNotesRules` finds day, time, pressures, temperature, depth and minutes. Values go only into EMPTY fields and are marked to check.
- Media (`DiveMedia`): a dive's `photoFileIDs` holds photos AND videos (no new field, so older versions keep them). A video is a file of kind "video" or with ending mov, mp4 or m4v. `pictures` and `videos` split the list; `signatureCount` = 3 and `signature` = the first three pictures (0.9; before, two) (a video first is skipped, never a signature). `makingSignature(id)` moves one photo to index 0 (nothing happens if it is already first or missing).
- Top band (`LogbookHero`): the place on the water's colour (a band of at least 84 high; before 0.5.3 the first photo filled a 200-high band) with three signature pictures (0.9; before, two) as square tiles. On the iPhone they sit as a row of small squares under the place name; on Mac and iPad they sit beside it, and each empty spot shows a dashed box "Drag photos here". A tap opens the picture bigger. In the Photos card, right-click (Mac) or press and hold (iPhone/iPad) a photo: "Make it a signature picture" (not offered for videos).
- Drop (`addDropped`, `DroppedPicture`): the open dive accepts file URLs, images and movies. While held over the page, or while adding, a magenta frame (4 pt) says "Let go to add them to this dive" ("Adding …" while working). Dropped pictures are made like the Photos button makes them (JPEG, 3000 points); each keeps the day it was taken (else the dive's day); everything is added after the photos already there; a message says how many came in. Change > "Photos and videos" picks videos too; the card is "Photos, videos and sketches" with a player per video and a video's thumbnail is its first moment.
- Buddy panel (`signaturesCard`, "Buddy signature and comment"): always on the dive page. Main violet button "Let your buddy sign" ("Add another signature" once signed); small buttons "Comment by hand" (drawn; stored as a signature file whose caption is `BuddyNote.handwritten`) and "Type a comment" ("Change the comment" when one exists) which opens `BuddyCommentSheet` (Save empty removes it; text kept in `details[BuddyNote.typedKey]`). A typed comment shows under "Comment from your buddy", a handwritten one under "Comment written by hand"; each diver's own signature shows "Signed by <name>".
- Equipment's sign (0.9) is a drawn sign of a dive tank, a dive light and a dive computer: the app's own picture `ams.equipment`, drawn with `Image(sign: "ams.equipment")` (names starting "ams." come from the app's own pictures; the other signs stay SF Symbols). It replaces the pressure gauge (`gauge.open.with.lines.needle.33percent`), which looked like a car speedometer. Service keeps the wrench. In "Signs in this app" the gauge line now says: tank, light and computer = Equipment. Other signs there: dashed box, magenta frame, violet signature button.
- Photos are re-encoded to JPEG, at most 3000 points on the long side. Removing a photo shows a toast with Undo.

## 4. Old logbooks (`LaneBooks`, `BooksDesk`)
- Add a scanned logbook as a PDF (drop accepted on the Mac). Books are grouped by diver and rearranged by drag.
- Edit sheet: title, whose, first and last day, first number, notes. "Remove this logbook" keeps the typed dives.
- Desk: the page above (iPhone) or at the left (wide), a stepper, "Mark page done", "Next page not done", tabs "Typing" and "To check (n)". Keys Option-Command left, right, down, Return.
- The total line: "N of M books finished - K dives typed".

## 5. Freediving

- Four sections: Sessions, Personal bests, Competitions, Training plans.
- Disciplines (9): STA, DYN, DYNB, DNF, CWT, CWTB, CNF, FIM, VWT. Session kinds: depth, pool, static, dry. Filters by kind and diver.
- Readiness: four marks (1 to 5) and a note. A dive row: discipline, value, quick marks, first contractions, "Not clean", event, note.
- Personal bests (three lists): every dive (any training dive with no event); clean training (the same, without "Not clean"); competition (starts with a white card and reached above 0). Dry sessions are excluded.
- Competitions: role Athlete, Organiser, Judge or Safety diver; rules AIDA, CMAS, Swedish federation, Club.
- Points = floor(reached) x factor - penalties, with factor 0.2 per second (static), 0.5 per metre (distance), 1 per metre (depth). A red card gives 0. The same formula is used for every rule set. Points may be changed by hand ("changed by hand").
- Blackout or loss of motor control is a private fact. It creates one neutral reminder "Look back at a freediving session" for the follow-up day (default the next day), id `rem_<sessionID>`.
- Training plan: weeks; the day of a plan entry = start day + weekIndex x 7 + weekday - 1. The session kind is guessed from the planned words. "Log this session" opens a session ("plan-draft", removed on Cancel); saving marks the entry done.

## 6. Highlights, sites, sea life, people, trips
- Highlights: cards, a "Stars" list, a story page (map, PDF book, journal, photos and video, dives, sessions, people, links, places). Add: Option-Command-N.
- Highlights can come in through an import file: the highlight with its journal entries (`journal`) and `files` entries; the bytes sit in the "<name> files" folder beside the file. A file of kind "map" is the map to zoom into, kind "book" a PDF book (`StoryRules.fileKind`); other files are media or video. The first one came in with 0.5.3.
- Projects shelf (0.6, `HighlightsScreen`): stories of kind `exploration` stand first under "Projects · <count>" (identifier `highlights.projects`), the others under "Stories · <count>" (the heading shows only when there are projects). The drag-to-arrange rule works across both grids (`storyGrid`). A project card (`HighlightCard`) with dives shows `StoryRules.diveWord(count)` and, if any, "<n> on the map" in magenta with `mappin.and.ellipse`.
- Dives on a project's map (0.6, `MapSpots` in Core, `StoryMapCard` and `PinMark` in `StoryMapPins.swift`). Storage: two lines in the dive's `details`: "Map spot" = "x, y" (fractions of the map picture from its top-left corner, 4 decimals, each 0 to 1; `set` clamps, `spot()` returns nil for text that is not two numbers inside 0...1) and "Map place" = the name written on the map there. Both are hidden from the dive page and the Change dive form, and survive saves by older versions.
  - Pins (`MapSpots.pins`): dives are sorted in dive order (`DiveOrder.key`); a dive joins an existing pin when both x and y are closer than `MapSpots.together` = 0.01, else it starts a new pin. Pins are numbered 1, 2, 3 in the order of their first dive; a pin's place is the first non-empty "Map place" among its dives.
  - Nudge rule (`MapSpots.keepsPlace`, `nudge` = 0.05): a pin moved less than 0.05 in both x and y keeps its place name; moved further, or a dive with no spot, the name is dropped and the list shows "Pin <n>".
  - The first map file of the highlight (`maps.first`) is the pin map; the rest go in a card "More maps". With a map, the card "The project's dives" (`highlight.dives`) is not shown; without one it is.
  - Under the map: "Dives on the map" (one group per pin, with `PinMark`, the place or "Pin <n>", the dive count, and a row per dive with the button "Move") and "Not on the map yet" (rows with "Place"). Tapping a pin sets `chosen`: the pin is 30 pt with a yellow ring (24 pt with a white ring otherwise) and its group gets a rose tint; tapping it again clears it.
  - Placing: "Move" or "Place" sets `placing`; a bar "Tap the map where this dive was" appears with "Take off the map" (only if the dive has a spot; clears both lines) and "Cancel" (Escape); the map gets a rose frame (3 pt) and pins stop taking taps; a tap on the map saves the spot (`store.put`, action "placed on the map") and chooses the dive's pin. A tap on the map when not placing opens it big (as before).
  - Identifiers: `highlight.map` (the card), `highlight.pin.<n>` (a pin on the map), `highlight.pinGroup.<n>` (a group in the list), `highlight.pin.move.<diveID>`, `highlight.pin.place.<diveID>`, `highlight.pin.takeOff`, `highlight.pin.cancel`.
  - Pin panel (0.7, `StoryMapCard`, `StoryMapPins.swift`): a tap on a numbered pin opens a rose panel (identifier `highlight.peek`) right under the map: the pin's number and place, then each of the pin's dives side by side in a horizontal row. Each dive (button, identifier `highlight.peek.<diveID>`) shows a 120-pt picture, its day and its place; a tap opens the dive. Picture rule `MapSpots.peekPicture`: the dive's first picture (never a video; `DiveMedia.pictures`); a dive without one shows the water sign in the same size. "Close" (identifier `highlight.peek.close`) or a tap on the same pin again puts the panel away; the pin keeps its yellow ring while the panel is open. Hint under the map: "Tap a numbered pin to see its dives with a photo."
  - Pin panel photos (0.8, `StoryMapPins.swift`): each dive tile in the pin panel is a swipe-through of ALL the dive's pictures (`DiveMedia.pictures`, never videos), a paged view; a dive without a picture still shows the water sign. When the dive has more than one picture a small count chip "<n> of <total>" (for example "1 of 3") sits on the photo; with one picture there is no chip. A tap on the tile still opens the dive. (This replaces the 0.7 rule that only the first picture shows.) On the Mac (a mouse cannot swipe) two small round arrows on the photo page back and forward, placed outside the link so a click on them does not open the dive; an arrow hides at the first/last photo. When the photos change while the panel is open, it starts again at the first.
  - Place button and panel (0.8, `StoryMapCard`): in "Dives on the map" the place name of a pin group is a button; a pin without a name ("Pin <n>") is plain text, no button. A tap opens a rose panel "Dives in this place" right under that name, listing every dive of this project at that place, oldest first (`DiveOrder.key`), each row opening the dive. Pins with the same place name count together: names match ignoring upper/lower case and spaces at the ends (trimmed, case-folded), so the panel gathers the dives of all those pins. A second tap on the name, or "Close", puts the panel away. Dives without a name never appear in a place panel.
  - Projects tile (0.7, `BoardView`, `MainView.swift`, key `projects`, identifier `tile.projects`): figure = number of live highlights of kind "Explorations and maps" (`exploration`); line = `MapSpots.summary` (projects, dives, onMap), "<onMap> of <dives> dives on the map" (dives = distinct existing dives in all live projects, a dive in two projects counts once; onMap = those with a map spot). The tile shows only when there is at least one project, opens Highlights, and can be dragged and hidden in Settings like every tile.
  - Projects tile, "Last" line (0.8, `MapSpots`, `BoardView`): under "<onMap> of <dives> dives on the map" the tile shows "Last: <project name> · <year>" (a middle dot with spaces), for example "Last: Box Ek · 2016". The last project = the live highlight of kind `exploration` whose newest live dive is newest (compared by dive day, then time); dives without a day do not count; the year is the year of that newest dive. A project with no dated dives gives no "Last" line (if no project has one, the tile shows only the first line). Ties go to the project that comes first in the shelf order.
  - Sample data: dive `dive_cave` has spot 0.62, 0.40 and place "Blue Hall"; test file `MapSpotsTests`.
- Sites: List or Map (pins in the water colour). Kinds: shore, boat, pool, quarry, mine, cave, lake, wreck. A site page shows its dives and can be printed.
- Sea life: search and sort. Groups: Fish, Rays and sharks, Reptiles, Mammals, Invertebrates, Corals and plants, Other.
- People: grouped by role; roles are chips (a person may have several).
- Trips: first and last day; "Add the N dives between these days".

  - Book to read, page tools (0.9; PDF books and maps such as a scanned cave map): under the page there are "Turn left" and "Turn right" (quarter turns), "Adjust", and zoom. "Adjust" opens a page with Cancel and Save: drag the corners of a frame to crop (cut away the edges), and two sliders "Brighter" and "Contrast" (to make faint pencil lines stand out); "Back to the original" clears the page's look. Zoom: pinch, or the buttons "Zoom in", "Zoom out" and "Fit"; when zoomed, drag to move around. The page box is made taller or lower by dragging a grip under it; the height is remembered on that device only.
  - Page looks (0.9): stored per page in `FileRef.pageLooks`, a dictionary whose key is the page number as text. A look holds: turn (0, 90, 180 or 270 degrees), crop (fractions of the unturned page: x, y, width, height), bright (-0.5 to 0.5) and contrast (0.5 to 2.5). A plain look (no turn, no crop, bright 0, contrast 1) has no entry. The looks are part of the shared data, so they show on every device. The scanned file itself never changes. "Read it big" shows the page with the same turn, crop and light, full screen.

## 7. Certificates and career
- Ladders: Diver levels, Professional levels, Technical, Freediving. The kind is guessed from the title words; the level rank comes from a word table.
- Display: Ladder, Wall or List, with a switch of whose. A certificate is valid through the last day of its expiry date.
- Paper groups: Diving certificates, Instructor ratings, Other papers. Courses taken name the teacher and the certificate they led to.
- Career: totals (students, certifications, years teaching, by level, by year) and a timeline of typed entries. Kinds: Courses taught, Worked at, Milestone.

## 8. Equipment, planning, due soon, medical
- Equipment (sign: tank, light and computer, 0.9) grouped by kind; use and next day. Next service, visual or hydro day = day of the last note of that kind (or the day bought) + N months. Retire; service notes with cost and papers.
- Planning: coming and past plans; a dive plan; a gas plan (gas need = air use x bar x minutes, ascent at 9 m/min, stops at their own pressure, no reserve added); "Write the calculation into the note"; checklists by days before; a schedule; a charging list; after-dive to-dos; templates "Dive day" (scuba) and "Freediving day"; "Log this dive".
- Due soon: groups Overdue (before today), Next 60 days, Later. "Done" only on reminders; a repeating reminder moves to its next day. "Remind me" N days before; notifications are local, per device. For medical and insurance kinds the notification text is "A reminder from Dive Log".
- Medical: the emergency card is always open (call links). The medical notes are locked with `deviceOwnerAuthentication`, lock again when the app leaves the front; a device without a lock opens them with a note.

## 9. Numbers
- Depth bands: 0-10, 10-20, 20-30, 30-40, 40-60, 60 and deeper (lower end included).
- Records: Deepest, Longest, Coldest water, Warmest water. Top 8 sites, top 6 countries, top 6 buddies.
- Year charts use a true axis with zero-filled years. One calm sentence stands above each chart.

## 10. Print
- `PrintPlan` builds a document for: a dive, a year, the whole logbook, a highlight, certificates, a site, the instructor record. Looks: "Logbook page" and "Plain".
- A4 (595 x 842 pt), dark ink on white. Share PDF or Print; pages are rendered one at a time.
- Buttons exist for: dive, highlight, site, certificates, career.

## 11. Import
- Record files: JSON in the app's own format, from the `Import/` folder (beside `Data`) or chosen. Per record: new, updated (only if untouched since a previous import), same, kept (changed here), removed or skipped. A record in the file that carries `deletedAt` is "removed" here (tombstone, new import mark) only when the record here is live, came from an import (`importMark` fingerprint) and its content still matches that fingerprint; otherwise it is ignored (never counted in "in file"). Preview says "N to remove", the summary "N removed, as the file says (a safety copy brings them back)". The folder list reads a file again when its size or modification date changed since it was listed. The list holds one row per file path (`ImportList.put` replaces a row in place): only one look at the folder runs at a time, and "Look in the folder" pressed during a look (also the look when the page opens) makes one more look afterwards, so a file is never listed twice. A row's id is the file path with links resolved (`ImportFilesCard.key`), so a file picked with "Choose a file…" and found in the folder is one row; a changed file keeps its row while it is read again. Each import carries an `importMark` run and fingerprint and is listed under "Earlier imports".
- Scans and pictures with a record file: a folder named `<file name> files` beside the file holds the bytes as `<file id>.<ext>`. Only then do the file's `files` entries come in; each one's bytes are MOVED into `Data/Files` (same iCloud folder, stored once) before the entry is written; an entry whose bytes are missing is left out, never written empty.
- A file from outside names the divers `diver_owner` and `diver_partner`; on import they become this logbook's owner and partner on every record that names a diver (dive parts, sessions, competition starts, plans, certificates, courses, career, reminders, plan events, medical notes, scanned logbooks). Without a started logbook the Import button is replaced by "Start your logbook first". Without a second diver here, the partner's records are left out (never written under the raw mark). Scans still in iCloud are first brought down; while they move the button is held and a line says "Bringing in the scans and pictures…". A listed scan that is missing, or whose name holds "/" or starts with ".", is left out and counted as skipped.
- Dive computer files (UDDF, Shearwater CSV): matched by exact day and a start within 30 minutes; with no time, by depth and minutes within a tolerance (10 percent, at least 1.5 m / 5 min). When it is not clear the person chooses: Join / Make new dive (marked to check: day, depth, minutes) / Leave out. Only empty fields are filled; the file is stored once and the depth curve is drawn on the dive page.
- AMS Apnea backup: each session becomes a static session with its holds. IDs are deterministic, so a second import adds nothing.

## 12. Storage, sync and safety
- One file `divelog.json` in the iCloud container `iCloud.com.schabbauer.AMSDiveLog`, folder `Data`. Beside it: `Safety copies/`, `Log/` (per device, monthly `.jsonl`), `Files/` (photos, scans, sketches, PDFs, computer files), `Imports.json`.
- Each device keeps its own full copy in Application Support/AMSDiveLog/`divelog-local.json`.
- Saving is debounced by 0.4 s, and happens at once when the app goes to the background. Syncing happens when the app becomes active and on "Sync now".
- `format` is 2 (`AppData.currentFormat`). It is raised whenever a stored field is added. A file with a newer format makes this device read-only: "Update this device first."
- Times are stamped to whole milliseconds; moments are ISO8601 with milliseconds.
- Merge: for each record the newest `meta.modifiedAt` wins; an exact tie is settled by a JSON tie key; a record only one side has is kept.
- Removal is a tombstone (`meta.deletedAt`). After 30 days a tombstone loses its content; the empty tombstone stays for good.
- Entries that cannot be read are kept untouched (`unreadable`). A file that exists but cannot be read is never written over. A file holding nothing is never written; damaged bytes are parked as "Could not be read <sha>.json".
- Daily safety copy "Daily yyyy-MM-dd.json" (60 kept), each read back and counted. Named copies ("Before putting back", "Proof...", "Copy...") are all kept.
- Put back: first a "Before putting back" copy; then every restored record is stamped "now", and what exists now but not in the copy is tombstoned.
- Proof: writes a copy, reads it back byte for byte, decodes and counts it; sets `lastRestoreProofAt`.
- Re-reading the shared file: the app keeps a signature (size + modified date) of the shared file as last read or written here. It reads `divelog.json` again only when the signature differs, or iCloud conflict copies exist, or changes here wait to be shared. Its own save updates the signature, so it does not read its own save back.
- iCloud signals (upload progress, "uploaded"; each arrives twice) are coalesced: the app looks once, 0.7 s after the last signal of a burst.
- Published values (the logbook, status lines, lists) are set only when they differ from the current value, so a read that finds nothing new redraws nothing.
- Safety copies list (Settings): reads only the copies shown (8, or all after "Show all"). What a copy holds (counts of dives, dive sites) is cached per path + size + modified date for the app's run, so each copy is read at most once while the app is open. Until read, the line shows "Reading …".
- iCloud conflict copies are merged in. A changed iCloud account sets the old local copy aside.
- Change log: who, when, what, before, after; actions: new, changed, removed, put back, imported, checked.

## 13. Mac keys
Command-N Log a Scuba Dive; Shift-Command-N Log a Freediving Session; Shift-Command-? All Keys; Option-Command-N add new (in lists); Command-E Change a dive; Command-Return Save; Escape Cancel; Command-S Save (embedded editor); Option-Command left, right, down, Return in old books.

## 14. Widget (iOS)
Small: one button. Medium: two buttons ("Log a dive", "Log freediving"). Lock screen: circular and rectangular. A tap opens `amsdivelog://log/scuba` or `.../free`.

## 15. How it works and What's new
How it works button (0.5.2): every part screen except Settings has `GuideButton` in its top bar (`Part.screen`, `.primaryAction`; symbol `questionmark.circle`, on the Mac with the title "How it works"). The part's guide key comes from `GuideKeys.forPart(Part.rawValue)` (scuba → scubalist, oldBooks → books, settings → none, the others their own name). It opens a sheet with `GuideView(start: key)` and a Done button; the guide scrolls to that part's card 250 ms after it appears. `GuideView()` without a start (Settings, the All keys window, `-show:guide`) opens at the top.
`GuideView` (parts in `GuideParts.swift`; a part's picture is the asset `guide-<key>`, shown only when it exists; numbered circles come from one table `GuideCircles.table`; "Signs in this app" in `GuideSigns.swift`) and `WhatsNewView` (`GuideWhatsNew.swift`, newest first). Every line of a part with a picture has its own numbered circle (table check: number of circles = number of lines). When one picture cannot show every line, a second asset `guide-<key>-2` stands beside the first (`GuideImages.shots`, `GuidePictures`); its circles sit in the table under "<key>-2" and number on from the first picture. A tap on a picture opens that picture bigger (`GuideViewer`). Second pictures: logdive, divepage, books, free, bests, equipment, planning, due, numbers, settings, highlights, trips (0.10.2: the trip page with the emergency card). Third pictures (`guide-<key>-3`, circles under "<key>-3"): highlights, divepage (0.10.2: photos from this day, buddy signature, completeness), settings (0.10.2: the board, bring in and help). "logmore" shows the Photos and sketches card and the Star and more card of the Change dive form. Pictures are taken with sample data (invented values) through `-uiTesting -sample -open:<part> -show:<key>` (0.10.2 retake: iPhone 17 Pro simulator, status bar 9:41, full screens scaled to 560 px wide as JPEG; invented files `-mapFile:` (a Blue Cave survey drawing), `-peekPhoto:` (three invented underwater pictures), `-bookFile:` (a two-page sideways PDF) and `-photos:3`; some pictures are cut or joined from two screens: books-2 without the empty page box, highlights-3 = book tools + Adjust page; keys from the Mac test copy with its own bundle id). The app has one look only (deep blue, no day look), so there is one picture per part, not a day and a night one. 0.10.2 line orders: in board, logdive, divepage, books and settings the lines with a circle come first, in picture order; the rest follow unnumbered. Numbered lines after 0.10.2: board 9 of 12, logdive 11 of 11, divepage 9 of 12, books 9 of 17, free 7 of 8, highlights 16 of 20, sites 3 of 6, trips 3 of 4, planning 7 of 8, numbers 5 of 8, medical 2 of 3, settings 11 of 11, keys 6 of 6; circles sit beside the thing they point at, never on its words. The board part has twelve lines (0.7 added the Projects tile; 0.10.2: nine have a circle), the highlights part twenty lines (16 with a circle; the book-tool lines 11 to 16 point at the third picture). The dive page part says "first three photos" since 0.9. Since 0.7 all guide pictures show the faint water background (0.6 only the Highlights ones). Picture keys (second pictures add "-2"): board, widget, logdive, logmore, scubalist, divepage, books, free, bests, highlights, sites, life, people, trips, certificates, career, equipment, planning, due, numbers, print, medical, import, settings.

## 16. NOT built yet (where the code does less than the owner's picks ask)
1. (0.10: "Read from the scan" adds guesses on the old-books desk, but a hand-typed value still cannot be marked.) No way to mark a hand-typed, hard-to-read value "to check" in the dive editor or on the old-books desk; "to check" is set only by wet-notes reading and by computer import.
2. Printing a whole year or the whole logbook as a book has rules (`PrintPlan.year`, `.logbook`) but no button opens them. Freediving sessions cannot be printed.
3. Only air use can be typed over by hand. MOD, pO2, END, OTU and equipment next days are calculated only. Competition points can be changed by hand.
4. The emergency card is reachable from a dive page only inside the "Unwell after the dive" card, not on every dive page.
5. Career milestones are typed by hand; there are no automatic milestones (students, courses, levels, places, years exist as totals).
6. "Athlete and organiser" is only a role tick; there is no event-organising feature. Points use the AIDA formula for all rule sets.
7. A star never becomes its own story page (the `automatic` highlight flag is unused); stars are listed under "Stars".
8. The medical lock covers the notes only; the setting `lockMedical` in the model is unused.
9. (Fixed since 0.1, checked 0.10.2: the All keys window says Option-Command with the arrows for scan pages, as the code does (`BooksDesk`), and the free list's "Log a session" uses Option-Command-N, so it no longer clashes with the menu's Command-N. Nothing open here.)
10. The widget is embedded for iPhone and iPad.
11. 0.10: the booklet PDF and the Shearwater readers have not been checked on real files. The drawn profile, weather and plan figures are calculated or fetched, never measured. Photos do not travel in sharing. Tile hiding does not cover the other tiles. Marking a hand-typed value "to check" (item 1 above) is still missing; "Read from the scan" only marks its own guesses.

## 17. Version 0.10
Stored fields (all added, older copies keep them): `Dive.checklist` [ChecklistItem], `Dive.fetched` [String]; `Highlight.survey` [SurveyStation], `Highlight.team` [TeamMember]; `Trip.emergency` (TripEmergency); `FileRef.bookmarks` [page: name], `FileRef.pageNotes` [page: drawing file id], `FileRef.mapScales` [page: metres across the full unturned page width], `FileRef.speciesIDs`, `FileRef.pageLooks["1"]` (the look of a photo or image map); `AppSettings.copyReminderOff`, `AppSettings.emergencyOnLockScreen`. The file `format` is raised for them.

### Books and maps (`Pages010*`, `Books010Scan`)
- A (photos and image maps): they open in the same reader as a PDF, with the page tools; the look is `FileRef.pageLooks["1"]`. A map pin is converted with `PageLook.shownPoint`/`originalPoint`; a pin outside the cut is hidden on the map and stays in the list.
- B "Same for all pages" (only with more than one page): dialog "All N pages", toast with Undo.
- 1 Page pictures: a COLUMN beside the page on Mac and iPad, a ROW under it on iPhone. The current page has a marigold frame, a bookmarked page a paper-coloured bookmark mark; a tap jumps. Pictures are made lazily; the cache holds 500.
- 2 Bookmarks: "Bookmark" (optional name by alert) / "Bookmarked" (a tap removes); "Bookmarks · n" list with jump and Remove. Stored in `FileRef.bookmarks`.
- 3 "Find a word": up to 200 hits shown "Page 41 · ..."; a scan with no text: "This book has no readable text yet".
- 4 "Measure": "Measure needs this map's scale first" + "Set the scale" (drag along the scale bar, type metres; `mapScales`); then "Line: 42 m" and "Change the scale". Only in the reader and the book box, not on a project's map card.
- 5 Notes: "Write notes" (PencilKit, iPhone and iPad: Pen, Eraser, Clear, Cancel, Save notes), "Show my notes" / "Hide my notes", "Clear my notes on this page". The Mac shows and clears only. Stored as a drawing file (`pageNotes`); the scan is never changed. Colour magenta.
- 6 "Clean scan": brightness 0, contrast 2.3 in the page look.
- 7 "Side by side": two panes, each with its own file, page and zoom; stacked on the iPhone.
- 42 "Follow the dive being typed" (switch on the old-logbook desk): reads the scan on the device, finds the typed dive number and zooms to it; says when it cannot read it.
- 43 "Read from the scan": for example "13 Jun 1994 · 32.5 m", amber (a guess); "Use" fills only empty fields.
- 44 "Check one after another" ("n to check", in Old logbooks and on the board tile "To check"): "12 of 327", the dive, its scan page and the buttons Checked, Next, Change this dive. Id `Numbers010CheckWalk`.

### Dives (`Numbers010Dive`, `Story010DayPhotos`, `Safety010`, `Imports010Weather`)
- 8 Drawn profile: a card when the dive has no computer file; filled blue shape with a solid outline; words "Drawn from max depth and time – not measured"; deeper than 10 m a 3 minute stop at 5 m is drawn and the note says so. Nothing is stored.
- 10 "Same as the last dive" (new-dive form, under "The dive"): site, trip, water, buddies, gas (end pressure empty), suit, weights; Undo.
- 11 Surface interval: dive page "Surface interval 1 h 12 min after dive 1 203" (a tap opens it); list row "1 h 12 min since dive 1 203". Only for dives with a full day; partial days give no line.
- 16 "Photos from this day: N in your library" (and "near the dive time" within 3 hours); "Add", "Add all N". The first button "Look for photos from this day" asks Photos access; if refused, the card is hidden. A taken photo is a `FileRef` named `photos:<id>` (that is how it is not added twice). Photos added from Photos keep their GPS position and day (0.10 change; before, `Pictures.jpeg(from:)` dropped them).
- 37 "Pre-dive check": "Tick the pre-dive check for this dive" copies the "On site before" list of the plan (or 5 standard lines) into `Dive.checklist`; a tap ticks; "3 of 5 ticked".
- 48 Print: the single-dive look "Classic page for this dive" with a framed Signature box; the buddy's signature is drawn in.
- 14 Weather and water: on a dive with a full day and a site with a position, the Conditions button "Fill in weather and water from Open-Meteo" fills ONLY empty water temperature, air temperature and weather words ("Partly cloudy, wind 4 m/s"). Air, weather and wind come from the archive (since 1940) at the dive hour or midday; sea temperature from the marine API (ERA5-Ocean, since 1940). Lakes and the like: "No water temperature for lakes." The filled fields are listed in `Dive.fetched`; a line under Conditions carries the calculated mark and "water, air, weather from Open-Meteo". Editing a field removes it from `fetched`. Settings card "Weather for older dives" with "Fill in weather for older dives": "212 of 1 136", Stop, end line "Filled in 812 dives, 324 had no data"; about 1 request a second; never overwrites. The Mac app has the network entitlement for this.

### Numbers and board (`Numbers010*`)
- 9 Board tile "On this day": "3 dives · 1994, 2003, 2015" (full dates only; partial days are left out); a tap lists them. Before: "On this day · 1994" for one dive.
- 12 "Air use over the years": one dot per year, the median.
- 19 "World map" (and full screen): a square per site with a position; colour by decade of the first dive there: 1970s marigold, 1980s amber, 1990s coral, 2000s magenta, 2010s violet, 2020s royal; legend "1990s · 12 sites"; a tap gives name and count, then opens the site.
- 20 Site: "Months dived here" (12 bars) and "Water temperatures" (low to high per month).
- 29 Personal bests "Best over time": a step chart per discipline from the clean training bests.
- 38 "Year in review": year chips; dives, hours, deepest, longest, new sites, countries, buddies, sea life firsts, sessions, best photo. In January the board tile "Your 2026 in review".
- 40 "Hours under water": scuba and freediving apart; total and per decade; dry sessions left out.
- 46 Search box at the top of the board (Command-F, board only); grouped results; a sea life hit opens the Sea life list.
- Board tiles "To check" (`checkWalk`), "Year in review" (`yearReview`) and "On this day" (`onThisDay`) can be hidden in Settings › The board (with Projects).

### Sites, trips, sea life, projects (`Story010*`)
- 17 "Photo wall · N photos" on site and trip pages; a tap opens big.
- 18 Photo viewer "Sea life (n)" opens "Sea life on this photo" (Cancel/Save, chips, add a new name); the names are added to the dive's sea life with the toast "Added to the dive's sea life: ...". `FileRef.speciesIDs`. The life list shows the first tagged photo and "Photos of it · n".
- 21 Site "Position" card "Take the position from a photo" (photos of dives there with GPS) with Undo; also in the site form.
- 22 "Timeline" on a project: oldest first; journal coral, dive royal, map sky, book paper.
- 23 "Booklet": "Make a booklet" → "Share or save the booklet": A4 PDF, "Ready: N pages"; cover, story, map, photos (2 a page, the first 40), dives table, journal. On every highlight. Not yet looked at as a printed result.
- 24 "Survey": total penetration, deepest, stations, table with running totals; "Add the survey" / "Change the survey"; drag to arrange. `Highlight.survey`.
- 25 "Team": a contact or typed name plus a role (Lead, Surveyor, Support diver, Safety diver, Photographer, Video, Boat, Land support, or own). `Highlight.team`. Colours: survey orange, team violet, booklet marigold.

### Freediving, safety and planning
- 30 Freediving › Plans "Breath-hold tables (CO2 and O2)". Text: "Dry training only — Lying down, on land, with someone near. Never in water." CO2: hold = half the best static, rests 2:00 down to 0:15. O2: rest 2:00, hold 40 % up to 80 %. Timer "Breathe"/"Hold", "I breathed", "Start the hold now", Stop; at the end "Save as a dry training session".
- 35 Site "Plan a dive here": depth, bottom time, O2 and He %, gradient factors (30/70, 40/85, 50/80, 100/100), air use, cylinder; gives the gas name, "Maximum depth of the gas" (at 1.4 and 1.6), no-stop time, way up, stops, litres and bar. Amber warning when deeper than the MOD. Calculated mark + "Bühlmann ZH-L16C ... Check it with your own computer or tables." "Save as a plan" makes a planned dive in Planning.
- 36 Trip "Emergency card" (Fill in / Change): local emergency number, nearest chamber and phone, DAN line, hospital, notes (`Trip.emergency`); Call buttons on the iPhone. Switch "Show on the Lock Screen during the trip" (`emergencyOnLockScreen`). Widget "Emergency card" (accessoryRectangular) shows only on trip days, otherwise "No trip today"; a tap opens the trip; the data goes through the app's keychain group.
- 49 Settings › Safety copies: "Last copy 3 Dec 2026 (5 days ago)"; switch "Remind me once a month to make a copy" (on by default; `copyReminderOff`); a notice 30 days after the last copy at 10:00; permission is asked only when the switch is turned on; an amber line when over a month.

### Sharing (28, `Share010`)
- Settings card "Share with <partner>": make a folder in iCloud Drive, share it (Share › Collaborate, can make changes), "Choose the shared folder". On the partner's iPhone the welcome page has "Join a shared logbook". Her parts of shared dives and her own dives come in; his side goes out. It happens each time the app is opened and with "Share now". Photos do not travel; removals never travel. "Stop sharing here" ends it on this device.

### Import (15)
- Help text on the Import card: "From Shearwater Cloud (Teric, Perdix, Petrel): open the dive log, select the dives, choose Export, then UDDF, XML or CSV, and add the file here. The database (.db) file is not read." New Shearwater XML reader (feet and °F, several dives). The CSV reader reads the two lines above the header and more column names. A date that could be month/day reads month first and says "Check the day." An unreadable file: "This file could not be read. Send it to the developer so the reader can learn it." None of this has been checked against a real file.

### Marks and texts
- New marks: see "Maps, pages and plans" in Signs. Colours: bookmark paper, measure orange (rose stays only for project map pins and the place-a-dive frame), notes magenta, page frame marigold.
- Not done: "More maps" pictures have no look until opened; measure and notes are not on a project's map card.

## 18. Version 0.10.1 (9 Dec 2026): the All keys window fits every screen
- AMS-Keys 1.1.3 (revision 74875a1): the page measures its room. 656 points or more = two columns as on the Mac; 440 up to 656 = two columns only if every line fits whole, else one; under 440 (every iPhone) = one column that scrolls when tall. Before (1.1.2) an iPhone showed it cut left and right. The Mac window is unchanged (iOS-only code in the package).
- How it works › Keys line says two columns or one. No new mark or colour meaning, no new data rule, so no new test. Looked at on iPhone 17 Pro and iPad Pro 11, day and night. Data format unchanged (3).

## 19. Version 0.10.3 (26 Dec 2026): reminders
- `NoticeQueue`: notifications change on one serial background queue; only ids no longer wanted are removed, the rest are replaced in place.
- `KitNotifier.scheduleAll` (app comes to the front; the shared file's state changes; the reminders change, here or on another device; Due soon opens; permission just given): all live reminders at once. A `kit.reminder.` notification without a live reminder is cleared, but only once the shared file has been read. Nothing while a newer version saved the file.
- `NoticePermissionLine`: refused = a line; never asked = a line and the button "Allow notifications" (`notices.allow`). Read again on every return to the app.
- `NoticesInFront` (set at launch): a reminder shows while the app is open.
- Each change also asks the system to stay awake until it is done, and keeps the planned ids on the device (`noticeQueue.planned`), so old ones can be removed even when the system does not say what waits.
- Monthly copy reminder: 30 days after the last copy at 10:00; when that has passed, the next 10:00 to come.
- A failed add shows "The notification could not be changed: <why>". Data format unchanged (3).

## 20. Version 0.10.4 (1 Jan 2027): search in long lists
- `SearchPick.swift` (the list shared by his apps, unchanged) and `Picks.swift` (this app's use of it). Search on top, ready to type in; every typed word must be in the name or the second line; names that begin with it come first; capitals and accents do not matter. Popover on iPad and Mac, sheet on iPhone with Cancel (Done where several are ticked). On a keyboard: arrows, Enter, Escape.
- Long = more than 10 names (not counting the "Not said" line). Up to 10 the old menu stays.
- `ChoiceRow` (every menu row of one choice): the same button, opening the list when long. The first line ("Not said", "Not one of my places", "Nobody", "None", "Someone not in People", "None yet", "Nothing, empty plan") stays on top. A chosen value that is not in the list is shown on the button as before and kept until another is picked. Identifier `choice-<field name>`; the list uses `-search`, `-row-<name>`.
- Places with the same name show region and country on a second line; people with the same name show what they are and where (Safety diver, Person from People, Dive centre).
- Fixed lists with 11 lines get it too: "Kind of paper" and the gear "Kind". So does "Level" on a diver's certificate (14 levels); for instructor, first aid and gas blender papers it has 5 or fewer and stays a menu. Every fixed list with 10 or fewer stays a menu.
- `ContactsRow`: more than 10 people = only the picked ones stand on the page (press one to take it off) and "Pick…" (`people-<field name>`) opens everyone, with ticks; the second line shows the roles. The same people as before are offered (by role), by name.
- Sea life "Pick from the life list" (`sealife-pick`) and the book or map menu in Side by side (`pages-book`): the list when more than 10.
- Escape and Command-S of the page wait while a list is open (Mac, and a keyboard on iPad); each list button has its own flag. Picking what is chosen already changes nothing.
- Data format unchanged (3).
