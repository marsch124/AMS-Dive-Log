import SwiftUI
import DiveCore

// 0.10.4: when a list to pick from is long it opens with search on top (SearchPick); short lists stay menus.

enum DivePicks {
    /// A list with more names than this gets the search.
    static let shortest = 10
    static func isLong(_ count: Int) -> Bool { count > shortest }

    /// The rows of a `ChoiceRow`: the "Not said" line on top, then the choices in their order.
    static func choices(_ options: [(value: String, title: String)], none: String?, details: [String: String] = [:]) -> [PickItem<String>] {
        (none.map { [PickItem(id: "", name: $0, pinned: true)] } ?? []) + options.map { PickItem(id: $0.value, name: $0.title, detail: details[$0.value] ?? "") }
    }

    /// What tells two places or people of the same name apart; empty for a name that stands alone.
    static func twins<T>(_ list: [T], id: (T) -> String, name: (T) -> String, detail: (T) -> String) -> [String: String] {
        let twice = Dictionary(grouping: list) { PickSearch.fold(name($0)) }.filter { $0.value.count > 1 }
        return Dictionary(twice.values.flatMap { $0 }.map { (id($0), detail($0)) }, uniquingKeysWith: { a, _ in a })
    }

    /// Two places of the same name: told apart by region and country.
    static func siteTwins(_ sites: [Site]) -> [String: String] {
        twins(sites, id: \.id, name: \.name) { [$0.region, $0.country].filter { !$0.isEmpty }.joined(separator: ", ") }
    }

    /// Two people of the same name: told apart by what they are and where.
    static func peopleTwins(_ people: [Contact]) -> [String: String] {
        twins(people, id: \.id, name: \.name) { c in (c.roles.compactMap { ContactRole(rawValue: $0)?.title } + [c.place]).filter { !$0.isEmpty }.joined(separator: " · ") }
    }
}

// MARK: - Escape and ⌘S wait while a list is open (Mac, and a keyboard on iPad)
// The page keeps the set of lists that are open; every button has its own entry in it.

private struct PickOpenKey: EnvironmentKey { static let defaultValue: Binding<Set<String>>? = nil }
extension EnvironmentValues {
    var pickOpen: Binding<Set<String>>? {
        get { self[PickOpenKey.self] }
        set { self[PickOpenKey.self] = newValue }
    }
}

/// A button (drawn by `label`) that opens the list with search, telling the page around it that it is open.
struct PickOpener<Label: View>: View {
    /// Made only when the list opens.
    private let items: () -> [PickItem<String>]
    private let chosen: Set<String>
    private let several: Bool
    private let key: String
    private let pick: (String) -> Void
    private let label: Label
    @State private var open = false
    @State private var flag = UUID().uuidString
    @Environment(\.partTint) private var tint
    @Environment(\.pickOpen) private var pickOpen

    init(items: @autoclosure @escaping () -> [PickItem<String>], chosen: Set<String> = [], several: Bool = false, key: String,
         pick: @escaping (String) -> Void, @ViewBuilder label: () -> Label) {
        self.items = items; self.chosen = chosen; self.several = several; self.key = key; self.pick = pick; self.label = label()
    }

    var body: some View {
        Button { open = true } label: { label }
            .accessibilityIdentifier(key)
            .searchPick(isPresented: $open, items: items(), chosen: chosen, several: several, tint: tint.color, key: key, pick: pick)
            .onChange(of: open) { _, o in tell(o) }
            .onDisappear { tell(false) }   // always: the button can go in the same update as the pick
    }

    private func tell(_ now: Bool) {
        if now { pickOpen?.wrappedValue.insert(flag) } else { pickOpen?.wrappedValue.remove(flag) }
    }
}
