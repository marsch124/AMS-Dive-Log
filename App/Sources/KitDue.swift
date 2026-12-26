import SwiftUI
import UserNotifications
import DiveCore

// MARK: - Local notifications for "Remind me"

/// Asks for permission only when a person first turns "Remind me" on. A notification about something medical
/// or private says only "A reminder from Dive Log" (see `KitRules.notificationText`).
enum KitNotifier {
    private static func id(_ r: Reminder) -> String { "kit.reminder." + r.id }
    static func askOnce() async -> Bool {
        if RunMode.isUITest { return false }
        let c = UNUserNotificationCenter.current()
        let s = await c.notificationSettings()
        switch s.authorizationStatus {
        case .authorized, .provisional, .ephemeral: return true
        case .notDetermined: return (try? await c.requestAuthorization(options: [.alert, .sound])) ?? false
        default: return false
        }
    }
    /// Whether the device lets Dive Log remind: yes, refused, or not asked yet.
    enum Permission { case on, off, notAsked }
    static func permission() async -> Permission {
        if RunMode.isUITest { return .on }
        switch await UNUserNotificationCenter.current().notificationSettings().authorizationStatus {
        case .denied: return .off
        case .notDetermined: return .notAsked
        default: return .on
        }
    }
    /// The notification a reminder asks for; nil when it asks for none (any more).
    private static func request(_ r: Reminder) -> UNNotificationRequest? {
        let day = KitRules.notifyDay(r)
        guard !r.isRemoved, !day.isEmpty, day >= Day.today, let date = Day.date(day) else { return nil }
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        var parts = cal.dateComponents([.year, .month, .day], from: date); parts.hour = 9; parts.minute = 0
        parts.timeZone = cal.timeZone
        let content = UNMutableNotificationContent()
        content.title = "Dive Log"
        content.body = KitRules.notificationText(r)
        return UNNotificationRequest(identifier: id(r), content: content, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false))
    }
    /// Says it when a notification could not be set.
    @MainActor static func tell(_ store: Store?) -> @MainActor (String?) -> Void {
        { [weak store] problem in
            if let problem { store?.showToast("The notification could not be changed: \(problem)") }
        }
    }
    /// Sets (or clears) the notification of one reminder.
    @MainActor static func schedule(_ r: Reminder, _ store: Store?) {
        if RunMode.isUITest { return }
        let mine = id(r)
        NoticeQueue.replace([request(r)].compactMap { $0 }, mine: { $0 == mine }, known: [mine], done: tell(store))
    }
    /// Every reminder this device knows of, as it stands now. What is no longer asked for is cleared, but only once the
    /// shared logbook has been read: until then another device may know of more.
    @MainActor static func scheduleAll(_ store: Store) {
        guard !RunMode.isUITest, !store.needsUpdate else { return }
        let wanted = store.data.live(store.data.reminders).compactMap(request)
        let read = store.fileState == .ready
        guard read || !wanted.isEmpty else { return }
        NoticeQueue.replace(wanted, mine: { read && $0.hasPrefix("kit.reminder.") }, done: tell(store))
    }
    @MainActor static func cancel(_ r: Reminder, _ store: Store?) {
        if RunMode.isUITest { return }
        let mine = id(r)
        NoticeQueue.replace([], mine: { $0 == mine }, known: [mine], done: tell(store))
    }
}

/// One line (and a button, when the device was never asked) where a reminder is on but this device would stay silent.
struct NoticePermissionLine: View {
    @EnvironmentObject var store: Store
    @Environment(\.scenePhase) private var phase
    /// Read again when it changes: the screen has just asked.
    var asked = 0
    var allowed: () -> Void = {}
    @State private var state = KitNotifier.Permission.on

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            switch state {
            case .on: EmptyView()
            case .off:
                Text("Notifications are off for Dive Log on this device, so the reminder shows only here. Turn them on in the device's Settings.").font(.footnote).foregroundStyle(Look.quiet)
            case .notAsked:
                Text("This device has not been asked yet, so the reminder shows only here.").font(.footnote).foregroundStyle(Look.quiet)
                Button { Task { if await KitNotifier.askOnce() { KitNotifier.scheduleAll(store); allowed() }; state = await KitNotifier.permission() } }
                    label: { Label("Allow notifications", systemImage: "bell") }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("notices.allow")
            }
        }
        .task(id: asked) { state = await KitNotifier.permission() }
        .onChange(of: phase) { _, p in if p == .active { Task { state = await KitNotifier.permission() } } }     // back from the device's Settings
    }
}

// MARK: - Due soon

