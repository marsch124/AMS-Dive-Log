import SwiftUI
import AMSKeys
#if os(macOS)
import AppKit
#endif

/// The keys of this app, shown in the All keys window (⇧⌘?). The keys are fixed, so the window has no Settings button.
enum AllKeysList {
    static var groups: [KeysGroup] {
        [
            KeysGroup(title: "Log", rows: [
                KeysRow(id: "logScuba", symbol: "water.waves", title: "Log a scuba dive", key: "⌘N"),
                KeysRow(id: "logFree", symbol: "lungs", title: "Log a freediving session", key: "⇧⌘N"),
            ]),
            KeysGroup(title: "On a page you change", rows: [
                KeysRow(id: "save", symbol: "checkmark", title: "Save", key: "⌘S"),
                KeysRow(id: "cancel", symbol: "xmark", title: "Cancel", key: "esc"),
            ]),
            KeysGroup(title: "Scuba logbook", rows: [
                KeysRow(id: "scubaAdd", symbol: "plus", title: "Log a dive (on the scuba list)", key: "⌥⌘N"),
                KeysRow(id: "diveChange", symbol: "pencil", title: "Change this dive (on a dive page)", key: "⌘E"),
            ]),
            KeysGroup(title: "Freediving", rows: [
                KeysRow(id: "freeAdd", symbol: "lungs", title: "Log a session (on the freediving list)", key: "⌥⌘N"),
            ]),
            KeysGroup(title: "Add something new (on its own list)", rows: [
                KeysRow(id: "addSite", symbol: "mappin.and.ellipse", title: "Add a dive site", key: "⌥⌘N"),
                KeysRow(id: "addPerson", symbol: "person.badge.plus", title: "Add a person", key: "⌥⌘N"),
                KeysRow(id: "addTrip", symbol: "airplane", title: "Add a trip", key: "⌥⌘N"),
                KeysRow(id: "addHighlight", symbol: "star", title: "Add a highlight", key: "⌥⌘N"),
                KeysRow(id: "addLife", symbol: "fish", title: "Add a kind of sea life", key: "⌥⌘N"),
            ]),
            KeysGroup(title: "Old logbooks", rows: [
                KeysRow(id: "pagePrev", symbol: "chevron.left", title: "Page before", key: "⌥⌘←"),
                KeysRow(id: "pageNext", symbol: "chevron.right", title: "Next page of the scan", key: "⌥⌘→"),
                KeysRow(id: "pageDone", symbol: "checkmark.circle", title: "Mark page done", key: "⌥⌘↩"),
                KeysRow(id: "pageNextOpen", symbol: "arrow.down.to.line", title: "Next page not done", key: "⌥⌘↓"),
                KeysRow(id: "editorSave", symbol: "checkmark", title: "Save the dive beside the page", key: "⌘S"),
            ]),
            KeysGroup(title: "Help", rows: [
                KeysRow(id: "keys", symbol: "keyboard", title: "All keys", key: "⇧⌘?"),
            ]),
        ]
    }
}

/// The shared All keys window (AMS-Keys), the same in every AMS app.
struct AllKeysSheet: View {
    @Binding var isShown: Bool
    @State private var how = false

    var body: some View {
        KeysWindow(groups: AllKeysList.groups, tint: Look.action, openHelp: { how = true }, done: { isShown = false })
            #if !os(macOS)
            .presentationSizing(.page)
            #endif
            .sheet(isPresented: $how) {
                NavigationStack {
                    GuideView()
                        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { how = false } } }
                }
                .preferredColorScheme(.dark)
                #if os(macOS)
                .frame(minWidth: 520, minHeight: 600)
                #endif
            }
    }
}

extension Notification.Name {
    static let showKeys = Notification.Name("showKeys")
}

/// ⇧⌘? opens the All keys window. macOS keeps ⇧⌘? for its own "open the Help menu" and takes it before a menu item
/// is asked, so on the Mac the key is caught here, ahead of the menus.
struct AllKeysKeyCatcher: ViewModifier {
    #if os(macOS)
    @State private var monitor: Any?
    #endif

    func body(content: Content) -> some View {
        #if os(macOS)
        content
            .onAppear {
                guard monitor == nil else { return }
                monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                    let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting(.capsLock)
                    let key = event.charactersIgnoringModifiers
                    if flags == [.command, .shift], key == "?" || key == "/" {
                        NotificationCenter.default.post(name: .showKeys, object: nil)
                        // The Mac also opens its Help menu for ⇧⌘?; close it again so it does not take the window's keys.
                        for delay in [0.0, 0.05, 0.2] {
                            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { NSApp.helpMenu?.cancelTracking(); NSApp.mainMenu?.cancelTracking() }
                        }
                        return nil
                    }
                    return event
                }
            }
            .onDisappear { if let monitor { NSEvent.removeMonitor(monitor) }; monitor = nil }
        #else
        content
        #endif
    }
}
