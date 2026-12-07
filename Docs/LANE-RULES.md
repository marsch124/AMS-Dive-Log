# Lane rules — AMS Dive Log 0.1 (read all of it before you write a line)

You are one of several helpers building one app at the same time, each in your OWN copy of the repository (a git worktree) on your own branch. The owner is not technical; the lead (who briefed you) merges your branch.

## Read first
1. `Docs/PICKS.md` — what the owner chose. Build exactly that.
2. `Core/Sources/DiveCore/Model.swift` (the records), `Kinds.swift` (the choices), `Rules.swift` (the rules that exist), `AppData.swift`, `Sample.swift` (invented data).
3. `App/Sources/Store.swift` (only its public parts), `Theme.swift`, `PagePieces.swift`, `FilePieces.swift`, `Parts.swift`, `MainView.swift`.
4. For your part, the experts' notes (read-only, NOT in git): `/Users/martinschabbauer/Developer/AMS-Dive-Log/Docs/research/panel_scuba.md`, `panel_technical.md`, `panel_freediving.md`, `panel_design.md` — search them for your part's words; do not read all four whole.

## Where you work
- ONLY in your own worktree folder (given in your brief). Never touch `~/Developer/AMS-Dive-Log` itself (reading `Docs/research` there is fine), another lane's worktree, another app, the owner's iCloud or Documents folders, Notion, or any real data.
- ONLY your lane's stub file (`App/Sources/Lane<Yours>.swift`) plus NEW files whose names start with your lane's prefix (given in your brief), in `App/Sources/`, `Core/Sources/DiveCore/`, `Core/Tests/DiveCoreTests/`, `UITests/`.
- Shared files (`Model.swift`, `Kinds.swift`, `Rules.swift`, `AppData.swift`, `Sample.swift`, `Store.swift`, `Theme.swift`, `PagePieces.swift`, `FilePieces.swift`, `Parts.swift`, `MainView.swift`, `project.yml`): avoid. If you truly must, keep the edit to a few ADDED lines (never reorder, never reformat) and name it in your report. New rules go in your own Core file as `extension`s.
- Other lanes' screens exist as stubs and will be real after the merge. Call them by name, never rebuild them: `DivePage(diveID:)`, `DiveEditor(...)`, `DrawingSheet(title:startDrawing:onDone:)`, `OldBooksScreen()`, `BookPage(bookID:)`, `SessionPage(sessionID:)`, `SessionEditor(sessionID:)`, `CompetitionPage(competitionID:)`, `CertificatePage(certificateID:)`, `HighlightPage(highlightID:)`, `SitePage(siteID:)`, `ContactPage(contactID:)`, `TripPage(tripID:)`, `LifeListScreen()`, `GearPage(gearID:)`, `PrintButton(.dive(id))`, `ImportScreen()`, `DiveProfileView(fileIDs:)`, `WetNotes.read(_:)`, `GuideView()`, `WhatsNewView()`. Read their doc comments in the `Lane*.swift` stubs. If a stub names your lane, keep its type name and inputs exactly.
- To open another page: `NavigationLink(value: Route.dive(id)) { … }` (see `Route` in `Parts.swift`). A sheet for editing: `.sheet { DiveEditor(diveID: id) }`.
- Never start a simulator, never run UI tests, never open the app on screen (other work is using the screen and the simulators; the Mac is busy — build as seldom as you can). You build and run rule tests only:
  - `swift test --package-path Core` (seconds; run it often)
  - `xcodegen generate && xcodebuild -project AMSDiveLog.xcodeproj -scheme AMSDiveLog -destination 'platform=macOS' -derivedDataPath build CODE_SIGNING_ALLOWED=NO build 2>&1 | grep -E "error|BUILD" | sort -u | head -40`
  - once, at the end, the same with `-destination 'generic/platform=iOS Simulator'` (it only compiles; it starts nothing).
  All three must pass before you commit. Commit on your branch (`git add -A && git commit -m "<lane>: …"`), do not push, do not merge. The app builds for iOS 26 and macOS 26; things that exist on one only go inside `#if os(iOS)` / `#if os(macOS)`.

