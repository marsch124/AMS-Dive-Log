import SwiftUI
import DiveCore

// The look, as the owner asked on 7 Dec 2026 (second word, after seeing the first screens): MORE COLOUR,
// LESS PADDING, LARGE ICONS — "take inspiration from India, where people take pride in colouring their
// lorries, houses and elephants".
//   · The page stays deep blue, like deep water; everything on it is in full, strong colour.
//   · Every part of the app has its OWN colour (`Part.tint`): its tile, headings, buttons, chips and cards.
//   · Every field and fact has a LARGE icon in a full-colour square (`FieldIcon`, in Icons.swift).
//   · The round DOT is still the water of a dive: tropical yellow · home green · deep blue · ice white · pool light blue.
//   · Never teal. Icons inside the app are Apple's SF Symbols only.

extension Color {
    init(hex: UInt32) { self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255) }
}

/// The paint box: strong colours that sing on deep blue (marigold, hot pink, vermilion, royal blue, lime, violet …).
enum Tint: String, CaseIterable {
    case royal, pink, paper, marigold, green, coral, violet, sky, lime, magenta, orange, amber, red, periwinkle, ice, silver, rose
    var color: Color {
        switch self {
        case .royal: Color(hex: 0x3D7BFF)
        case .pink: Color(hex: 0xFF3D9A)
        case .paper: Color(hex: 0xE8BC72)
        case .marigold: Color(hex: 0xFFD21A)
        case .green: Color(hex: 0x2FCB6B)
        case .coral: Color(hex: 0xFF7A5C)
        case .violet: Color(hex: 0x8A63FF)
        case .sky: Color(hex: 0x4FB8FF)
        case .lime: Color(hex: 0xB4E033)
        case .magenta: Color(hex: 0xC94DFF)
        case .orange: Color(hex: 0xFF7A1A)
        case .amber: Color(hex: 0xFFA51A)
        case .red: Color(hex: 0xF0443A)
        case .periwinkle: Color(hex: 0x8FA8FF)
        case .ice: Color(hex: 0xA9D8FF)
        case .silver: Color(hex: 0xC9D6E8)
        case .rose: Color(hex: 0xFF8FB3)
        }
    }
    /// Words and symbols ON a full-colour fill: white on the strong colours, deep navy on the light ones.
    var ink: Color {
        switch self {
        case .royal, .pink, .violet, .magenta, .red: .white
        default: Look.bg
        }
    }
}

private struct PartTintKey: EnvironmentKey { static let defaultValue: Tint = .royal }
extension EnvironmentValues {
    /// The colour of the part of the app this screen belongs to.
    var partTint: Tint {
        get { self[PartTintKey.self] }
        set { self[PartTintKey.self] = newValue }
    }
}
extension View {
    /// Everything inside is in this part's colour: headings, buttons, chips, cards, switches.
    func part(_ tint: Tint) -> some View { environment(\.partTint, tint).tint(tint.color) }
}

/// An icon in a full-colour rounded square — the large icon of a field, a fact or a heading.
struct IconBadge: View {
    let symbol: String
    let tint: Tint
    var size: CGFloat = 34
    var body: some View {
        Image(sign: symbol)
            .font(.system(size: size * 0.54, weight: .semibold))
            .foregroundStyle(tint.ink)
            .frame(width: size, height: size)
            .background(tint.color, in: RoundedRectangle(cornerRadius: size * 0.28))
            .accessibilityHidden(true)
    }
}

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
    /// A full colour for the few places that belong to no part (a progress bar in a guide picture).
    static let action = Tint.royal.color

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
    @Environment(\.partTint) private var tint
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(tint.ink)
            .frame(maxWidth: .infinity, minHeight: 40)
            .padding(.horizontal, 10)
            .background(tint.color.opacity(enabled ? (configuration.isPressed ? 0.8 : 1) : 0.5), in: RoundedRectangle(cornerRadius: 11))
            .contentShape(RoundedRectangle(cornerRadius: 11))
    }
}

/// A smaller button beside others: an outline, same height for all of them.
struct SmallButtonStyle: ButtonStyle {
    @Environment(\.partTint) private var tint
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(tint.color)
            .frame(minHeight: 34)
            .padding(.horizontal, 10)
            .background(tint.color.opacity(configuration.isPressed ? 0.30 : 0.16), in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(tint.color, lineWidth: 1.5))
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
/// A golden star: a round number, a first, or set by hand. It also puts the dive into Highlights.
struct StarMark: View {
    var body: some View { Image(systemName: "star.fill").foregroundStyle(Tint.marigold.color).accessibilityLabel("Star") }
}
/// "To check": a best guess that a person still has to look at.
struct ToCheckMark: View {
    var word = true
    var body: some View {
        HStack(spacing: 4) { Image(systemName: "questionmark.circle.fill"); if word { Text("To check") } }
            .font(.footnote.weight(.semibold)).foregroundStyle(Tint.amber.color).accessibilityLabel("To check")
    }
}
/// How complete a dive is: a dotted, half or full circle with its word.
struct CompletenessMark: View {
    let level: Completeness
    var word = true
    var body: some View {
        HStack(spacing: 4) { Image(sign: level.symbol); if word { Text(level.title) } }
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
        HStack(spacing: 4) { Image(systemName: "exclamationmark.circle.fill"); Text("Overdue") }.font(.footnote.weight(.semibold)).foregroundStyle(Tint.red.color).accessibilityLabel("Overdue")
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

extension Image {
    /// A sign by name: names starting "ams." are the app's own drawn symbols (Equipment: tank, light and
    /// computer — Apple has no dive gear), everything else is one of Apple's SF Symbols.
    init(sign: String) {
        if sign.hasPrefix("ams.") { self.init(sign) } else { self.init(systemName: sign) }
    }
}
