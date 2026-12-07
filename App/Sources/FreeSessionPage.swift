import SwiftUI
import DiveCore

/// One freediving day: readiness, place, conditions, people, every dive in order, notes, photos.
struct SessionPage: View {
    let sessionID: String
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var changing = false

    var body: some View {
        Group {
            if let s = store.data.session(sessionID) { content(s) }
            else { Page { EmptyInvite(symbol: "lungs", title: "This session is not here any more.") } }
        }
        .sheet(isPresented: $changing) { SessionEditor(sessionID: sessionID) }
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    @ViewBuilder private func content(_ s: FreeSession) -> some View {
        let kind = SessionKind(rawValue: s.kind)
        let place = store.data.placeName(s)
        let isDry = s.kind == SessionKind.dry.rawValue
        Page {
            Card {
                HStack(spacing: 8) {
                    Text(verbatim: Day.shown(s.day)).font(.title3.weight(.semibold))
                    if s.starred { StarMark() }
                    if !s.meta.toCheck.isEmpty { ToCheckMark() }
                    Spacer(minLength: 0)
                    if !s.timeStart.isEmpty { Text(verbatim: s.timeStart).foregroundStyle(Look.quiet) }
                }
                Flow(spacing: 10) {
                    Label(kind?.title ?? s.kind, systemImage: kind?.symbol ?? "lungs").font(.subheadline)
                    if !isDry { WaterLabel(water: s.water) }
                    if s.diverID != store.me?.id, !s.diverID.isEmpty { Text(store.name(of: s.diverID)).font(.subheadline).foregroundStyle(Look.quiet) }
                }
                if !place.isEmpty {
                    if let site = store.data.site(s.siteID) {
                        NavigationLink(value: Route.site(site.id)) { Label(place, systemImage: "mappin").font(.subheadline).frame(minHeight: 36) }.buttonStyle(.plain)
                    } else { Label(place, systemImage: "mappin").font(.subheadline) }
                }
                if let trip = store.data.trip(s.tripID) {
                    NavigationLink(value: Route.trip(trip.id)) { Label(trip.name, systemImage: "airplane").font(.subheadline).frame(minHeight: 36) }.buttonStyle(.plain)
                }
                Button { changing = true } label: { Label("Change", systemImage: "pencil") }
                    .buttonStyle(MainButtonStyle()).accessibilityIdentifier("session.change")
            }

            Card {
                Heading("Readiness before", symbol: "gauge.with.dots.needle.33percent")
                let r = s.readiness
                if r.sleep + r.food + r.body + r.mind == 0 && r.note.isEmpty {
                    Text("Not said.").font(.subheadline).foregroundStyle(Look.quiet)
                } else {
                    Flow(spacing: 14) {
                        mark("Sleep", r.sleep); mark("Food", r.food); mark("Body", r.body); mark("Mind", r.mind)
                    }
                    if !r.note.isEmpty { Text(r.note).font(.subheadline) }
                }
            }

            if !isDry && (s.waterTemp != nil || s.visibility != nil || !s.suit.isEmpty || s.weightKg > 0) {
                Card {
                    Heading("Conditions", symbol: "thermometer.medium")
                    Flow(spacing: 14) {
                        if let t = s.waterTemp { Fact("Water", Num.text(t) + " °C") }
                        if let v = s.visibility { Fact("Visibility", Num.text(v) + " m") }
                        if !s.suit.isEmpty { Fact("Suit", s.suit) }
                        if s.weightKg > 0 { Fact("Weight", Num.text(s.weightKg) + " kg") }
                    }
                }
            }

            let buddies = s.buddyIDs.compactMap { store.data.contact($0) }
            if !buddies.isEmpty || store.data.contact(s.safetyID) != nil {
                Card {
                    Heading("Buddies and safety", symbol: "person.2")
                    ForEach(buddies) { c in person("Buddy", c) }
                    if let c = store.data.contact(s.safetyID) { person("Safety", c) }
                }
            }

            Card {
                Heading(isDry ? "Exercises" : "Dives", symbol: "lungs")
                if s.dives.isEmpty { Text("No dives written down. Use Change to add them.").font(.subheadline).foregroundStyle(Look.quiet) }
            }
            ForEach(Array(s.dives.enumerated()), id: \.element.id) { i, f in diveCard(i + 1, f, isDry: isDry) }

            if !s.followUpDay.isEmpty {
                Card {
                    Heading("Look back", symbol: "bell")
                    Fact("Look back on", Day.shown(s.followUpDay))
                    Chip(title: "Done", symbol: "circle", on: s.followUpDone) { var c = s; c.followUpDone.toggle(); store.saveFreeSession(c) }
                    PrivateMark()
                }
            }
            if !s.notes.isEmpty { Card { Heading("Notes", symbol: "note.text"); Text(s.notes).font(.subheadline) } }
            if !s.photoFileIDs.isEmpty { Card { FileStrip(title: "Photos", ids: .constant(s.photoFileIDs), editable: false, day: s.day) } }

            Button("Remove this session") {
                store.remove(s.id, in: \.sessions, undoWord: "Session")
                dismiss()
            }
            .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("session.remove")
        }
        .navigationTitle(Day.shown(s.day))
    }

    private func mark(_ name: String, _ v: Int) -> some View { Fact(name, v == 0 ? "not said" : "\(v) of 5") }

    private func person(_ role: String, _ c: Contact) -> some View {
        NavigationLink(value: Route.contact(c.id)) {
            HStack(spacing: 6) { Text(role).foregroundStyle(Look.quiet); Text(c.name); Spacer(minLength: 0); Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Look.quiet) }
                .font(.subheadline).frame(minHeight: 36).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    private func diveCard(_ n: Int, _ f: FreeDive, isDry: Bool) -> some View {
        let dis = Discipline.of(f.discipline)
        return Card {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Dive \(n)").font(.footnote).foregroundStyle(Look.quiet)
                if let dis {
                    Text(verbatim: f.discipline + " " + FreeFormat.value(PersonalBests.value(f), discipline: f.discipline)).font(.headline)
                    Text(dis.title).font(.subheadline).foregroundStyle(Look.quiet)
                } else if isDry {
                    Text(f.note.isEmpty ? "Exercise" : f.note).font(.headline)
                }
            }
            Flow(spacing: 14) {
                if let dis, dis.measure != .seconds, f.seconds > 0 { Fact("Time", FreeFormat.time(f.seconds)) }
                if isDry, dis == nil, f.seconds > 0 { Fact("Time", Num.minutes(f.seconds / 60)) }
                if f.equalising > 0 { Fact("Equalising", "\(f.equalising) of 5") }
                if f.mind > 0 { Fact("Mind", "\(f.mind) of 5") }
                if f.body > 0 { Fact("Body", "\(f.body) of 5") }
                if f.contractionsAt > 0 {
                    Fact("Contractions at", dis?.measure == .seconds ? FreeFormat.time(f.contractionsAt) : Num.text(f.contractionsAt) + " m")
                }
                if dis != nil { Text(f.unclean ? "Not clean" : "Clean").font(.subheadline) }
            }
            if !f.event.isEmpty {
                HStack(spacing: 8) { Text(FreeRules.eventTitle(f.event)).font(.subheadline.weight(.semibold)); PrivateMark() }
                if !f.eventNotes.isEmpty { Text(f.eventNotes).font(.subheadline) }
            }
            if !f.note.isEmpty, dis != nil { Text(f.note).font(.subheadline).foregroundStyle(Look.quiet) }
        }
        .accessibilityIdentifier("session.dive.\(n)")
    }
}
