import SwiftUI
import DiveCore

// The building blocks every part of the app is made of, so all ten parts look and behave alike.
// Compact: small padding, Apple's standard text styles, rows as tall as their words.
// Pages are a `Page` of `Card`s; a page where something is changed is a `FormSheet` with Cancel and Save.
// (No SwiftUI `Form`: on the Mac it types text from the right and its rows cannot be dragged.)

/// A scrolling page on deep blue.
struct Page<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) { content }
                .padding(.horizontal, 8).padding(.vertical, 6)
                .frame(maxWidth: 900, alignment: .leading)
                .frame(maxWidth: .infinity)
        }
        .background(PageBackdrop())
        .foregroundStyle(Look.text)
        .scrollDismissesKeyboard(.interactively)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)   // no tall title row: the page starts at the top
        #endif
    }
}

/// A block on a page.
struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    @Environment(\.partTint) private var tint
    var body: some View {
        VStack(alignment: .leading, spacing: 4) { content }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            // A card takes the colour of its heading ("Gas" lime, "Conditions" periwinkle …); without one, the part's colour.
            .backgroundPreferenceValue(CardTintKey.self) { t in CardPaint(tint: t ?? tint) }
    }
}
/// A heading tells the card around it which colour to wear.
struct CardTintKey: PreferenceKey {
    static let defaultValue: Tint? = nil
    static func reduce(value: inout Tint?, nextValue: () -> Tint?) { value = value ?? nextValue() }
}
/// The paint of a card: the part's colour washing in from the top corner, and a rim in the same colour.
struct CardPaint: View {
    let tint: Tint
    var radius: CGFloat = 12
    var body: some View {
        RoundedRectangle(cornerRadius: radius).fill(Look.card)
            .overlay(RoundedRectangle(cornerRadius: radius).fill(LinearGradient(colors: [tint.color.opacity(0.30), tint.color.opacity(0.04)], startPoint: .topLeading, endPoint: .bottomTrailing)))
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(tint.color.opacity(0.55), lineWidth: 1))
    }
}

/// The heading of a card or a group: a symbol and a few words.
struct Heading: View {
    let title: String
    var symbol: String? = nil
    init(_ title: String, symbol: String? = nil) { self.title = title; self.symbol = symbol }
    @Environment(\.partTint) private var tint
    var body: some View {
        // The heading's own colour comes from its words; a heading no line knows wears the part's colour.
        let own = FieldIcon.isUnknown(title) ? tint : FieldIcon.of(title).tint
        HStack(spacing: 6) {
            IconBadge(symbol: symbol.map(Self.filled) ?? FieldIcon.of(title).symbol, tint: own, size: 30)
            Text(title).font(.headline).foregroundStyle(own.color)
        }
        .accessibilityAddTraits(.isHeader)
        .preference(key: CardTintKey.self, value: own)
    }
    /// Headings were written with outline symbols; in a full-colour square the filled one reads better.
    static func filled(_ symbol: String) -> String { FilledSymbol.of(symbol) }
}

/// A figure directly beside its name: "Depth 22 m".
struct Fact: View {
    let name: String
    let value: String
    init(_ name: String, _ value: String) { self.name = name; self.value = value }
    var body: some View {
        // A large icon in its own colour, the name in the same colour, the figure directly under its name.
        let icon = FieldIcon.of(name, unit: value)
        HStack(alignment: .center, spacing: 5) {
            if !name.isEmpty { IconBadge(symbol: icon.symbol, tint: icon.tint, size: 32) }
            VStack(alignment: .leading, spacing: 0) {
                if !name.isEmpty { Text(name).font(.caption.weight(.medium)).foregroundStyle(icon.tint.color) }
                Text(verbatim: value).font(.subheadline.weight(.semibold)).foregroundStyle(Look.text)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Fields side by side, as many as fit: two on an iPhone, more on an iPad or a Mac. Never three squeezed on a phone.
struct FieldGrid<Content: View>: View {
    var minimum: CGFloat = 150
    @ViewBuilder var content: Content
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: minimum), spacing: 6, alignment: .topLeading)], alignment: .leading, spacing: 4) { content }
    }
}
/// Facts side by side, as many as fit, each a large icon with its name and figure.
struct FactGrid<Content: View>: View {
    var minimum: CGFloat = 140
    @ViewBuilder var content: Content
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: minimum), spacing: 6, alignment: .topLeading)], alignment: .leading, spacing: 4) { content }
    }
}

