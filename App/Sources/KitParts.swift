import SwiftUI
import DiveCore

// Small pieces shared by the four screens of the kit lane (Equipment, Planning, Due soon, Medical).

/// The top of a part: its heading and its main button side by side (no empty row on the iPhone).
struct KitTop: View {
    let title: String, symbol: String, button: String, id: String
    let action: () -> Void
    var body: some View {
        HStack(spacing: 10) {
            Heading(title, symbol: symbol)
            Spacer(minLength: 4)
            Button(action: action) { Label(button, systemImage: "plus") }
                .buttonStyle(MainButtonStyle())
                .frame(maxWidth: 230)
                .accessibilityIdentifier(id)
        }
    }
}

/// The grip of a line that can be dragged to another place. Dropping on another line puts it there.
/// The words "Press and hold the grip, then drag" are said by the list that uses it.
private struct KitGrip: View {
    let id: String
    var body: some View {
        Image(systemName: "line.3.horizontal")
            .foregroundStyle(Look.quiet)
            .frame(width: 36, height: 44)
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
        VStack(alignment: .leading, spacing: 6) {
            ForEach($items) { $item in
                HStack(alignment: .top, spacing: 4) {
                    KitGrip(id: item.id)
                    row($item)
                    Button("Remove") { items.removeAll { $0.id == item.id } }
                        .buttonStyle(SmallButtonStyle())
                }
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
