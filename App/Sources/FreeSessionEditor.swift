import SwiftUI
import DiveCore

/// A time typed as minutes and seconds ("5" min "12" s).
struct FreeTimeRow: View {
    let name: String
    @Binding var seconds: Double
    var body: some View {
        FieldBox(name: name) {
            HStack(spacing: 6) {
                IntRow("", value: Binding(get: { FreeRules.split(seconds: seconds).minutes }, set: { seconds = FreeRules.join(minutes: $0, seconds: FreeRules.split(seconds: seconds).seconds) }), unit: "min")
                IntRow("", value: Binding(get: { FreeRules.split(seconds: seconds).seconds }, set: { seconds = FreeRules.join(minutes: FreeRules.split(seconds: seconds).minutes, seconds: $0) }), unit: "s")
            }
        }
    }
}

/// Fast at the water's edge: day, place, kind, readiness, buddies, then one row per dive.
/// A new session starts from the last one (place, water, kind, buddies); a new dive row from the last dive.
struct SessionEditor: View {
    var sessionID: String? = nil
    @EnvironmentObject var store: Store
    @State private var s = FreeSession()
    @State private var loaded = false
    @State private var saved = false
    @State private var isNew = true

    var body: some View {
        let kind = SessionKind(rawValue: s.kind) ?? .depth
        let isDry = kind == .dry
        FormSheet(title: isNew ? "Log a session" : "Change session", canSave: Day.isValid(s.day) && !s.kind.isEmpty, onSave: save) {
            Card {
                Heading("When and where", symbol: "calendar")
                DayRow("Day", day: $s.day)
                FieldBox(name: "Kind of session") {
                    Flow {
                        ForEach(SessionKind.allCases) { k in
                            Chip(title: k.title, symbol: k.symbol, on: s.kind == k.rawValue) { pickKind(k) }.part(k.tint)
                        }
                    }
                }
                FieldGrid(minimum: 170) {
                    TimeRow("Time of day", time: $s.timeStart)
                    if store.partner != nil {
                        ChoiceRow("Diver", selection: $s.diverID, options: store.data.liveDivers.map { ($0.id, $0.firstName) }, none: nil)
                    }
                }
                SiteRow(siteID: $s.siteID, siteName: $s.siteName)
                if !isDry {
                    FieldBox(name: "Water") {
                        Flow { ForEach(Water.allCases) { w in
                            let on = s.water == w.rawValue
                            HStack(spacing: 6) { WaterDot(water: w.rawValue, size: 12); Text(w.title).font(.subheadline.weight(on ? .semibold : .regular)) }
                                .padding(.horizontal, 10).frame(minHeight: 36)
                                .background(on ? Look.water(w).opacity(0.30) : Look.water(w).opacity(0.08), in: Capsule())
                                .overlay(Capsule().stroke(Look.water(w), lineWidth: on ? 2 : 1))
                                .contentShape(Capsule())
                                .onTapGesture { s.water = on ? "" : w.rawValue }
                                .accessibilityAddTraits(.isButton)
                        } }
                    }
                }
            }
            Card {
                Heading("Readiness before", symbol: "gauge.with.dots.needle.33percent")
                MarkRow("Sleep", value: $s.readiness.sleep)
                MarkRow("Food", value: $s.readiness.food)
                MarkRow("Body", value: $s.readiness.body)
                MarkRow("Mind", value: $s.readiness.mind)
                TextRow("How I feel", text: $s.readiness.note)
            }
            Card {
                Heading(isDry ? "Exercises" : "Dives", symbol: "lungs")
                if s.dives.isEmpty { Text(isDry ? "Add what you did: a table, stretching, a walk." : "Add the first dive.").font(.footnote).foregroundStyle(Look.quiet) }
            }
            ForEach($s.dives) { $f in
                FreeDiveEditorRow(dive: $f, number: (s.dives.firstIndex { $0.id == f.id } ?? 0) + 1, kind: kind) {
                    s.dives.removeAll { $0.id == f.id }
                }
            }
            Button { s.dives.append(FreeRules.nextDive(after: s.dives.last, kind: kind)) } label: { Label(isDry ? "Add an exercise" : "Add a dive", systemImage: "plus") }
                .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("free.editor.addDive")
            if FreeRules.hasEvent(s) {
                Card {
                    HStack { Heading("Look back", symbol: "bell"); PrivateMark() }
                    DayRow("Look back on", day: $s.followUpDay)
                    Text("It shows once in Due soon on that day. It does not say what happened.").font(.footnote).foregroundStyle(Look.quiet)
                }
            }
            if !isDry {
                Card {
                    Heading("Conditions", symbol: "thermometer.medium")
                    FieldGrid {
                        OptNumberRow("Water temperature", value: $s.waterTemp, unit: "°C")
                        OptNumberRow("Visibility", value: $s.visibility, unit: "m")
                        TextRow("Suit", text: $s.suit)
                        NumberRow("Weights", value: $s.weightKg, unit: "kg")
                    }
                }
            }
            Card {
                Heading("Buddies and safety", symbol: "person.2")
                ContactsRow(name: "Buddies", ids: $s.buddyIDs, roles: [.buddy])
                ChoiceRow("Safety diver", selection: $s.safetyID, options: store.data.live(store.data.contacts).sorted { $0.name < $1.name }.map { ($0.id, $0.name) }, none: "Nobody",
                          details: DivePicks.peopleTwins(store.data.live(store.data.contacts)))
            }
            Card {
                NoteRow("Notes", text: $s.notes)
                FileStrip(title: "Photos", ids: $s.photoFileIDs, day: s.day)
            }
        }
        .onAppear(perform: load)
        .onChange(of: s.siteID) { _, id in if let w = store.data.site(id)?.water, !w.isEmpty, s.kind != SessionKind.dry.rawValue { s.water = w } }
        .onChange(of: FreeRules.hasEvent(s)) { _, has in
            if has { if s.followUpDay.isEmpty { s.followUpDay = FreeRules.defaultFollowUp(day: s.day) } } else { s.followUpDay = ""; s.followUpDone = false }
        }
        // A session made from a plan that is cancelled leaves nothing behind.
        .onDisappear { if !saved, s.meta.origin == "plan-draft" { store.remove(s.id, in: \.sessions) } }
    }

