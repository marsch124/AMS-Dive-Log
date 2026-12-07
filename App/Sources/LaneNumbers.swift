import SwiftUI
import DiveCore

// The "numbers" lane: Numbers and records, Settings, Print / PDF. The screens live in Numbers…, Settings…, Print… files.

struct NumbersScreen: View { var body: some View { NumbersView() } }
struct SettingsScreen: View { var body: some View { SettingsView() } }

/// What can be printed or shared as a PDF.
enum PrintWhat: Hashable {
    case dive(String)
    case year(Int, diverID: String)
    case logbook(diverID: String)
    case highlight(String)
    case certificates(diverID: String)
    case site(String)
    case career(diverID: String)
}

/// A small "Print or share" button for a page's toolbar. It asks for the look (Logbook page / Plain) and makes the PDF.
struct PrintButton: View {
    let what: PrintWhat
    init(_ what: PrintWhat) { self.what = what }
    @State private var open = false
    var body: some View {
        Button { open = true } label: { Label("Print or share", systemImage: "printer") }
            .accessibilityIdentifier("print.button")
            .sheet(isPresented: $open) { PrintSheet(what: what) }
    }
}