/// A follow-up after a freediving session is kept in TWO places by the logbook: on the session (its day and a Done flag)
/// and as a reminder with the fixed id "rem_<session id>" (made so other parts can see it). Due soon must show it ONCE:
/// the session's own line stays, and the reminder made from it is left out. The session is the one truth: "Done" is
/// ticked on the session, so saving the session again cannot open it again.
enum KitFollowUp {
    /// The session a reminder was made from, when it is one of those.
    static func session(of r: Reminder, in data: AppData) -> FreeSession? {
        guard r.id.hasPrefix("rem_") else { return nil }
        let sid = String(r.id.dropFirst(4))
        return data.sessions.first { $0.id == sid }
    }
    /// What Due soon lists: everything due, without the reminders that only mirror a session's follow-up.
    static func visible(_ data: AppData) -> [Due] {
        DueRules.all(data).filter { d in
            guard d.kind == "reminder", let r = data.reminders.first(where: { $0.id == d.linkID }) else { return true }
            return session(of: r, in: data) == nil
        }
    }
    /// Reminders made from a session that is gone (removed) or no longer has a follow-up: they must not be left behind.
    static func orphans(_ data: AppData) -> [Reminder] {
        data.reminders.filter { r in
            guard !r.isRemoved, let s = session(of: r, in: data) else { return false }
            return s.isRemoved || s.followUpDay.isEmpty
        }
    }
}

struct KitDueScreen: View {
    @EnvironmentObject var store: Store
    @State private var editor: KitReminderTarget?
    var body: some View {
        let all = KitFollowUp.visible(store.data)
        let g = KitRules.groupDue(all)
        Page {
            KitTop(button: "Add a reminder", id: "due.add") { editor = KitReminderTarget(reminderID: nil) }
            if g.isEmpty {
                EmptyInvite(symbol: "bell", title: "Nothing has a day coming up. Service days, certificates that run out and your own reminders show here.", button: "Add a reminder") { editor = KitReminderTarget(reminderID: nil) }
            }
            if !g.overdue.isEmpty { section("Overdue", "exclamationmark.circle", .red, g.overdue, overdue: true) }
            if !g.soon.isEmpty { section("Next 60 days", "calendar", .rose, g.soon, overdue: false) }
            if !g.later.isEmpty { section("Later", "calendar.badge.clock", .periwinkle, g.later, overdue: false) }
            if all.contains(where: { $0.kind == "followUp" }) {
                Text("A look-back shows here once. Done ticks it on the session too, and it stays done.").font(.footnote).foregroundStyle(Look.quiet)
            }
        }
        .sheet(item: $editor) { KitReminderEditor(reminderID: $0.reminderID) }
        .onAppear {
            // Other devices may have changed a reminder: keep this device's notifications in step.
            KitNotifier.scheduleAll(store)
            // A look-back reminder whose session was removed is not left behind.
            for r in KitFollowUp.orphans(store.data) { KitNotifier.cancel(r, store); store.remove(r.id, in: \.reminders) }
        }
    }

    private func section(_ title: String, _ symbol: String, _ tint: Tint, _ items: [Due], overdue: Bool) -> some View {
        Card {
            HStack(spacing: 6) {
                KitHeading(title: title, symbol: symbol, tint: tint)
                Text("\(items.count)").font(.subheadline.weight(.semibold)).foregroundStyle(tint.color)
                Spacer()
                if overdue { OverdueMark() }
            }
            ForEach(items) { d in row(d, overdue: overdue) }
        }
        .accessibilityIdentifier("due.section.\(title)")
    }

    private func whose(_ d: Due) -> String {
        if d.kind == "service" || d.kind == "test" { return [store.name(of: store.data.gearItem(d.linkID)?.ownerID ?? ""), d.detail].filter { !$0.isEmpty }.joined(separator: " · ") }
        return d.detail
    }

