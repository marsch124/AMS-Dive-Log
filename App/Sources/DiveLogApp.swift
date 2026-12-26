import SwiftUI
import DiveCore
import UserNotifications

@main
struct DiveLogApp: App {
    @StateObject private var store = Store()
    @Environment(\.scenePhase) private var phase

    init() {
        #if os(iOS)
        // Segmented pickers in the deep-blue look (the system's grey would show through otherwise).
        let seg = UISegmentedControl.appearance()
        seg.backgroundColor = UIColor(Look.field)
        seg.selectedSegmentTintColor = UIColor(Look.action)
        seg.setTitleTextAttributes([.foregroundColor: UIColor.white], for: .normal)
        seg.setTitleTextAttributes([.foregroundColor: UIColor.white], for: .selected)
        #endif
        #if DEBUG
        StoreDrill.runIfAsked()     // "-storeDrill:<result file>": runs the saving code against real files, then quits
        #endif
        UNUserNotificationCenter.current().delegate = NoticesInFront.shared
    }

    var body: some Scene {
        WindowGroup {
            MainView()
                .environmentObject(store)
                // Always deep blue, like deep water — the owner's pick. There is no bright day look.
                .preferredColorScheme(.dark)
                .onChange(of: phase) { _, p in
                    // Coming back to the app: fetch what another device saved. Leaving it: write at once.
                    if p == .active { store.syncNow(); KitNotifier.scheduleAll(store); EmergencyLockScreen.refresh(store); if ShareFolder.isSet { ShareFolder.sync(store) } } else if p == .background { store.saveNow() }
                }
                // The logbook has just been read (or iCloud answered): the reminders follow it.
                .onChange(of: store.fileState) { KitNotifier.scheduleAll(store) }
                // One was made, changed or removed, here or on another device.
                .onChange(of: store.data.reminders) { KitNotifier.scheduleAll(store) }
                #if os(macOS)
                .frame(minWidth: 760, minHeight: 520)
                .onAppear { // test-run-only: "-windowSize:1312x848"
                    if let v = RunMode.value("windowSize"), RunMode.isUITest { let p = v.split(separator: "x").compactMap { Double($0) }
                        if p.count == 2 { DispatchQueue.main.async { NSApp.windows.first?.setContentSize(NSSize(width: p[0], height: p[1])) } } }
                }
                #endif
        }
        #if os(macOS)
        .defaultSize(width: 1100, height: 760)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Log a Scuba Dive") { openLog("scuba") }.keyboardShortcut("n")
                Button("Log a Freediving Session") { openLog("free") }.keyboardShortcut("n", modifiers: [.command, .shift])
            }
            CommandGroup(replacing: .help) {
                Button("All Keys") { NotificationCenter.default.post(name: .showKeys, object: nil) }.keyboardShortcut("?", modifiers: [.command, .shift])
            }
        }
        #endif
    }

    #if os(macOS)
    private func openLog(_ kind: String) { if let url = URL(string: "amsdivelog://log/\(kind)") { NSWorkspace.shared.open(url) } }
    #endif
}
