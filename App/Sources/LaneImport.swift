import SwiftUI
import DiveCore

// The "imports" lane: everything that comes in from outside. Other parts call the three names below.
// The work is in Import*.swift (screen pieces) and Core's Import*.swift (the rules, tested).

/// Everything that comes in from outside: import files waiting in the app's Import folder, dive-computer files, AMS Apnea sessions.
struct ImportScreen: View {
    @EnvironmentObject var store: Store
    @State private var history: [ImportHistoryEntry] = []
    var body: some View {
        Page {
            ImportFilesCard(history: $history)
            ImportComputerCard(history: $history)
            ImportApneaCard(history: $history)
            ImportHistoryCard(history: history)
        }
        .navigationTitle("Import")
        .onAppear { history = ImportIO.history(store) }
        .accessibilityIdentifier("import.screen")
    }
}

/// The depth curve of a dive, drawn from its dive-computer files. Shows nothing when there is no file it can read.
struct DiveProfileView: View {
    let fileIDs: [String]
    var body: some View { ImportProfileBody(fileIDs: fileIDs) }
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
    static func read(_ picture: Data) async -> WetNotesReading {
        let lines = await ImportWetNotesReader.recognise(picture)
        let f = WetNotesRules.find(in: lines)
        return WetNotesReading(day: f.day, timeIn: f.timeIn, maxDepth: f.maxDepth, minutes: f.minutes, startBar: f.startBar,
                               endBar: f.endBar, temperature: f.temperature, text: lines.joined(separator: "\n"))
    }
}
