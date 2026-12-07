# The look of AMS Dive Log — binding for every screen

The owner saw the first screens on 7 Dec 2026 and said, in his words: **"More colour — I am not joking. Less padding —
I always state this. More large icons — in the whole app. Food must have an icon, temperature another, feeling one,
waves one, breath one, and so on."** He pointed at India, where people paint lorries, houses and elephants with pride.
This file says how every screen does that. The shared pieces already do most of it; a screen must not undo it.

## 1. Colour
- The page stays deep blue (`Look.bg`). Everything ON it is in strong, full colour from the paint box `Tint`
  (royal, pink, paper, marigold, green, coral, violet, sky, lime, magenta, orange, amber, red, periwinkle, ice, silver, rose).
  `tint.color` is the colour; `tint.ink` is the colour of words and symbols ON a fill of it. Never teal, never grey fills.
- Every part has its own colour (`Part.tint`); it arrives by itself as `@Environment(\.partTint)` and as SwiftUI's `.tint`.
  A sheet opened from a part inherits it; a sheet opened from elsewhere gets `.part(Part.x.tint)`.
- `Card` paints itself in the colour of its `Heading` (found from the heading's words), else in the part's colour.
- `MainButtonStyle` (full colour), `SmallButtonStyle` (outline in colour), `Chip` (full colour when on) take the part's colour.
- No symbol is grey. `Image(systemName:)…foregroundStyle(Look.quiet)` for an icon is a fault: use `IconBadge` or a `Tint` colour.
  `Look.quiet` is only for small explaining words.
- Where a thing has a natural colour, use it: a water choice or water row in `Look.water(w)`; a list row's leading badge in
  the colour that says what it is (a kind of dive, a kind of gear, a role). Give rows of one list DIFFERENT colours when
  they are different kinds — a list of twelve identical blue rows is a fault.
- Charts: bars and lines in `Tint` colours, one colour per series.
- Meaning stays with these marks only (each with its word): the round dot = the water of a dive; the golden star;
  amber "To check"; red "Overdue"; the lock "Private". Do not invent a new meaning for a colour.

## 2. Less padding
- `Page` and `Card` already carry the only outer padding (8). Do not add `.padding()` round a card's content, a row or a group.
- Bare `.padding()` (16 pt) is forbidden. Allowed inside a screen: horizontal ≤ 8, vertical ≤ 4.
- `VStack` spacing ≤ 6 (4 inside a card), `HStack` spacing ≤ 8. No `Spacer().frame(height:)`, no empty `Text("")`,
  no `Divider()` with padding round it.
- A row is as tall as its icon (34–40) — no extra `minHeight` above 40 except the main button (40–48).
- Never repeat the page title as a heading under the title bar. No tall title rows (`Page` makes titles inline).
- An explaining sentence is one footnote line, not a paragraph; cut it if the screen already says it.

## 3. Large icons — everywhere
- Every field of an editor is one of the row pieces (`TextRow`, `NumberRow`, `OptNumberRow`, `IntRow`, `NoteRow`,
  `ChoiceRow`, `ToggleRow`, `DayRow`, `TimeRow`, `MarkRow`, `ContactsRow`, `SiteRow`) or a `FieldBox(name:)`. Each draws
  a 38-pt icon in its own colour, found from the field's NAME by `FieldIcon` (Icons.swift). A field with an empty name
  has no icon: give it its name.
- Every fact on a page is a `Fact("Name", "value")`: a 32-pt icon, the name in colour, the figure under it.
  Facts sit side by side in a `FactGrid { }` (or `Flow`) — never one per line when two fit.
- Fields side by side go in a `FieldGrid { }` (two on an iPhone, more on a wide window). Never three in an `HStack`.
- Every row of a list starts with an `IconBadge(symbol:tint:size:)` of 34–40 pt. Every heading is a `Heading("…", symbol:)`.
- Every empty place is an `EmptyInvite` (56-pt icon).
- If `FieldIcon` does not know a name (it shows a silver tag), add ONE line for it in Icons.swift, ONLY between your own
  lane's two marker lines (`// ▼ lane <yours> adds its lines here ▼`). Pick an SF Symbol that exists in SF Symbols 5
  (filled where there is one) and a `Tint` that fits the meaning; longer words win over shorter ones.

## 4. What stays
- Cancel and Save on every editor (`FormSheet`); the main button full colour; equal size for buttons side by side.
- A figure sits directly beside or under its name. "Remove", never "Delete". Drag to arrange, never arrows.
- Every `accessibilityIdentifier` stays exactly as it is (tests and picture runs find things by them).
- No change to what is stored, to rules in `Core/`, or to the shared files: `Theme.swift`, `PagePieces.swift`,
  `FilePieces.swift`, `MainView.swift`, `Parts.swift`, `Store.swift`, `DiveLogApp.swift`. Need something there? Say so in your report.
