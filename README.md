# AMS Dive Log

A dive log for two divers on iPhone, iPad and Mac: scuba (recreational, technical, wreck, cave, ice), freediving
(sessions, competitions, personal bests), old paper logbooks typed in beside their scanned pages, certificates,
an instructor's career, highlights, dive sites, people, trips, equipment, planning and checklists.

- `Core/` — the Swift package **DiveCore**: the records and every rule, no screens. `swift test --package-path Core`.
- `App/` — the SwiftUI app for iOS and macOS. `Widget/` — the "Log a dive" button for the iPhone's home screen.
- `Docs/` — `SPEC.md` (every detail), `PICKS.md` (what the owner chose), `LANE-RULES.md` (how helpers build a part).
- `Tools/` — `make-icon.swift` draws the app icon; `release.sh` archives and uploads (keys are kept outside this repository).

The project file is made with XcodeGen: `xcodegen generate`, then open `AMSDiveLog.xcodeproj`.

The data lives in the owner's iCloud, never here. Everything in this repository is invented:
the divers "Erik Testsson" and "Maria Testsson", their dives, sites and people.