/// Lays things out in rows and wraps to the next row when the width runs out (chips, facts).
struct Flow: Layout {
    var spacing: CGFloat = 6
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews)
        return CGSize(width: proposal.width ?? rows.width, height: rows.height)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = arrange(width: bounds.width, subviews)
        for (i, p) in rows.points.enumerated() { subviews[i].place(at: CGPoint(x: bounds.minX + p.x, y: bounds.minY + p.y), proposal: .unspecified) }
    }
    private func arrange(width: CGFloat, _ subviews: Subviews) -> (points: [CGPoint], width: CGFloat, height: CGFloat) {
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, maxW: CGFloat = 0
        var pts: [CGPoint] = []
        for s in subviews {
            let size = s.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width { x = 0; y += rowH + spacing; rowH = 0 }
            pts.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            rowH = max(rowH, size.height)
            maxW = max(maxW, x - spacing)
        }
        return (pts, maxW, y + rowH)
    }
}

/// A chip that is on or off (a tick of a dive, a role of a person).
struct Chip: View {
    let title: String
    var symbol: String? = nil
    let on: Bool
    let action: () -> Void
    @Environment(\.partTint) private var tint
    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(sign: on ? "checkmark" : (symbol ?? "plus")).font(.footnote.weight(.bold))
                Text(title).font(.subheadline.weight(on ? .semibold : .regular))
            }
            .padding(.horizontal, 9).frame(minHeight: 30)
            .background(on ? tint.color : tint.color.opacity(0.12), in: Capsule())
            .overlay(Capsule().strokeBorder(tint.color.opacity(on ? 1 : 0.7), lineWidth: 1.5))
            .foregroundStyle(on ? tint.ink : Look.text)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// An empty place that invites.
struct EmptyInvite: View {
    let symbol: String
    let title: String
    var button: String? = nil
    var action: (() -> Void)? = nil
    var body: some View {
        Card {
            VStack(spacing: 6) {
                IconBadge(symbol: FilledSymbol.of(symbol), tint: tint, size: 56)
                Text(title).font(.subheadline).multilineTextAlignment(.center)
                if let button, let action { Button(button, action: action).buttonStyle(MainButtonStyle()) }
            }
            .frame(maxWidth: .infinity).padding(.vertical, 4)
        }
    }
    @Environment(\.partTint) private var tint
}

#if os(macOS)
/// Cancel beside Save on a Mac sheet: an outline, the same size as the full-colour Save.
private struct SheetCancelStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline).foregroundStyle(Look.text)
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(Look.field.opacity(configuration.isPressed ? 0.7 : 1), in: RoundedRectangle(cornerRadius: 11))
            .overlay(RoundedRectangle(cornerRadius: 11).stroke(Look.line, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 11))
    }
}
#endif

/// A page where something is changed: Cancel and Save (or Done) in the bar; on the Mac, Escape is Cancel.
struct FormSheet<Content: View>: View {
    let title: String
    var saveWord = "Save"
    var canSave = true
    let onSave: () -> Void
    @ViewBuilder var content: Content
    @Environment(\.dismiss) private var dismiss
    @Environment(\.partTint) private var tint
    @EnvironmentObject private var store: Store
    @State private var openLists: Set<String> = []   // while a search list is open, Escape and ⌘S wait for it
    private var listOpen: Bool { !openLists.isEmpty }
    var body: some View {
        #if os(macOS)
        // On the Mac the system draws grey bars round a sheet; here the title and the buttons sit on the deep blue.
        VStack(spacing: 0) {
            Text(title).font(.headline).foregroundStyle(tint.color).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 10).padding(.vertical, 8)
            Page {
                if store.needsUpdate {
                    Label("This Mac cannot save yet: update the app here first. Another of your devices already uses a newer version.", systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline).foregroundStyle(Tint.amber.color).frame(maxWidth: .infinity, alignment: .leading)
                }
                content
            }
            Divider().overlay(Look.line)
            HStack(spacing: 8) {
                Spacer()
                Button("Cancel") { dismiss() }.buttonStyle(SheetCancelStyle()).frame(width: 120).keyboardShortcut(listOpen ? nil : .cancelAction).accessibilityIdentifier("form.cancel")
                Button(saveWord) { onSave(); dismiss() }.buttonStyle(MainButtonStyle()).frame(width: 120).disabled(!canSave || store.needsUpdate).keyboardShortcut(listOpen ? nil : KeyboardShortcut("s", modifiers: .command)).accessibilityIdentifier("form.save")
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
        }
        .background(Look.bg)
        .preferredColorScheme(.dark)
        .environment(\.pickOpen, $openLists)
        .frame(minWidth: 560, idealWidth: 640, minHeight: 520, idealHeight: 680)
        #else
        NavigationStack {
            Page {
                // Another device already saved with a newer version: this one cannot save until it is updated. Say so before he types.
                if store.needsUpdate {
                    Label("This device cannot save yet: update the app here first. Another of your devices already uses a newer version.", systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline).foregroundStyle(Tint.amber.color).frame(maxWidth: .infinity, alignment: .leading)
                }
                content
            }
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("form.cancel") }
                    ToolbarItem(placement: .confirmationAction) { Button(saveWord) { onSave(); dismiss() }.disabled(!canSave || store.needsUpdate).keyboardShortcut(listOpen ? nil : KeyboardShortcut("s", modifiers: .command)).accessibilityIdentifier("form.save") }
                }
        }
        .preferredColorScheme(.dark)
        .environment(\.pickOpen, $openLists)
        #endif
    }
}

