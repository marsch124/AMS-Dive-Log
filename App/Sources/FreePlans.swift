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
                        HStack(alignment: .top, spacing: 8) {
                            IconBadge(symbol: "calendar", tint: .green, size: 38)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(p.name.isEmpty ? "Training plan" : p.name).font(.headline)
                                FactGrid(minimum: 120) {
                                    if !p.goal.isEmpty { Fact("Goal", p.goal) }
                                    Fact("Week 1 begins", Day.shown(p.startDay))
                                    Fact("Weeks", "\(p.weeks.count)")
                                }
                                FreeBar(fraction: pr.fraction, tint: .green)
                                Text(pr.text).font(.footnote.weight(.medium)).foregroundStyle(Tint.green.color)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Tint.green.color).padding(.top, 12)
                        }
                        .freePanel(.green)
                        .frame(minHeight: 40)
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

    private static let weekColours: [Tint] = [.orange, .sky, .lime, .magenta, .marigold, .coral]

    @ViewBuilder private func content(_ p: TrainingPlan) -> some View {
        let pr = FreeRules.progress(p)
        Page {
            Card {
                HStack(spacing: 8) {
                    IconBadge(symbol: "calendar", tint: .green, size: 40)
                    Text(p.name.isEmpty ? "Training plan" : p.name).font(.title3.weight(.semibold))
                }
                FactGrid {
                    if !p.goal.isEmpty { Fact("Goal", p.goal) }
                    Fact("Week 1 begins", Day.shown(p.startDay))
                    Fact("Done", pr.text)
                }
                FreeBar(fraction: pr.fraction, tint: .green)
                Button { changing = true } label: { Label("Change", systemImage: "pencil") }
                    .buttonStyle(MainButtonStyle()).accessibilityIdentifier("plan.change")
            }
            ForEach(Array(p.weeks.enumerated()), id: \.element.id) { wi, w in
                let wp = FreeRules.progress(w)
                let wt = Self.weekColours[wi % Self.weekColours.count]
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .center, spacing: 8) {
                        IconBadge(symbol: "calendar.badge.clock", tint: wt, size: 34)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(w.title.isEmpty ? "Week \(wi + 1)" : w.title).font(.headline).foregroundStyle(wt.color)
                            if !w.goal.isEmpty { Text(w.goal).font(.footnote).foregroundStyle(Look.quiet) }
                        }
                        Spacer(minLength: 0)
                        Text(wp.text).font(.footnote.weight(.semibold)).foregroundStyle(wt.color)
                    }
                    FreeBar(fraction: wp.fraction, tint: wt)
                    ForEach(w.sessions) { ps in plannedRow(p, wi, ps, wt) }
                    if w.sessions.isEmpty { Text("Nothing planned this week.").font(.subheadline).foregroundStyle(Look.quiet) }
                }
                .freePanel(wt)
            }
            if !p.notes.isEmpty { Card { Heading("Notes", symbol: "note.text"); Text(p.notes).font(.subheadline) } }
            Button("Remove this plan") {
                store.remove(p.id, in: \.plans, undoWord: "Plan")
                dismiss()
            }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("plan.remove")
        }
        .navigationTitle(p.name.isEmpty ? "Training plan" : p.name)
    }

    private func plannedRow(_ p: TrainingPlan, _ wi: Int, _ ps: PlannedSession, _ tint: Tint) -> some View {
        let day = FreeRules.day(of: ps, weekIndex: wi, plan: p)
        let linked = FreeRules.linkedSessions(store.data, plannedID: ps.id)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center, spacing: 8) {
                IconBadge(symbol: ps.done ? "checkmark.circle.fill" : "figure.pool.swim", tint: ps.done ? .green : tint, size: 34)
                VStack(alignment: .leading, spacing: 0) {
                    Text(FreeRules.weekdayName(ps.weekday) + (day.isEmpty ? "" : " · " + Day.shown(day))).font(.caption.weight(.medium)).foregroundStyle(tint.color)
                    Text(ps.what.isEmpty ? "Session" : ps.what).font(.subheadline.weight(.semibold))
                }
            }
            Flow(spacing: 6) {
                Chip(title: "Done", symbol: "circle", on: ps.done) { toggle(p, wi, ps) }
                    .accessibilityIdentifier("plan.done.\(ps.id)")
                ForEach(linked) { s in
                    NavigationLink(value: Route.session(s.id)) {
                        Label("Logged " + Day.shown(s.day), systemImage: "arrow.right.circle.fill").font(.subheadline.weight(.medium)).foregroundStyle(tint.color).frame(minHeight: 32)
                    }.buttonStyle(.plain)
                }
                if linked.isEmpty {
                    Button("Log this session") { log(p, wi, ps) }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("plan.log.\(ps.id)")
                }
            }
        }
        .padding(.vertical, 2)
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
    private static let weekColours: [Tint] = [.orange, .sky, .lime, .magenta, .marigold, .coral]
    var planID: String? = nil
    @EnvironmentObject var store: Store
    @State private var p = TrainingPlan()
    @State private var loaded = false
    @State private var isNew = true

    var body: some View {
        FormSheet(title: isNew ? "Add a training plan" : "Change plan", canSave: !p.name.trimmingCharacters(in: .whitespaces).isEmpty, onSave: save) {
            Card {
                Heading("The plan", symbol: "list.clipboard")
                FieldGrid {
                    TextRow("Plan name", text: $p.name)
                    TextRow("Goal", text: $p.goal, prompt: "5:30 static")
                }
                DayRow("Monday of week 1", day: $p.startDay)
                NoteRow("Notes", text: $p.notes, minHeight: 60)
            }
            ForEach($p.weeks) { $w in
                let wt = Self.weekColours[(p.weeks.firstIndex { $0.id == w.id } ?? 0) % Self.weekColours.count]
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        IconBadge(symbol: "calendar.badge.clock", tint: wt, size: 34)
                        Text("Week \((p.weeks.firstIndex { $0.id == w.id } ?? 0) + 1)").font(.headline).foregroundStyle(wt.color)
                        Spacer()
                        Button("Remove") { p.weeks.removeAll { $0.id == w.id } }.buttonStyle(SmallButtonStyle())
                    }
                    FieldGrid {
                        TextRow("Week title", text: $w.title)
                        TextRow("Goal of the week", text: $w.goal)
                    }
                    ForEach($w.sessions) { $ps in
                        HStack(alignment: .bottom, spacing: 6) {
                            FieldGrid {
                                ChoiceRow("Day", selection: Binding(get: { String(ps.weekday) }, set: { ps.weekday = Int($0) ?? 1 }),
                                          options: FreeRules.weekdays.enumerated().map { (String($0.offset + 1), $0.element) }, none: nil)
                                TextRow("Planned session", text: $ps.what, prompt: "Pool: 3 × static")
                            }
                            Button("Remove") { w.sessions.removeAll { $0.id == ps.id } }.buttonStyle(SmallButtonStyle())
                        }
                    }
                    Button { var n = PlannedSession(); n.weekday = (w.sessions.last?.weekday ?? 0) % 7 + 1; w.sessions.append(n) } label: { Label("Add a planned session", systemImage: "plus") }
                        .buttonStyle(SmallButtonStyle())
                }
                .freePanel(wt)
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