## Data — nothing may ever be lost, nothing real in the repository
- All records go through `Store` (`@EnvironmentObject var store: Store`): `store.put(record, in: \.dives)`, `store.putAll(records, in: \.sites)`, `store.remove(id, in: \.dives, undoWord: "Dive")` (shows Undo), `store.markChecked(id, in: \.dives)`, `store.updateSettings { $0.… }`. Never write `divelog.json` yourself. Every change is logged by `Store`.
- Files (photos, scans, PDFs, signatures, sketches, computer files) are plain files beside the records: `store.addFile(bytes, ext: "jpg", kind: "photo", name:, caption:, day:) -> String?` gives the file's id to keep on the record; show with `FileThumb`, `FileStrip`, `FileViewer`, `PDFPageView`; read with `store.fileURL(id)` / `store.fileData(id)`. A file may still be on its way from iCloud: handle nil calmly ("Still coming from iCloud").
- Read with `store.data.live(store.data.dives)` (leaves out removed ones) and the lookups in `AppData.swift` / `Rules.swift` (`data.dives(of:)`, `data.part(dive, diverID)`, `data.placeName(dive)`, `Numbers.…`, `Milestones.…`, `DueRules.…`, `Calc.…`, `PersonalBests.…`, `Completeness.of(…)`). The two divers: `store.me`, `store.partner`, `store.name(of:)`.
- The model is meant to be complete. A new STORED field only if you truly need it: add `@D public var name: T = default` to the record in `Model.swift` (a missing key reads as the type's fallback: "" / 0 / false / [] / nil — so never store a Bool whose natural default is true; store its opposite), say so in your report. Never rename or remove a stored field. Choices are stored as plain strings with typed helpers in `Kinds.swift`.
- Invented data only, everywhere (code, tests, comments, samples): divers "Erik Testsson" and "Maria Testsson", the sites and people in `Sample.swift`, invented values. Never the owner's name, his wife's name, real people, real certificate numbers.
- Numbers: metres and bar, one decimal where it matters (`Num.text`), a space as thousands separator (`Num.grouped`), minutes via `Num.minutes`. Dates via `Day.shown` ("14 Aug 2026"; a day may be partial: "June 2019", "1998"). A year is never grouped ("2026", not "2 026": use `Text(verbatim:)` or `String(year)`).
- Nothing private in side channels: no `print`/log of record contents; a reminder on the lock screen never names a medical thing.

## Look
- ALWAYS deep blue: `Look.bg` page, `Look.card` cards, `Look.field` fields, `Look.line` lines, white text, `Look.quiet` for second-rank text. There is no bright look; never use system backgrounds or `Color.primary` tricks that assume one.
- Pages are `Page { Card { … } }` with `Heading("…", symbol:)`, `Fact("Max depth", "32.4 m")`, `Chip`, `Flow`, `EmptyInvite`. NO SwiftUI `Form`, no `List` with system look (a `LazyVStack` of rows in cards; a long list must stay fast with 3,000 dives).
- Editing is `FormSheet(title:saveWord:canSave:onSave:) { … }` (it brings Cancel and Save, and Escape = Cancel on the Mac) with `TextRow`, `NoteRow`, `NumberRow`, `OptNumberRow`, `IntRow`, `ChoiceRow`, `ToggleRow`, `DayRow`, `TimeRow`, `MarkRow`, `SiteRow`, `ContactsRow`. Pick, don't type, wherever a choice exists. In a note box Enter makes a new line, it never saves.
- COLOURS MEAN WATER ONLY: `Look.water(.tropical)` yellow, `.home` green, `.deep` blue, `.ice` white, `.pool` light blue — shown with `WaterDot` / `WaterLabel` on dives, sites, sessions. Never use these colours for anything else (not for parts, not for scuba vs freediving, not for good/bad). NEVER teal or turquoise. Red (`OverdueMark`) means only "overdue".
- Marks, each ONE meaning in the whole app, never alone without their word where there is room: `StarMark` (white star = a round-number dive or a first), `ToCheckMark` (a best guess to check), `CompletenessMark` (how complete a dive is), `CalculatedMark` (worked out by the app, can be changed), `OverdueMark`, `PrivateMark`. Need another mark? Do NOT invent one silently: use words, and say so in your report.
- Icons: Apple's SF Symbols only (`Image(systemName:)`). No emoji, no glow.
- Compact: minimal padding, Apple's standard text styles only (`.headline`, `.body`, `.subheadline`, `.footnote` — never a fixed size), rows as tall as their words; every tappable thing keeps a 44 × 44 pt hit area on iPhone.
- The main button of a page is ALWAYS full colour: `.buttonStyle(MainButtonStyle())`; lesser buttons `.buttonStyle(SmallButtonStyle())`. Never grey. Buttons side by side have the same width and height. A button that is only a symbol gets a word unless everyone knows it (+ and the gear).
- A figure stands directly BESIDE its name ("32.4 m max depth", "Dives 2 380") — never alone at the far right of a row.
- Order is changed by drag and drop, never by arrow buttons. A drag or press-and-hold step is said in words on the screen itself. A line leaving a list is "Remove" (never "Delete"), with Undo.
- When a tap is not obvious, the screen says what it does. Empty screens invite ("Log your first dive"), never apologise.
- iPhone: no empty rows; a heading shares the top with its button. Mac: it is a Mac app, not a wide iPhone — sheets get `frame(minWidth:minHeight:)`, main actions get keyboard shortcuts, files can be dropped where it fits.
- Charts (Swift Charts): calm, white/quiet lines on blue, a one-sentence summary above each, real values as dots or bars on a true axis.
- Every main thing gets `.accessibilityIdentifier("<part>.<thing>")`; rows get a full spoken label.

## Words
- English, plain, short, sentence case. Use divers' own words (max depth, bottom time, surface interval, SAC, deco stop, MOD, announced performance, white card). Notes the user typed stay as typed (often Swedish).
- The app records. It never judges a dive, never gives medical or decompression advice, never says "safe". Calculated values say they are calculated.
- Code comments and identifiers in English; comments say WHY.

## Tests (lean)
- Every new RULE gets one small test in `Core/Tests/DiveCoreTests/<Lane>Tests.swift` (seconds). Put rules in Core (no SwiftUI there) so they can be tested.
- Every new SCREEN gets ONE screen test in `UITests/<Lane>UITests.swift` that finds things by identifier, launching with `["-uiTesting", "-sample", "-open:<part>"]` (see `UITests/BoardUITests.swift` and `RunMode` in `Theme.swift`; `-show:<key>` may open a sheet of yours — read `RunMode.showKey` in your screen). Write it; do NOT run it.

## Your report (at most 25 lines)
1. What you built, screen by screen, with the exact words and numbers a user sees with the sample data.
2. Files changed/added; any shared file touched and why; any new stored field; any new mark or signal colour.
3. Hooks the lead must wire after the merge.
4. What you did not finish, what you could not check, and anything you are unsure of. Say it plainly — an honest gap is fine, a hidden one is not.
