import SwiftUI
import DiveCore

// The look the owner picked on 7 Dec 2026: ALWAYS deep blue, like deep water (no bright day look).
// Colours mean ONE thing in the whole app: the WATER of a dive
//   tropical = sun yellow · home waters = green · deep and caves = ocean blue · ice = white · pool = light blue.
// Nothing else is told by a colour: scuba and freediving, and the ten parts, are told apart by their name and
// their symbol; the star is white; "to check" and "overdue" are a symbol with a word. Never teal.
// Icons inside the app are Apple's SF Symbols only.

enum Look {
    /// The page: deep water.
    static let bg = Color(red: 0x07 / 255, green: 0x1E / 255, blue: 0x3D / 255)
    /// A tile or card on the page.
    static let card = Color(red: 0x11 / 255, green: 0x32 / 255, blue: 0x5C / 255)
    /// A field or chip on a card.
    static let field = Color(red: 0x19 / 255, green: 0x41 / 255, blue: 0x74 / 255)
    static let line = Color(red: 0x2A / 255, green: 0x52 / 255, blue: 0x88 / 255)
    static let text = Color.white
    /// Names and quiet words beside a figure.
    static let quiet = Color(red: 0xA9 / 255, green: 0xC3 / 255, blue: 0xE4 / 255)
    /// The main button: full colour, never grey.
    static let action = Color(red: 0x2F / 255, green: 0x8C / 255, blue: 0xFF / 255)

    static func water(_ w: Water) -> Color {
        switch w {
        case .tropical: Color(red: 0xF6 / 255, green: 0xC2 / 255, blue: 0x1A / 255)
        case .home: Color(red: 0x3D / 255, green: 0xBB / 255, blue: 0x63 / 255)
        case .deep: Color(red: 0x2F / 255, green: 0x8C / 255, blue: 0xFF / 255)
        case .ice: Color.white
        case .pool: Color(red: 0x9C / 255, green: 0xCB / 255, blue: 0xFF / 255)
        }
    }
}

/// The main button of a page: full colour, white words, as wide as it is given.
struct MainButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.horizontal, 12)
            .background(Look.action.opacity(enabled ? (configuration.isPressed ? 0.8 : 1) : 0.5), in: RoundedRectangle(cornerRadius: 12))
            .contentShape(RoundedRectangle(cornerRadius: 12))
    }
}

/// A smaller button beside others: an outline, same height for all of them.
struct SmallButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Look.text)
            .frame(minHeight: 36)
            .padding(.horizontal, 12)
            .background(Look.field.opacity(configuration.isPressed ? 0.7 : 1), in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Look.line, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 10))
    }
}

// MARK: - Marks: one meaning each, never without their word where it is not obvious

/// The round dot of a dive's water. The only thing in the app told by a colour.
struct WaterDot: View {
    let water: String
    var size: CGFloat = 12
    var body: some View {
        if let w = Water.of(water) {
            Circle().fill(Look.water(w)).frame(width: size, height: size).accessibilityLabel(w.title)
        } else {
            Circle().stroke(Look.quiet, lineWidth: 1).frame(width: size, height: size).accessibilityLabel("Water not said")
        }
    }
}
/// The dot with the water's name beside it.
struct WaterLabel: View {
    let water: String
    var body: some View {
        HStack(spacing: 6) { WaterDot(water: water); Text(Water.of(water)?.title ?? "Water not said").font(.subheadline).foregroundStyle(Look.quiet) }
    }
}
/// A white star: a round number, a first, or set by hand. It also puts the dive into Highlights.
struct StarMark: View {
    var body: some View { Image(systemName: "star.fill").foregroundStyle(.white).accessibilityLabel("Star") }
}
/// "To check": a best guess that a person still has to look at.
struct ToCheckMark: View {
    var word = true
    var body: some View {
        HStack(spacing: 4) { Image(systemName: "questionmark.circle"); if word { Text("To check") } }
            .font(.footnote).foregroundStyle(Look.text).accessibilityLabel("To check")
    }
}
/// How complete a dive is: a dotted, half or full circle with its word.
struct CompletenessMark: View {
    let level: Completeness
    var word = true
    var body: some View {
        HStack(spacing: 4) { Image(systemName: level.symbol); if word { Text(level.title) } }
            .font(.footnote).foregroundStyle(Look.quiet).accessibilityLabel("Completeness: \(level.title)")
    }
}
/// "Calculated": a figure the app worked out; it can be typed over.
struct CalculatedMark: View {
    var body: some View {
        HStack(spacing: 4) { Image(systemName: "function"); Text("calculated") }.font(.footnote).foregroundStyle(Look.quiet).accessibilityLabel("Calculated by the app")
    }
}
/// "Overdue": the day has passed. A symbol with its word — never a colour alone.
struct OverdueMark: View {
    var body: some View {
        HStack(spacing: 4) { Image(systemName: "exclamationmark.circle"); Text("Overdue") }.font(.footnote.weight(.semibold)).foregroundStyle(Look.text).accessibilityLabel("Overdue")
    }
}
/// "Private": shown only here, never printed or shared unless asked.
struct PrivateMark: View {
    var body: some View {
        HStack(spacing: 4) { Image(systemName: "lock"); Text("Private") }.font(.footnote).foregroundStyle(Look.quiet).accessibilityLabel("Private")
    }
}

// MARK: - Run modes (tests and pictures)

enum RunMode {
    private static let args = ProcessInfo.processInfo.arguments
    static let isUITest = args.contains("-uiTesting")
    /// The value of "-name value" or "-name:value". The colon form is for pictures on the Mac, where a bare word
    /// after a flag can reach the app as a file to open (then it shows no window at all).
    static func value(_ name: String) -> String? {
        if let hit = args.first(where: { $0.hasPrefix("-\(name):") }) { return String(hit.dropFirst(name.count + 2)) }
        guard let i = args.firstIndex(of: "-\(name)"), i + 1 < args.count, !args[i + 1].hasPrefix("-") else { return nil }
        return args[i + 1]
    }
    /// "-open:scuba" opens a part directly, for tests and pictures.
    static var openKey: String? { isUITest ? value("open") : nil }
    /// "-show:diveForm" puts a sheet or a deeper screen on the window. Each part reads its own keys.
    static var showKey: String? { isUITest ? value("show") : nil }
    /// The iPhone/iPad edition running on a Mac (TestFlight offers it beside the real Mac edition).
    static var isPhoneEditionOnMac: Bool {
        #if os(iOS)
        return ProcessInfo.processInfo.isiOSAppOnMac
        #else
        return false
        #endif
    }
    static var isMac: Bool {
        #if os(macOS)
        return true
        #else
        return false
        #endif
    }
}
