import SwiftUI
import DiveCore

// STUB — replaced by the "logbook" lane. Keep the type names and their inputs: other parts call them.

struct ScubaLogScreen: View { var body: some View { ComingScreen(name: "ScubaLogScreen") } }
struct DivePage: View { let diveID: String; var body: some View { ComingScreen(name: "DivePage") } }

/// The fields of one scuba dive, new or changed.
/// - `diveID` nil = a new dive, started from the last dive of the same kind.
/// - `fromPlanID`: a plan event (Planning) whose dive plan fills the "planned" side.
/// - `scan`: the scanned logbook page this dive is typed from (Old logbooks); it is saved on the dive.
/// - `forDiverID`: whose logbook is being typed ("" or nil = the owner's; the partner can be added on the same dive).
/// - `embedded`: true = shown inside another page (beside a scanned page), with its own Cancel and Save row and no sheet;
///   after Save it calls `onSaved(diveID)` and clears itself for the next dive (next number, same day and place).
struct DiveEditor: View {
    var diveID: String? = nil
    var fromPlanID: String? = nil
    var scan: ScanRef? = nil
    var forDiverID: String? = nil
    var embedded = false
    var onSaved: ((String) -> Void)? = nil
    var body: some View { ComingScreen(name: "DiveEditor") }
}

/// A page to draw on with a finger, Apple Pencil or the mouse: a signature or a sketch.
/// `onDone` gets the picture as PNG and, where the device can keep it, the drawing itself to go on drawing later.
struct DrawingSheet: View {
    let title: String
    var startDrawing: Data? = nil
    let onDone: (_ png: Data, _ drawing: Data?) -> Void
    var body: some View { ComingScreen(name: "DrawingSheet") }
}