    @ViewBuilder private func row(_ d: Due, overdue: Bool) -> some View {
        let reminder = d.kind == "reminder" ? store.data.reminders.first { $0.id == d.linkID && !$0.isRemoved } : nil
        let look = KitLook.due(d.kind)
        // A test is told by its own words ("Visual test", "Pressure test"): they come before the colon of the title.
        let name = d.kind == "test" ? String(d.title.prefix { $0 != ":" }) : look.name
        HStack(alignment: .center, spacing: 8) {
            link(d, reminder: reminder) {
                HStack(alignment: .center, spacing: 8) {
                    IconBadge(symbol: look.symbol, tint: look.tint, size: 40)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(d.title).font(.headline)
                        if !whose(d).isEmpty { Text(whose(d)).font(.subheadline).foregroundStyle(Look.quiet) }
                        HStack(spacing: 8) {
                            Fact(name, "\(Day.shown(d.day)), \(KitRules.inWords(d.day))")
                            if overdue { OverdueMark() }
                        }
                        if let r = reminder, r.repeatMonths > 0 { Text("Repeats every \(r.repeatMonths) months").font(.footnote).foregroundStyle(Look.quiet) }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            if let r = reminder {
                Button { done(r) } label: { Label("Done", systemImage: "checkmark.circle") }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("due.done.\(r.id)")
            } else if d.kind == "followUp", let s = store.data.session(d.linkID) {
                Button { finishLookBack(s) } label: { Label("Done", systemImage: "checkmark.circle") }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("due.done.\(s.id)")
            }
        }
        .kitRow()
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private func link<L: View>(_ d: Due, reminder: Reminder?, @ViewBuilder _ label: () -> L) -> some View {
        switch d.kind {
        case "service", "test": NavigationLink(value: Route.gear(d.linkID)) { label() }.buttonStyle(.plain)
        case "paper": NavigationLink(value: Route.certificate(d.linkID)) { label() }.buttonStyle(.plain)
        case "followUp": NavigationLink(value: Route.session(d.linkID)) { label() }.buttonStyle(.plain)
        case "medical": NavigationLink(value: Route.part(.medical)) { label() }.buttonStyle(.plain)
        default: Button { editor = KitReminderTarget(reminderID: reminder?.id) } label: { label() }.buttonStyle(.plain)
        }
    }

    /// A repeating reminder moves to its next day; any other is marked done.
    private func done(_ r: Reminder) {
        let n = KitRules.finished(r)
        store.put(n, in: \.reminders, action: n.doneDay.isEmpty ? "moved to the next day" : "done")
        KitNotifier.schedule(n, store)
        store.showToast(n.doneDay.isEmpty ? "Moved to \(Day.shown(n.dueDay))" : "Done") { [weak store] in store?.put(r, in: \.reminders, action: "put back"); KitNotifier.schedule(r, store) }
    }

    /// Done on a look-back is ticked on the SESSION (the one truth); saving the session makes its reminder follow.
    /// Undo puts the session back as it was.
    private func finishLookBack(_ s: FreeSession) {
        var n = s; n.followUpDone = true
        store.saveFreeSession(n)
        store.showToast("Done") { [weak store] in store?.saveFreeSession(s) }
    }
}
struct KitReminderTarget: Identifiable { let id = UUID(); let reminderID: String? }

struct KitReminderEditor: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let reminderID: String?
    @State private var r = Reminder()
    @State private var loaded = false
    /// Raised when the device has just been asked.
    @State private var asked = 0
    static let kinds: [(value: String, title: String)] = [("medical", "Medical check"), ("insurance", "Insurance"), ("membership", "Membership"), ("licence", "Licence"),
                                                           ("firstAid", "First aid and oxygen training"), ("followUp", "Follow-up"), ("other", "Something else")]
    var body: some View {
        FormSheet(title: reminderID == nil ? "Add a reminder" : "Change the reminder", canSave: !r.title.trimmingCharacters(in: .whitespaces).isEmpty && Day.isValid(r.dueDay), onSave: save) {
            Card {
                Heading("Reminder", symbol: "bell")
                TextRow("What", text: $r.title, prompt: "Renew competition licence").accessibilityIdentifier("reminder.title")
                FieldGrid {
                    ChoiceRow("Kind", selection: $r.kind, options: Self.kinds, none: nil)
                    ChoiceRow("Whose", selection: $r.diverID, options: store.data.liveDivers.map { ($0.id, $0.name) }, none: "Not said")
                }
                DayRow("Day", day: $r.dueDay)
                FieldGrid {
                    IntRow("Repeats every", value: $r.repeatMonths, unit: "months")
                }
                Text("Empty = once.").font(.footnote).foregroundStyle(Look.quiet)
                NoteRow("Note", text: $r.note, minHeight: 60)
            }
            Card {
                Heading("Notice on this device", symbol: "bell.badge")
                ToggleRow("Remind me", isOn: $r.remind)
                if r.remind {
                    IntRow("Remind", value: $r.remindDays, unit: "days before")
                    Text(KitRules.isPrivateKind(r.kind) ? "The notification says only \"A reminder from Dive Log\"." : "The notification shows the words above.").font(.footnote).foregroundStyle(Look.quiet)
                    NoticePermissionLine(asked: asked)
                }
            }
            if reminderID != nil { Button { remove() } label: { Label("Remove this reminder", systemImage: "minus.circle") }.buttonStyle(SmallButtonStyle()) }
        }
        .onChange(of: r.remind) { _, on in
            // The only moment the device is asked for permission. Once allowed, every reminder is set, also those that
            // came from another device or were saved while the question was still open.
            if on { Task { let ok = await KitNotifier.askOnce(); asked += 1; if r.remindDays == 0 { r.remindDays = 7 }; if ok { KitNotifier.scheduleAll(store) } } }
        }
        .onAppear {
            guard !loaded else { return }; loaded = true
            if let id = reminderID, let have = store.data.reminders.first(where: { $0.id == id }) { r = have }
            else { r.kind = "other"; r.diverID = store.me?.id ?? ""; r.dueDay = Day.adding(Day.today, months: 1) ?? Day.today }
        }
    }
    private func save() { store.put(r, in: \.reminders); KitNotifier.schedule(r, store) }
    private func remove() {
        let removed = store.data.reminders.first(where: { $0.id == r.id }) ?? r
        KitNotifier.cancel(removed, store)
        store.remove(removed.id, in: \.reminders)
        // Undo puts the reminder back AND sets its notification again.
        store.showToast("Reminder removed") { [weak store] in store?.put(removed, in: \.reminders, action: "put back"); KitNotifier.schedule(removed, store) }
        dismiss()
    }
}
