import SwiftUI
import DiveCore

struct FreePlansSection: View {
    @EnvironmentObject var store: Store
    var body: some View {
        let plans = store.data.live(store.data.plans).sorted { ($0.startDay, $0.meta.createdAt) > ($1.startDay, $1.meta.createdAt) }
        if plans.isEmpty {
            EmptyInvite(symbol: "calendar", title: "Plan your training in weeks: a static block, a depth build-up.")
        } else {
            LazyVStack(spacing: 6) {
                ForEach(plans) { p in
                    let pr = FreeRules.progress(p)
                    NavigationLink { PlanPage(planID: p.id) } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(p.name.isEmpty ? "Training plan" : p.name).font(.headline)
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Look.quiet)
                            }
                            Flow(spacing: 8) {
                                if !p.goal.isEmpty { Text("Goal: " + p.goal).font(.subheadline) }
                                Text(verbatim: "Starts " + Day.shown(p.startDay)).font(.subheadline).foregroundStyle(Look.quiet)
                                Text(p.weeks.count == 1 ? "1 week" : "\(p.weeks.count) weeks").font(.subheadline).foregroundStyle(Look.quiet)
                            }
                            ProgressView(value: pr.fraction).tint(Look.action)
                            Text(pr.text).font(.footnote).foregroundStyle(Look.quiet)
                        }
                        .padding(10).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .background(Look.card, in: RoundedRectangle(cornerRadius: 12))
                        .contentShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("plan.row.\(p.id)")
                }
            }
        }
    }
}

/// A plan: weeks with planned sessions. A planned session is ticked done by hand, or by logging it.
struct PlanPage: View {
    let planID: String
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var changing = false
    @State private var logging: FreeTarget?

