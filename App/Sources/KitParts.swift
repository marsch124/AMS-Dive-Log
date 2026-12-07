import SwiftUI
import DiveCore

// Small pieces shared by the four screens of the kit lane (Equipment, Planning, Due soon, Medical).
// Look: every row starts with a large badge whose symbol AND colour say what it is; figures sit in Facts.

// MARK: - What a thing looks like (symbol and colour by kind)

enum KitLook {
    /// A kind of gear: its own symbol and colour, so a list of gear is never one colour.
    static func gear(_ raw: String) -> (symbol: String, tint: Tint) {
        switch GearKind(rawValue: raw) ?? .other {
        case .regulator: ("gauge.with.dots.needle.67percent", .sky)
        case .cylinder: ("cylinder.fill", .amber)
        case .computer: ("applewatch", .periwinkle)
        case .suit: ("tshirt.fill", .coral)
        case .bcd: ("backpack.fill", .violet)
        case .light: ("flashlight.on.fill", .marigold)
        case .fins: ("figure.open.water.swim", .green)
        case .mask: ("eyeglasses", .pink)
        case .reel: ("point.topleft.down.to.point.bottomright.curvepath.fill", .lime)
        case .camera: ("camera.fill", .magenta)
        case .other: ("shippingbox.fill", .paper)
        }
    }
    /// A kind of service note.
    static func service(_ what: String) -> (symbol: String, tint: Tint) {
        switch what {
        case "service": ("wrench.and.screwdriver.fill", .orange)
        case "visual test": ("eye.fill", .lime)
        case "hydro test": ("gauge.with.dots.needle.67percent", .amber)
        case "repair": ("hammer.fill", .coral)
        case "battery": ("battery.100percent.bolt", .green)
        default: ("note.text", .paper)
        }
    }
    /// A kind of plan.
    static func plan(_ kind: String) -> (symbol: String, tint: Tint) {
        switch kind {
        case "day": ("sun.max.fill", .marigold)
        case "trip": ("airplane", .sky)
        default: ("arrow.down.to.line", .coral)
        }
    }
    /// A checklist group: "7 days before", "the evening before", "at the site", charging, after the dive — each its own colour.
    static func list(_ c: Checklist) -> (symbol: String, tint: Tint) {
        switch KitRules.role(of: c) {
        case .charging: return ("battery.100percent.bolt", .lime)
        case .after: return ("flag.checkered", .coral)
        case .before:
            switch KitRules.daysBefore(of: c) {
            case 0: return ("mappin.and.ellipse", .green)
            case 1: return ("moon.stars.fill", .violet)
            case 2...6: return ("calendar", .magenta)
            default: return ("calendar.badge.clock", .sky)
            }
        }
    }
    /// What is due: service wrench, test, certificate card, medical, reminder bell, look-back arrow.
    static func due(_ kind: String) -> (symbol: String, tint: Tint, name: String) {
        switch kind {
        case "service": ("wrench.and.screwdriver.fill", .orange, "Service")
        case "test": ("gauge.with.dots.needle.67percent", .sky, "Test")
        case "paper": ("person.text.rectangle.fill", .lime, "Valid until")
        case "medical": ("cross.case.fill", .pink, "Valid until")
        case "followUp": ("arrow.counterclockwise.circle.fill", .violet, "Look back")
        default: ("bell.fill", .amber, "Reminder")
        }
    }
    /// A kind of medical note.
    static func medical(_ kind: String) -> (symbol: String, tint: Tint) {
        switch kind {
        case "exam": ("stethoscope", .sky)
        case "condition": ("heart.text.square.fill", .magenta)
        case "injury": ("bandage.fill", .coral)
        case "incident": ("exclamationmark.triangle.fill", .amber)
        case "medicine": ("pills.fill", .pink)
        default: ("note.text", .paper)
        }
    }
}

// MARK: - Pieces

/// The main button at the top of a part. The part's name is already in the title bar, so it is not repeated here.
struct KitTop: View {
    let button: String, id: String
    let action: () -> Void
    var body: some View {
        Button(action: action) { Label(button, systemImage: "plus") }
            .buttonStyle(MainButtonStyle())
            .accessibilityIdentifier(id)
    }
}