// MARK: - Fields

/// A field: its LARGE icon in its own colour, and the name above the field.
/// The icon comes from the name by itself (Icons.swift); `unit` tells a temperature from a kind of water; `tall` is for note boxes.
struct FieldBox<Content: View>: View {
    let name: String
    var unit = ""
    var tall = false
    @ViewBuilder var content: Content
    var body: some View {
        if name.isEmpty { content } else {
            let icon = FieldIcon.of(name, unit: unit)
            HStack(alignment: tall ? .top : .center, spacing: 6) {
                IconBadge(symbol: icon.symbol, tint: icon.tint, size: 38)
                VStack(alignment: .leading, spacing: 1) {
                    Text(name).font(.footnote.weight(.medium)).foregroundStyle(icon.tint.color).lineLimit(1).minimumScaleFactor(0.8)
                    content
                }
            }
        }
    }
}
private extension View {
    func fieldLook() -> some View {
        self.textFieldStyle(.plain).padding(.horizontal, 7).frame(minHeight: 32).background(Look.field, in: RoundedRectangle(cornerRadius: 8))
    }
}

struct TextRow: View {
    let name: String
    @Binding var text: String
    var prompt = ""
    init(_ name: String, text: Binding<String>, prompt: String = "") { self.name = name; _text = text; self.prompt = prompt }
    var body: some View {
        FieldBox(name: name) { TextField(prompt, text: $text).multilineTextAlignment(.leading).fieldLook() }
    }
}

/// A box for longer words. Enter makes a new line, it never saves.
struct NoteRow: View {
    let name: String
    @Binding var text: String
    var minHeight: CGFloat = 80
    init(_ name: String, text: Binding<String>, minHeight: CGFloat = 80) { self.name = name; _text = text; self.minHeight = minHeight }
    var body: some View {
        FieldBox(name: name, tall: true) {
            TextEditor(text: $text)
                .scrollContentBackground(.hidden)
                .padding(2)
                .frame(minHeight: minHeight)
                .background(Look.field, in: RoundedRectangle(cornerRadius: 8))
        }
    }
}