    var body: some View {
        Group {
            if let p = store.data.live(store.data.plans).first(where: { $0.id == planID }) { content(p) }
            else { Page { EmptyInvite(symbol: "calendar", title: "This plan is not here any more.") } }
        }
        .sheet(isPresented: $changing) { PlanEditor(planID: planID) }
        .sheet(item: $logging) { t in SessionEditor(sessionID: t.id) }
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    @ViewBuilder private func content(_ p: TrainingPlan) -> some View {
        let pr = FreeRules.progress(p)
        Page {
            Card {
                Text(p.name.isEmpty ? "Training plan" : p.name).font(.title3.weight(.semibold))
                if !p.goal.isEmpty { Fact("Goal", p.goal) }
                Fact("Week 1 starts", Day.shown(p.startDay))
                ProgressView(value: pr.fraction).tint(Look.action)
                Text(pr.text).font(.subheadline)
                Button { changing = true } label: { Label("Change", systemImage: "pencil") }
                    .buttonStyle(MainButtonStyle()).accessibilityIdentifier("plan.change")
            }
            ForEach(Array(p.weeks.enumerated()), id: \.element.id) { wi, w in
                Card {
                    HStack(alignment: .firstTextBaseline) {
                        Text(w.title.isEmpty ? "Week \(wi + 1)" : w.title).font(.headline)
                        if !w.goal.isEmpty { Text(w.goal).font(.subheadline).foregroundStyle(Look.quiet) }
                        Spacer(minLength: 0)
                        Text(FreeRules.progress(w).text).font(.footnote).foregroundStyle(Look.quiet)
                    }
                    ForEach(w.sessions) { ps in plannedRow(p, wi, ps) }
                    if w.sessions.isEmpty { Text("Nothing planned this week.").font(.subheadline).foregroundStyle(Look.quiet) }
                }
            }
            if !p.notes.isEmpty { Card { Heading("Notes", symbol: "note.text"); Text(p.notes).font(.subheadline) } }
            Button("Remove this plan") {
                store.remove(p.id, in: \.plans, undoWord: "Plan")
                dismiss()
            }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("plan.remove")
        }
        .navigationTitle(p.name.isEmpty ? "Training plan" : p.name)
    }

    private func plannedRow(_ p: TrainingPlan, _ wi: Int, _ ps: PlannedSession) -> some View {
        let day = FreeRules.day(of: ps, weekIndex: wi, plan: p)
        let linked = FreeRules.linkedSessions(store.data, plannedID: ps.id)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(FreeRules.weekdayName(ps.weekday)).font(.subheadline).foregroundStyle(Look.quiet)
                if !day.isEmpty { Text(verbatim: Day.shown(day)).font(.footnote).foregroundStyle(Look.quiet) }
            }
            Text(ps.what.isEmpty ? "Session" : ps.what).font(.body)
            Flow(spacing: 8) {
                Chip(title: "Done", symbol: "circle", on: ps.done) { toggle(p, wi, ps) }
                    .accessibilityIdentifier("plan.done.\(ps.id)")
                ForEach(linked) { s in
                    NavigationLink(value: Route.session(s.id)) {
                        Label("Logged " + Day.shown(s.day), systemImage: "arrow.right.circle").font(.subheadline).frame(minHeight: 32)
                    }.buttonStyle(.plain)
                }
                if linked.isEmpty {
                    Button("Log this session") { log(p, wi, ps) }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("plan.log.\(ps.id)")
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func toggle(_ p: TrainingPlan, _ wi: Int, _ ps: PlannedSession) {
        var out = p
        if let i = out.weeks[wi].sessions.firstIndex(where: { $0.id == ps.id }) { out.weeks[wi].sessions[i].done.toggle(); store.put(out, in: \.plans) }
    }

    /// The session record is made first (marked as a draft), then opened by its id; Cancel removes it again.
    private func log(_ p: TrainingPlan, _ wi: Int, _ ps: PlannedSession) {
        let me = store.me?.id ?? p.diverID
        let draft = FreeRules.session(from: ps, weekIndex: wi, plan: p, diverID: me, last: FreeRules.lastSession(store.data, diverID: me))
        store.put(draft, in: \.sessions)
        logging = FreeTarget(id: draft.id)
    }
}

struct PlanEditor: View {
    var planID: String? = nil
    @EnvironmentObject var store: Store
    @State private var p = TrainingPlan()
    @State private var loaded = false
    @State private var isNew = true

    var body: some View {
        FormSheet(title: isNew ? "Add a training plan" : "Change plan", canSave: !p.name.trimmingCharacters(in: .whitespaces).isEmpty, onSave: save) {
            Card {
                TextRow("Name", text: $p.name)
                TextRow("Goal", text: $p.goal, prompt: "5:30 static")
                DayRow("Monday of week 1", day: $p.startDay)
                NoteRow("Notes", text: $p.notes, minHeight: 60)
            }
            ForEach($p.weeks) { $w in
                Card {
                    HStack {
                        Text("Week \((p.weeks.firstIndex { $0.id == w.id } ?? 0) + 1)").font(.headline)
                        Spacer()
                        Button("Remove") { p.weeks.removeAll { $0.id == w.id } }.buttonStyle(SmallButtonStyle())
                    }
                    TextRow("Title", text: $w.title)
                    TextRow("Goal of the week", text: $w.goal)
                    ForEach($w.sessions) { $ps in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                ChoiceRow("Day", selection: Binding(get: { String(ps.weekday) }, set: { ps.weekday = Int($0) ?? 1 }),
                                          options: FreeRules.weekdays.enumerated().map { (String($0.offset + 1), $0.element) }, none: nil)
                                Button("Remove") { w.sessions.removeAll { $0.id == ps.id } }.buttonStyle(SmallButtonStyle())
                            }
                            TextRow("What", text: $ps.what, prompt: "Pool: 3 × static")
                        }
                    }
                    Button { var n = PlannedSession(); n.weekday = (w.sessions.last?.weekday ?? 0) % 7 + 1; w.sessions.append(n) } label: { Label("Add a planned session", systemImage: "plus") }
                        .buttonStyle(SmallButtonStyle())
                }
            }
            Button { var w = PlanWeek(); w.title = "Week \(p.weeks.count + 1)"; p.weeks.append(w) } label: { Label("Add a week", systemImage: "plus") }
                .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("plan.editor.addWeek")
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            if let id = planID, let found = store.data.live(store.data.plans).first(where: { $0.id == id }) { p = found; isNew = false }
            else { p.diverID = store.me?.id ?? ""; p.startDay = Day.today }
        }
    }
    private func save() { store.put(p, in: \.plans) }
}