/// A heading with a colour of its own (a checklist group, a due group); the card around it takes the colour.
struct KitHeading: View {
    let title: String, symbol: String, tint: Tint
    var body: some View {
        HStack(spacing: 6) {
            IconBadge(symbol: FilledSymbol.of(symbol), tint: tint, size: 30)
            Text(title).font(.headline).foregroundStyle(tint.color)
        }
        .accessibilityAddTraits(.isHeader)
        .preference(key: CardTintKey.self, value: tint)
    }
}

/// The small arrow at the end of a row that opens a page, in the part's colour.
struct KitChevron: View {
    @Environment(\.partTint) private var tint
    var body: some View { Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(tint.color).accessibilityHidden(true) }
}

extension View {
    /// A row on a card: a slightly lighter, rounded strip, so rows are told apart without lines or padding.
    func kitRow() -> some View {
        padding(.horizontal, 6).padding(.vertical, 3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Look.field.opacity(0.7), in: RoundedRectangle(cornerRadius: 10))
    }
}

/// A line with a badge: a symbol in its colour and some words (a gas, a stop, a time).
struct KitLine: View {
    let symbol: String, tint: Tint
    let text: String
    var body: some View {
        HStack(spacing: 8) {
            IconBadge(symbol: symbol, tint: tint, size: 34)
            Text(text).font(.subheadline.weight(.semibold))
            Spacer(minLength: 0)
        }
        .kitRow()
        .accessibilityElement(children: .combine)
    }
}

/// A large tick circle: filled green when done, an outline in the part's colour when open.
struct KitTick: View {
    let done: Bool
    @Environment(\.partTint) private var tint
    var body: some View {
        Image(systemName: done ? "checkmark.circle.fill" : "circle")
            .font(.title)
            .foregroundStyle(done ? Tint.green.color : tint.color)
            .frame(width: 34, height: 34)
            .accessibilityHidden(true)
    }
}

/// The grip of a line that can be dragged to another place. Dropping on another line puts it there.
/// The words "Press and hold the grip, then drag" are said by the list that uses it.
private struct KitGrip: View {
    let id: String
    @Environment(\.partTint) private var tint
    var body: some View {
        IconBadge(symbol: "line.3.horizontal", tint: tint, size: 34)
            .frame(width: 36, height: 40)
            .contentShape(Rectangle())
            .draggable(id)
            .accessibilityLabel("Grip to drag this line")
    }
}

/// A list of lines changed in a form: each line has its grip (drag to arrange), its fields, and "Remove".
/// Nothing here saves: the form around it does, with its Save button.
struct KitEditableList<T: Identifiable & Equatable, Row: View>: View where T.ID == String {
    @Binding var items: [T]
    var addWord: String
    var make: () -> T
    @ViewBuilder var row: (Binding<T>) -> Row
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach($items) { $item in
                HStack(alignment: .top, spacing: 4) {
                    KitGrip(id: item.id)
                    row($item)
                    Button("Remove") { items.removeAll { $0.id == item.id } }
                        .buttonStyle(SmallButtonStyle())
                }
                .kitRow()
                .dropDestination(for: String.self) { ids, _ in
                    guard let from = ids.first.flatMap({ f in items.firstIndex { $0.id == f } }),
                          let to = items.firstIndex(where: { $0.id == item.id }), from != to else { return false }
                    withAnimation { items.move(fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to) }
                    return true
                }
            }
            if items.count > 1 { Text("To arrange: press and hold the grip at the left of a line, then drag it to its new place.").font(.footnote).foregroundStyle(Look.quiet) }
            Button { items.append(make()) } label: { Label(addWord, systemImage: "plus") }.buttonStyle(SmallButtonStyle())
        }
    }
}

/// Which diver: one chip each, "Erik" and "Maria".
struct KitDiverChips: View {
    @EnvironmentObject var store: Store
    @Binding var diverID: String
    var body: some View {
        let divers = store.data.liveDivers
        if divers.count > 1 {
            Flow { ForEach(divers) { d in Chip(title: d.firstName, symbol: "person", on: diverID == d.id) { diverID = d.id } } }
        }
    }
}

extension Store {
    /// A short "Removed" notice whose Undo puts the whole record back as it was before a change inside it.
    func kitUndo<T: Record>(_ before: T, in path: WritableKeyPath<AppData, [T]>, word: String) {
        showToast("\(word) removed") { [weak self] in self?.put(before, in: path, action: "put back") }
    }
}
