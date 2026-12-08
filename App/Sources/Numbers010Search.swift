import SwiftUI
import DiveCore

// 0.10, numbers lane: one search box for everything, on the Board (⌘F on the Mac focuses it).
// The words are looked for in a plain-text index made once per change of the data (in Core, tested with 3 000 dives).

struct Numbers010SearchBox: View {
    @Binding var query: String
    @EnvironmentObject var store: Store
    @FocusState private var focused: Bool
    @State private var index: SearchIndex?
    @State private var builtFor = Date.distantPast
    @State private var groups: [SearchGroup] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                IconBadge(symbol: "magnifyingglass", tint: .sky, size: 34)
                TextField("Search dives, places, people, sea life …", text: $query)
                    .textFieldStyle(.plain).autocorrectionDisabled().focused($focused)
                    .accessibilityIdentifier("search.field")
                if !query.isEmpty {
                    Button { query = "" } label: { Image(systemName: "xmark.circle.fill").font(.title3).frame(width: 44, height: 36) }
                        .buttonStyle(.plain).foregroundStyle(Tint.coral.color).accessibilityLabel("Clear the search")
                }
            }
            .padding(.horizontal, 4).frame(minHeight: 40).background(Look.field, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Tint.sky.color.opacity(0.7), lineWidth: 1.5))
            .background { Button("") { focused = true }.keyboardShortcut("f", modifiers: .command).opacity(0).frame(width: 0, height: 0).accessibilityHidden(true) }
            if !query.trimmingCharacters(in: .whitespaces).isEmpty { results }
        }
        .task(id: Trigger(query: query, saved: store.data.savedAt)) {
            guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { groups = []; return }
            if index == nil || builtFor != store.data.savedAt {
                let d = store.data
                index = await Task.detached(priority: .userInitiated) { SearchIndex(d) }.value
                builtFor = d.savedAt
            }
            groups = index?.search(query) ?? []
        }
    }
    private struct Trigger: Equatable { var query: String; var saved: Date }

    @ViewBuilder private var results: some View {
        if groups.isEmpty && index != nil {
            Text("Nothing found. Try fewer or other words.").font(.subheadline).foregroundStyle(Look.quiet)
        }
        ForEach(groups, id: \.kind) { g in
            let look = Self.look(g.kind)
            Card {
                HStack(spacing: 6) {
                    Heading(g.kind.title, symbol: look.symbol)
                    Spacer(minLength: 4)
                    Text(verbatim: Num.grouped(g.total)).font(.footnote.weight(.bold)).foregroundStyle(look.tint.color)
                }
                ForEach(g.hits) { h in
                    NavigationLink(value: Self.route(h)) {
                        HStack(spacing: 8) {
                            Text(verbatim: h.title).font(.subheadline.weight(.semibold)).foregroundStyle(Look.text).lineLimit(2)
                            if !h.subtitle.isEmpty { Text(verbatim: h.subtitle).font(.footnote).foregroundStyle(Look.quiet).lineLimit(1) }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(look.tint.color)
                        }
                        .frame(minHeight: 40).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(h.title)\(h.subtitle.isEmpty ? "" : ", \(h.subtitle)"). Opens it.")
                    .accessibilityIdentifier("search.hit.\(h.kind.rawValue).\(h.recordID)")
                }
                if g.total > g.hits.count { Text("and \(Num.grouped(g.total - g.hits.count)) more — use more words to narrow it").font(.footnote).foregroundStyle(Look.quiet) }
            }
            .part(look.tint)
            .accessibilityIdentifier("search.group.\(g.kind.rawValue)")
        }
    }

    static func look(_ k: SearchKind) -> (symbol: String, tint: Tint) {
        switch k {
        case .dive: (Part.scuba.symbol, Part.scuba.tint); case .site: (Part.sites.symbol, Part.sites.tint)
        case .person: (Part.people.symbol, Part.people.tint); case .life: (Part.life.symbol, Part.life.tint)
        case .trip: (Part.trips.symbol, Part.trips.tint); case .highlight: (Part.highlights.symbol, Part.highlights.tint)
        case .certificate: (Part.certificates.symbol, Part.certificates.tint); case .gear: (Part.equipment.symbol, Part.equipment.tint)
        }
    }
    static func route(_ h: SearchHit) -> Route {
        switch h.kind {
        case .dive: .dive(h.recordID); case .site: .site(h.recordID); case .person: .contact(h.recordID); case .life: .part(.life)
        case .trip: .trip(h.recordID); case .highlight: .highlight(h.recordID); case .certificate: .certificate(h.recordID); case .gear: .gear(h.recordID)
        }
    }
}