/// A number with its unit beside it. Empty means "not said" (stored as 0). Comma or point both work.
struct NumberRow: View {
    let name: String
    @Binding var value: Double
    var unit = ""
    @State private var text = ""
    @FocusState private var focused: Bool
    init(_ name: String, value: Binding<Double>, unit: String = "") { self.name = name; _value = value; self.unit = unit }
    var body: some View {
        FieldBox(name: name, unit: unit) {
            HStack(spacing: 6) {
                TextField("", text: $text)
                    .textFieldStyle(.plain)
                    .multilineTextAlignment(.leading)
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
                    .focused($focused)
                    .onChange(of: text) { _, t in
                        // Only what he types is written back. Showing a stored 7.25 as "7.3" must never store 7.3.
                        guard focused else { return }
                        let v = Double(t.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)) ?? 0
                        if v.isFinite, abs(v) < 1_000_000_000 { value = v }
                    }
                if !unit.isEmpty { Text(unit).foregroundStyle(Look.quiet) }
            }
            .padding(.horizontal, 7).frame(minHeight: 32).background(Look.field, in: RoundedRectangle(cornerRadius: 8))
        }
        .onAppear { text = value == 0 ? "" : Num.text(value).replacingOccurrences(of: " ", with: "") }
        .onChange(of: value) { _, v in if !focused { text = v == 0 ? "" : Num.text(v).replacingOccurrences(of: " ", with: "") } }
    }
}
/// A number that may be missing altogether (water temperature: 0 °C is a real value).
struct OptNumberRow: View {
    let name: String
    @Binding var value: Double?
    var unit = ""
    @State private var text = ""
    @FocusState private var focused: Bool
    init(_ name: String, value: Binding<Double?>, unit: String = "") { self.name = name; _value = value; self.unit = unit }
    var body: some View {
        FieldBox(name: name, unit: unit) {
            HStack(spacing: 6) {
                TextField("", text: $text)
                    .textFieldStyle(.plain)
                    .multilineTextAlignment(.leading)
                    #if os(iOS)
                    .keyboardType(.numbersAndPunctuation)
                    #endif
                    .focused($focused)
                    .onChange(of: text) { _, t in
                        guard focused else { return }
                        let v = Double(t.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces))
                        if v == nil || (v!.isFinite && abs(v!) < 1_000_000_000) { value = v }
                    }
                if !unit.isEmpty { Text(unit).foregroundStyle(Look.quiet) }
            }
            .padding(.horizontal, 7).frame(minHeight: 32).background(Look.field, in: RoundedRectangle(cornerRadius: 8))
        }
        .onAppear { text = value.map { Num.text($0).replacingOccurrences(of: " ", with: "") } ?? "" }
    }
}
struct IntRow: View {
    let name: String
    @Binding var value: Int
    var unit = ""
    init(_ name: String, value: Binding<Int>, unit: String = "") { self.name = name; _value = value; self.unit = unit }
    var body: some View {
        NumberRow(name, value: Binding(get: { Double(value) }, set: { value = Int($0.rounded()) }), unit: unit)
    }
}

/// Pick one of a few choices from a menu (pick, don't type).
struct ChoiceRow: View {
    let name: String
    @Binding var selection: String
    let options: [(value: String, title: String)]
    var none: String? = "Not said"
    /// A quiet second line in the long list, to tell two same names apart.
    /// Worked out only when the list opens.
    private let details: () -> [String: String]
    init(_ name: String, selection: Binding<String>, options: [(value: String, title: String)], none: String? = "Not said",
         details: @autoclosure @escaping () -> [String: String] = [:]) {
        self.name = name; _selection = selection; self.options = options; self.none = none; self.details = details
    }
    var body: some View {
        FieldBox(name: name) {
            if DivePicks.isLong(options.count) {
                PickOpener(items: DivePicks.choices(options, none: none, details: details()), chosen: [selection], key: "choice-\(name)", pick: { selection = $0 }) { shown }
                    .buttonStyle(.plain)
            } else {
                Menu {
                    if let none { Button(none) { selection = "" } }
                    ForEach(options, id: \.value) { o in Button(o.title) { selection = o.value } }
                } label: { shown }
                .buttonStyle(.plain)
                #if os(macOS)
                .menuStyle(.borderlessButton)
                #endif
                .accessibilityIdentifier("choice-\(name)")
            }
        }
    }
    private var shown: some View {
        HStack {
            Text(options.first { $0.value == selection }?.title ?? (selection.isEmpty ? (none ?? "Pick") : selection)).lineLimit(2)
            Spacer(minLength: 4)
            Image(systemName: "chevron.up.chevron.down").font(.footnote).foregroundStyle(Look.quiet)
        }
        .padding(.horizontal, 7).frame(minHeight: 32).background(Look.field, in: RoundedRectangle(cornerRadius: 8)).contentShape(Rectangle())
    }
}

struct ToggleRow: View {
    let name: String
    @Binding var isOn: Bool
    init(_ name: String, isOn: Binding<Bool>) { self.name = name; _isOn = isOn }
    var body: some View {
        let icon = FieldIcon.of(name)
        HStack(spacing: 6) {
            IconBadge(symbol: icon.symbol, tint: icon.tint, size: 30)
            Toggle(name, isOn: $isOn).font(.subheadline).tint(icon.tint.color)
        }
        .frame(minHeight: 32)
    }
}

