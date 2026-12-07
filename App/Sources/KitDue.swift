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
    /// Sets (or clears) the notification of one reminder. Does nothing when the device has not allowed notifications.
    static func schedule(_ r: Reminder) {
        if RunMode.isUITest { return }
        Task {
            let c = UNUserNotificationCenter.current()
            c.removePendingNotificationRequests(withIdentifiers: [id(r)])
            let day = KitRules.notifyDay(r)
            guard !r.isRemoved, !day.isEmpty, day >= Day.today, let date = Day.date(day) else { return }
            let s = await c.notificationSettings()
            guard s.authorizationStatus == .authorized || s.authorizationStatus == .provisional else { return }
            var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Europe/Stockholm")!
            var parts = cal.dateComponents([.year, .month, .day], from: date); parts.hour = 9; parts.minute = 0
            parts.timeZone = cal.timeZone
            let content = UNMutableNotificationContent()
            content.title = "Dive Log"
            content.body = KitRules.notificationText(r)
            try? await c.add(UNNotificationRequest(identifier: id(r), content: content, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
        }
    }
    static func cancel(_ r: Reminder) {
        if RunMode.isUITest { return }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id(r)])
    }
}

// MARK: - Due soon

struct KitDueScreen: View {
    @EnvironmentObject var store: Store
    @State private var editor: KitReminderTarget?
    var body: some View {
        let all = DueRules.all(store.data)
        let g = KitRules.groupDue(all)
        Page {
            KitTop(title: "Due soon", symbol: Part.due.symbol, button: "Add a reminder", id: "due.add") { editor = KitReminderTarget(reminderID: nil) }
            if g.isEmpty {
                EmptyInvite(symbol: "bell", title: "Nothing has a day coming up. Service days, certificates that run out and your own reminders show here.", button: "Add a reminder") { editor = KitReminderTarget(reminderID: nil) }
            }
            if !g.overdue.isEmpty { section("Overdue", "exclamationmark.circle", g.overdue, overdue: true) }
            if !g.soon.isEmpty { section("Next 60 days", "calendar", g.soon, overdue: false) }
            if !g.later.isEmpty { section("Later", "calendar.badge.clock", g.later, overdue: false) }
        }
        .sheet(item: $editor) { KitReminderEditor(reminderID: $0.reminderID) }
        .onAppear {
            // Other devices may have changed a reminder: keep this device's notifications in step.
            for r in store.data.live(store.data.reminders) { KitNotifier.schedule(r) }
        }
    }

    private func section(_ title: String, _ symbol: String, _ items: [Due], overdue: Bool) -> some View {
        Card {
            HStack { Heading(title, symbol: symbol); Text("\(items.count)").font(.footnote).foregroundStyle(Look.quiet); Spacer(); if overdue { OverdueMark() } }
            ForEach(items) { d in
                row(d, overdue: overdue)
                if d.id != items.last?.id { Divider().overlay(Look.line) }
            }
        }
        .accessibilityIdentifier("due.section.\(title)")
    }

    private func whose(_ d: Due) -> String {
        if d.kind == "service" || d.kind == "test" { return [store.name(of: store.data.gearItem(d.linkID)?.ownerID ?? ""), d.detail].filter { !$0.isEmpty }.joined(separator: " · ") }
        return d.detail
    }

