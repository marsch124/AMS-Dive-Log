import Foundation
import UserNotifications
#if os(iOS)
import UIKit
#endif

/// Every change to the planned reminders goes through here: one after the other, in the order asked for, and never
/// on the screen's thread (removing a planned reminder WAITS for the system's notification service).
/// 🚨 A reminder that is still wanted is never taken away first: adding under the same id replaces it in place,
/// so an app that is closed half-way keeps the reminders it had.
enum NoticeQueue {
    private static let queue = DispatchQueue(label: "com.schabbauer.AMSDiveLog.notices", qos: .userInitiated)
    /// How long the service may take to answer before the queue goes on.
    private static let patience: TimeInterval = 10
    private static let noAnswer = "The system did not answer."
    /// The ids planned the last time, kept on this device: what can still be taken away when the service does not say what waits.
    private static let memory = "noticeQueue.planned"

    /// What the service answers, from whichever thread it does.
    private final class Answers: @unchecked Sendable {
        private let lock = NSLock()
        private var _ids: [String] = []
        private var _problem: String?
        var ids: [String] { get { lock.withLock { _ids } } set { lock.withLock { _ids = newValue } } }
        var problem: String? { get { lock.withLock { _problem } } set { lock.withLock { _problem = newValue } } }
    }

    /// Asks iOS not to put the app to sleep before the work is done: he may leave the app right after a change.
    @MainActor private final class StayAwake {
        #if os(iOS)
        private var id = UIBackgroundTaskIdentifier.invalid
        init() { id = UIApplication.shared.beginBackgroundTask(withName: "notices") { MainActor.assumeIsolated { self.end() } } }
        func end() {
            guard id != .invalid else { return }
            UIApplication.shared.endBackgroundTask(id)
            id = .invalid
        }
        #else
        func end() {}
        #endif
    }

    /// Takes planned reminders away, but waits only so long for the service. False when it gave no answer in time.
    private static func remove(_ ids: Set<String>) -> Bool {
        guard !ids.isEmpty else { return true }
        let gone = DispatchSemaphore(value: 0), list = Array(ids)
        DispatchQueue.global(qos: .userInitiated).async {
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: list); gone.signal()
        }
        return gone.wait(timeout: .now() + patience) == .success
    }

    /// Something else to do with the service, in its turn.
    @MainActor static func run(_ work: @escaping (UNUserNotificationCenter) -> Void) {
        let awake = StayAwake()
        queue.async {
            work(UNUserNotificationCenter.current())
            DispatchQueue.main.async { MainActor.assumeIsolated { awake.end() } }
        }
    }

    /// Makes `wanted` the only planned reminders among those whose id is `mine`; all others are left alone.
    /// `known`: ids the app can name itself, taken away even when the service does not say what waits.
    /// `done` gets why it did not work, or nil. (Not allowed is no problem here: the screens say that themselves.)
    @MainActor static func replace(_ wanted: [UNNotificationRequest], mine: @escaping (String) -> Bool, known: [String] = [],
                                   done: (@MainActor (String?) -> Void)? = nil) {
        let awake = StayAwake()
        queue.async {
            let center = UNUserNotificationCenter.current()
            let answers = Answers()
            let keep = Set(wanted.map(\.identifier))
            let remembered = UserDefaults.standard.stringArray(forKey: memory) ?? []
            let asked = DispatchSemaphore(value: 0)
            center.getPendingNotificationRequests { answers.ids = $0.map(\.identifier); asked.signal() }
            var waiting = known + remembered
            if asked.wait(timeout: .now() + patience) == .success { waiting = answers.ids } else { answers.problem = noAnswer }
            let old = Set(waiting.filter { mine($0) && !keep.contains($0) })
            // When the service is silent the wanted ones go in first: a removal that hangs must not keep them out.
            let silent = answers.problem != nil
            if !silent, !remove(old) { answers.problem = noAnswer }
            // After no answer the old ids stay remembered too, so the next change takes them away for certain.
            let still = !silent && answers.problem == nil ? remembered.filter { !mine($0) } : remembered
            UserDefaults.standard.set(Array(Set(still).union(keep)), forKey: memory)
            let adding = DispatchGroup()
            for request in wanted {
                adding.enter()
                center.add(request) { error in
                    if let error, (error as? UNError)?.code != .notificationsNotAllowed { answers.problem = error.localizedDescription }
                    adding.leave()
                }
            }
            if adding.wait(timeout: .now() + patience) == .timedOut { answers.problem = noAnswer }
            if silent { _ = remove(old) }
            let problem = answers.problem
            DispatchQueue.main.async { MainActor.assumeIsolated { done?(problem); awake.end() } }
        }
    }
}

/// A reminder that comes while the app is open shows too; without this the system drops it without a word.
/// Set when the app starts. 🚨 Keep the form WITH a completion handler, answered on the screen's thread.
final class NoticesInFront: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NoticesInFront()
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        DispatchQueue.main.async { completionHandler([.banner, .list, .sound]) }
    }
}
