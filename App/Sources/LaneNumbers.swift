import SwiftUI
import DiveCore

// STUB — replaced by the "numbers" lane. Keep the type names and their inputs: other parts call them.

struct NumbersScreen: View { var body: some View { ComingScreen(name: "NumbersScreen") } }
struct SettingsScreen: View { var body: some View { ComingScreen(name: "SettingsScreen") } }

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
    var body: some View { EmptyView() }
}
