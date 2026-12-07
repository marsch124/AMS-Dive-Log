import SwiftUI
import DiveCore

// STUB — replaced by the "imports" lane. Keep the type names and their inputs: other parts call them.

/// Everything that comes in from outside: import files waiting in the app's Import folder, dive-computer files, AMS Apnea sessions.
struct ImportScreen: View { var body: some View { ComingScreen(name: "ImportScreen") } }

/// The depth curve of a dive, drawn from its dive-computer files. Shows nothing when there is no file it can read.
struct DiveProfileView: View {
    let fileIDs: [String]
    var body: some View { EmptyView() }
}

/// Numbers read from a photographed wet-notes page, on this device. Every number is a best guess: the caller marks them "to check".
struct WetNotesReading: Equatable {
    var day = ""
    var timeIn = ""
    var maxDepth: Double? = nil
    var minutes: Double? = nil
    var startBar: Double? = nil
    var endBar: Double? = nil
    var temperature: Double? = nil
    var text = ""
}

enum WetNotes {
    static func read(_ picture: Data) async -> WetNotesReading { WetNotesReading() }
}