/// A day, picked from a calendar. An old dive may only have a month or a year — or no day at all.
struct DayRow: View {
    let name: String
    @Binding var day: String
    var allowPartial = false
    init(_ name: String, day: Binding<String>, allowPartial: Bool = false) { self.name = name; _day = day; self.allowPartial = allowPartial }
    private var precision: Int { switch day.count { case 10: 3; case 7: 2; case 4: 1; default: 0 } }
    private var date: Date { Day.date(day) ?? Date() }
    private let years: [Int] = Array((1950...(Calendar.current.component(.year, from: Date()) + 5)).reversed())
    var body: some View {
        FieldBox(name: name) {
            HStack(spacing: 8) {
                Menu {
                    Button("A day") { day = Day.text(date) }
                    if allowPartial {
                        Button("Only month and year") { day = String(Day.text(date).prefix(7)) }
                        Button("Only the year") { day = String(Day.text(date).prefix(4)) }
                    }
                    Button("Not known") { day = "" }
                } label: {
                    HStack(spacing: 4) {
                        Text(["Not known", "Year", "Month", "Day"][precision])
                        Image(systemName: "chevron.up.chevron.down").font(.footnote).foregroundStyle(Look.quiet)
                    }
                    .padding(.horizontal, 7).frame(minHeight: 32).background(Look.field, in: RoundedRectangle(cornerRadius: 8)).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                #if os(macOS)
                .menuStyle(.borderlessButton).fixedSize()
                #endif
                switch precision {
                case 3:
                    DatePicker("", selection: Binding(get: { date }, set: { day = Day.text($0) }), displayedComponents: .date).labelsHidden()
                        #if os(macOS)
                        .datePickerStyle(.compact).padding(.horizontal, 5).frame(minHeight: 32).background(Look.field, in: RoundedRectangle(cornerRadius: 8))
                        #endif
                        .environment(\.timeZone, TimeZone(identifier: "Europe/Stockholm")!)
                case 2:
                    Picker("", selection: Binding(get: { Int(day.suffix(2)) ?? 1 }, set: { day = String(day.prefix(4)) + "-" + String(format: "%02d", $0) })) {
                        ForEach(1...12, id: \.self) { m in Text(Calendar.current.monthSymbols[m - 1]).tag(m) }
                    }.labelsHidden()
                    yearPicker
                case 1: yearPicker
                default: EmptyView()
                }
                Spacer(minLength: 0)
            }
        }
    }
    private var yearPicker: some View {
        Picker("", selection: Binding(get: { Int(day.prefix(4)) ?? years[5] }, set: { day = String($0) + day.dropFirst(4) })) {
            ForEach(years, id: \.self) { y in Text(verbatim: String(y)).tag(y) }
        }.labelsHidden()
    }
}

/// A time of day ("09:40"), picked; "Not known" clears it.
struct TimeRow: View {
    let name: String
    @Binding var time: String
    init(_ name: String, time: Binding<String>) { self.name = name; _time = time }
    private var date: Date {
        let p = time.split(separator: ":").compactMap { Int($0) }
        return Calendar.current.date(bySettingHour: p.first ?? 9, minute: p.count > 1 ? p[1] : 0, second: 0, of: Date()) ?? Date()
    }
    var body: some View {
        FieldBox(name: name) {
            HStack(spacing: 8) {
                if time.isEmpty {
                    Button("Set a time") { time = "09:00" }.buttonStyle(SmallButtonStyle())
                } else {
                    DatePicker("", selection: Binding(get: { date }, set: { d in
                        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
                        time = String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
                    }), displayedComponents: .hourAndMinute).labelsHidden()
                    #if os(macOS)
                    .datePickerStyle(.compact).padding(.horizontal, 5).frame(minHeight: 32).background(Look.field, in: RoundedRectangle(cornerRadius: 8))
                    #endif
                    Button("Not known") { time = "" }.buttonStyle(SmallButtonStyle())
                }
                Spacer(minLength: 0)
            }
        }
    }
}

/// A mark from 1 to 5 (0 = not said), pressed like a row of dots with the number beside it.
struct MarkRow: View {
    let name: String
    @Binding var value: Int
    init(_ name: String, value: Binding<Int>) { self.name = name; _value = value }
    var body: some View {
        let icon = FieldIcon.of(name)
        HStack(spacing: 6) {
            IconBadge(symbol: icon.symbol, tint: icon.tint, size: 30)
            Text(name).font(.subheadline.weight(.medium)).foregroundStyle(icon.tint.color).frame(minWidth: 70, alignment: .leading)
            ForEach(1...5, id: \.self) { n in
                Button { value = value == n ? 0 : n } label: {
                    Image(sign: n <= value ? "diamond.fill" : "diamond").font(.title3).foregroundStyle(n <= value ? icon.tint.color : icon.tint.color.opacity(0.5))
                        .frame(width: 30, height: 32).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel("\(name) \(n) of 5")
            }
            Text(value == 0 ? "not said" : "\(value) of 5").font(.footnote).foregroundStyle(Look.quiet)
        }
    }
}

// MARK: - Picking places and people

/// The place of a dive: one of the dive sites, or just what was written.
struct SiteRow: View {
    @EnvironmentObject var store: Store
    @Binding var siteID: String
    @Binding var siteName: String
    var body: some View {
        let sites = store.data.live(store.data.sites).sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        VStack(alignment: .leading, spacing: 6) {
            ChoiceRow("Place", selection: $siteID, options: sites.map { ($0.id, $0.name) }, none: "Not one of my places",
                      details: DivePicks.siteTwins(sites))
            if siteID.isEmpty { TextRow("Place as written", text: $siteName) }
        }
    }
}

/// People picked from the People part (buddies, a guide, a centre). New ones are added in People.
struct ContactsRow: View {
    @EnvironmentObject var store: Store
    let name: String
    @Binding var ids: [String]
    var roles: [ContactRole] = []
    var body: some View {
        let all = store.data.live(store.data.contacts)
            .filter { c in roles.isEmpty || c.roles.contains { r in roles.map(\.rawValue).contains(r) } || ids.contains(c.id) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        let long = DivePicks.isLong(all.count)
        FieldBox(name: name) {
            Flow {
                // Many people: only the picked ones stay on the page (press to take one off), the rest are behind "Pick…".
                ForEach(long ? all.filter { ids.contains($0.id) } : all) { c in
                    Chip(title: c.name, on: ids.contains(c.id)) { toggle(c.id) }
                }
                if long {
                    PickOpener(items: all.map { c in PickItem(id: c.id, name: c.name, detail: c.roles.compactMap { ContactRole(rawValue: $0)?.title }.joined(separator: ", ")) },
                               chosen: Set(ids), several: true, key: "people-\(name)", pick: toggle) {
                        Label("Pick…", systemImage: "magnifyingglass")
                    }
                    .buttonStyle(SmallButtonStyle())
                }
                if all.isEmpty { Text("Add people in the People part first.").font(.footnote).foregroundStyle(Look.quiet) }
            }
        }
    }
    private func toggle(_ id: String) {
        if let i = ids.firstIndex(of: id) { ids.remove(at: i) } else { ids.append(id) }
    }
}

// MARK: - Notices

/// The one short message at the bottom of the screen, with Undo when there is something to undo.
struct ToastView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        if let t = store.toast {
            HStack(spacing: 12) {
                Text(t.text).font(.subheadline)
                if let undo = t.undo { Button("Undo") { undo(); store.hideToast() }.buttonStyle(SmallButtonStyle()) }
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(Look.field, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Look.line, lineWidth: 1))
            .foregroundStyle(Look.text)
            .padding(.horizontal, 12).padding(.bottom, 8)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .accessibilityIdentifier("toast")
        }
    }
}

/// One plain line when something about saving needs saying.
struct StorageNoticeView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        if store.needsUpdate {
            notice("This device has an older version of the app than the one that saved your logbook. Update the app here before you change anything.", symbol: "arrow.down.circle")
        } else if let n = store.storageNotice {
            VStack(alignment: .leading, spacing: 6) {
                notice(n, symbol: "icloud")
                if store.fileState == .looking { Button("There is no logbook from before — start here") { store.startWithoutWaiting() }.buttonStyle(SmallButtonStyle()) }
                if store.fileState == .damaged { Button("Go on with what this device holds") { store.keepThisDevice() }.buttonStyle(SmallButtonStyle()) }
            }
        }
    }
    private func notice(_ text: String, symbol: String) -> some View {
        Card { HStack(alignment: .top, spacing: 8) { Image(sign: symbol).foregroundStyle(Look.quiet); Text(text).font(.footnote) } }
            .accessibilityIdentifier("storage.notice")
    }
}