    private func pickKind(_ k: SessionKind) {
        s.kind = k.rawValue
        if k == .pool || k == .staticHold, s.water.isEmpty { s.water = Water.pool.rawValue }
        // The first row of a new session follows the kind.
        if isNew, s.dives.count == 1, FreeRules.isBlank(s.dives[0]) { s.dives = [FreeRules.nextDive(after: nil, kind: k)] }
        // A discipline that does not belong to the kind becomes the kind's first one while the row is still empty.
        for i in s.dives.indices where FreeRules.isBlank(s.dives[i]) { s.dives[i] = FreeRules.nextDive(after: nil, kind: k) }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let id = sessionID, let found = store.data.session(id) { s = found; isNew = false; return }
        let me = store.me?.id ?? ""
        let last = FreeRules.lastSession(store.data, diverID: me)
        s = FreeRules.newSession(after: last, diverID: me, today: Day.today)
        let kind = SessionKind(rawValue: s.kind) ?? .depth
        s.dives = [FreeRules.nextDive(after: nil, kind: kind)]
    }

    private func save() {
        var out = s
        out.dives = out.dives.filter { !FreeRules.isBlank($0) }
        if out.diverID.isEmpty { out.diverID = store.me?.id ?? "" }
        saved = true
        store.saveFreeSession(out)
    }
}

/// One dive: discipline, the number the discipline needs, quick marks, contractions, clean or not, an event.
struct FreeDiveEditorRow: View {
    @Binding var dive: FreeDive
    let number: Int
    let kind: SessionKind
    let onRemove: () -> Void
    var body: some View {
        let dis = Discipline.of(dive.discipline)
        let options: [(value: String, title: String)] = (kind.disciplines + (dis.map { d in kind.disciplines.contains(d) ? [] : [d] } ?? [])).map { ($0.rawValue, "\($0.rawValue) · \($0.title)") }
        let tint = dis?.tint ?? kind.tint
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                IconBadge(symbol: dis?.symbol ?? "figure.flexibility", tint: tint, size: 38)
                Text(kind == .dry ? "Exercise \(number)" : "Dive \(number)").font(.headline).foregroundStyle(tint.color)
                Spacer()
                Button("Remove") { onRemove() }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("free.editor.removeDive.\(number)")
            }
            if kind == .dry {
                FieldGrid {
                    TextRow("Exercise (a table, stretching …)", text: $dive.note)
                    NumberRow("Time", value: Binding(get: { dive.seconds / 60 }, set: { dive.seconds = $0 * 60 }), unit: "min")
                }
            } else {
                FieldGrid {
                    ChoiceRow("Discipline", selection: $dive.discipline, options: options, none: nil)
                    switch dis?.measure {
                    case .distance: NumberRow("Distance", value: $dive.distance, unit: "m")
                    case .depth: NumberRow("Depth", value: $dive.depth, unit: "m")
                    default: EmptyView()
                    }
                }
                if dis?.measure == .seconds { FreeTimeRow(name: "Hold time", seconds: $dive.seconds) }
                if let dis, dis.measure != .seconds { FreeTimeRow(name: "Dive time", seconds: $dive.seconds) }
                if dis?.measure == .depth { MarkRow("Equalising", value: $dive.equalising) }
                MarkRow("Mind", value: $dive.mind)
                MarkRow("Body", value: $dive.body)
                FieldGrid {
                    NumberRow("First contractions at", value: $dive.contractionsAt, unit: dis?.measure == .seconds ? "s" : "m")
                    ChoiceRow("Something happened", selection: $dive.event,
                              options: [("lmc", "Loss of motor control"), ("blackout", "Blackout")], none: "Nothing happened")
                }
                ToggleRow("Not clean (pulled, turned early, bad surface protocol)", isOn: $dive.unclean)
                if !dive.event.isEmpty {
                    PrivateMark()
                    NoteRow("Plain facts: depth, time, who helped, how long to recover", text: $dive.eventNotes)
                }
                TextRow("Note", text: $dive.note)
            }
        }
        .freePanel(tint)
        .accessibilityIdentifier("free.editor.dive.\(number)")
    }
}