    @ViewBuilder private func row(_ d: Due, overdue: Bool) -> some View {
        let reminder = d.kind == "reminder" ? store.data.reminders.first { $0.id == d.linkID && !$0.isRemoved } : nil
        HStack(alignment: .top, spacing: 8) {
            link(d, reminder: reminder) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(d.title).font(.headline)
                    if !whose(d).isEmpty { Text(whose(d)).font(.subheadline).foregroundStyle(Look.quiet) }
                    HStack(spacing: 6) {
                        Text("\(Day.shown(d.day)), \(KitRules.inWords(d.day))").font(.footnote)
                        if overdue { OverdueMark() }
                    }
                    if let r = reminder, r.repeatMonths > 0 { Text("Repeats every \(r.repeatMonths) months").font(.footnote).foregroundStyle(Look.quiet) }
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
            }
            if let r = reminder {
                Button("Done") { done(r) }.buttonStyle(SmallButtonStyle()).frame(minHeight: 44).accessibilityIdentifier("due.done.\(r.id)")
            }
        }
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
        KitNotifier.schedule(n)
        store.showToast(n.doneDay.isEmpty ? "Moved to \(Day.shown(n.dueDay))" : "Done") { [weak store] in store?.put(r, in: \.reminders, action: "put back"); KitNotifier.schedule(r) }
    }
}
struct KitReminderTarget: Identifiable { let id = UUID(); let reminderID: String? }

struct KitReminderEditor: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let reminderID: String?
    @State private var r = Reminder()
    @State private var loaded = false
    @State private var notAllowed = false
    static let kinds: [(value: String, title: String)] = [("medical", "Medical check"), ("insurance", "Insurance"), ("membership", "Membership"), ("licence", "Licence"),
                                                           ("firstAid", "First aid and oxygen training"), ("followUp", "Follow-up"), ("other", "Something else")]
    var body: some View {
        FormSheet(title: reminderID == nil ? "Add a reminder" : "Change the reminder", canSave: !r.title.trimmingCharacters(in: .whitespaces).isEmpty && Day.isValid(r.dueDay), onSave: save) {
            Card {
                TextRow("What", text: $r.title, prompt: "Renew competition licence").accessibilityIdentifier("reminder.title")
                ChoiceRow("Kind", selection: $r.kind, options: Self.kinds, none: nil)
                ChoiceRow("Whose", selection: $r.diverID, options: store.data.liveDivers.map { ($0.id, $0.name) }, none: "Not said")
                DayRow("Day", day: $r.dueDay)
                IntRow("Repeats every (empty = once)", value: $r.repeatMonths, unit: "months")
                NoteRow("Note", text: $r.note, minHeight: 60)
            }
            Card {
                ToggleRow("Remind me", isOn: $r.remind)
                if r.remind {
                    IntRow("Remind me", value: $r.remindDays, unit: "days before")
                    Text(KitRules.isPrivateKind(r.kind) ? "The notification says only \"A reminder from Dive Log\"." : "The notification shows the words above.").font(.footnote).foregroundStyle(Look.quiet)
                    if notAllowed { Text("Notifications are off for Dive Log on this device. Turn them on in the device's Settings; until then the reminder shows only here.").font(.footnote) }
                }
            }
            if reminderID != nil { Button("Remove this reminder") { remove() }.buttonStyle(SmallButtonStyle()) }
        }
        .onChange(of: r.remind) { _, on in
            // The only moment the device is asked for permission.
            if on { Task { notAllowed = !(await KitNotifier.askOnce()) && !RunMode.isUITest; if r.remindDays == 0 { r.remindDays = 7 } } } else { notAllowed = false }
        }
        .onAppear {
            guard !loaded else { return }; loaded = true
            if let id = reminderID, let have = store.data.reminders.first(where: { $0.id == id }) { r = have }
            else { r.kind = "other"; r.diverID = store.me?.id ?? ""; r.dueDay = Day.adding(Day.today, months: 1) ?? Day.today }
        }
    }
    private func save() { store.put(r, in: \.reminders); KitNotifier.schedule(r) }
    private func remove() {
        let removed = store.data.reminders.first(where: { $0.id == r.id }) ?? r
        KitNotifier.cancel(removed)
        store.remove(removed.id, in: \.reminders)
        // Undo puts the reminder back AND sets its notification again.
        store.showToast("Reminder removed") { [weak store] in store?.put(removed, in: \.reminders, action: "put back"); KitNotifier.schedule(removed) }
        dismiss()
    }
}
