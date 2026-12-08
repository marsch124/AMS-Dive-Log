import SwiftUI
import DiveCore
#if os(iOS)
import Security
import WidgetKit
#endif

/// 36: keeps the Lock Screen widget's copy of the emergency card up to date. Only the CURRENT or next trip with a card
/// is copied, and only when the diver turned it on; turning it off removes the copy.
enum EmergencyLockScreen {
    static let service = "amsdivelog.emergency"

    @MainActor static func refresh(_ store: Store) {
        #if os(iOS)
        // Never while the logbook is still loading (offline on a trip): an empty list would wipe the card.
        guard store.fileState == .ready else { return }
        let data = store.data
        let trips = data.live(data.trips)
        let today = Day.today
        let trip = EmergencyRules.current(trips, today: today)
            ?? trips.filter { !$0.emergency.isEmpty && $0.startDay.count == 10 && $0.startDay > today }.min { $0.startDay < $1.startDay }
        guard data.settings.emergencyOnLockScreen, let t = trip else { write(nil); return }
        let card: [String: Any] = ["trip": t.name, "start": t.startDay, "end": t.endDay.count == 10 ? t.endDay : t.startDay,
                                   "lines": EmergencyRules.lines(t.emergency).map { [$0.what, $0.value] }]
        write(try? JSONSerialization.data(withJSONObject: card))
        #endif
    }

    #if os(iOS)
    private static func write(_ data: Data?) {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service]
        SecItemDelete(q as CFDictionary)
        if let data {
            var add = q
            add[kSecValueData as String] = data
            add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            SecItemAdd(add as CFDictionary, nil)
        }
        WidgetCenter.shared.reloadTimelines(ofKind: "EmergencyCard")
    }
    #endif
}

/// The switch on a trip's emergency card.
struct EmergencyLockToggle: View {
    @EnvironmentObject var store: Store
    var body: some View {
        #if os(iOS)
        ToggleRow("Show on the Lock Screen during the trip", isOn: Binding(
            get: { store.data.settings.emergencyOnLockScreen },
            set: { on in store.updateSettings { $0.emergencyOnLockScreen = on }; EmergencyLockScreen.refresh(store) }))
            .accessibilityIdentifier("trip.emergency.lock")
        if store.data.settings.emergencyOnLockScreen {
            Text("Add the widget once: touch and hold the Lock Screen › Customise › Lock Screen › add “Emergency card” from AMS Dive Log.")
                .font(.footnote).foregroundStyle(Look.quiet)
        }
        #endif
    }
}
