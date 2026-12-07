import SwiftUI
import MapKit
import CoreLocation
import DiveCore

// The "story" lane: Highlights, Dive sites, People, Trips, Sea life.
// The screens live in Story*.swift; this file holds the small pieces they share.

/// A picture of one file, as wide as the page: a cover photo, a map. Shows a symbol while the file is on its way from iCloud.
struct StoryPicture: View {
    @EnvironmentObject var store: Store
    let id: String
    var height: CGFloat = 180
    /// true = the whole picture is shown (a map to read); false = it fills the frame (a cover).
    var fit = false
    @State private var image: CGImage?
    var body: some View {
        ZStack {
            Look.field
            if let image {
                if fit { Image(decorative: image, scale: 1).resizable().scaledToFit() }
                else { Image(decorative: image, scale: 1).resizable().scaledToFill() }
            } else {
                IconBadge(symbol: "photo.fill", tint: .magenta, size: 44)
            }
        }
        .frame(maxWidth: .infinity).frame(height: height)
        .clipped()
        .task(id: id) { await load() }
        .accessibilityLabel(store.data.file(id)?.caption.isEmpty == false ? store.data.file(id)!.caption : "Picture")
    }
    private func load() async {
        guard let ref = store.data.file(id) else { return }
        let url = store.files.url(ref.fileName), ext = ref.ext
        if store.files.isWaitingForCloud(ref.fileName) { try? FileManager.default.startDownloadingUbiquitousItem(at: url) }
        image = await Task.detached(priority: .utility) { Pictures.thumbnail(url: url, ext: ext, side: 600) }.value
    }
}

/// One dive as a row that opens the dive: its day, place, depth and time. The water is the dot.
struct StoryDiveRow: View {
    @EnvironmentObject var store: Store
    let dive: Dive
    var body: some View {
        let place = store.data.placeName(dive)
        let part = store.me.flatMap { store.data.part(dive, $0.id) } ?? dive.parts.first
        let depth = (part?.maxDepth ?? 0) > 0 ? Num.text(part?.maxDepth ?? 0) + " m" : ""
        let time = (part?.minutes ?? 0) > 0 ? Num.minutes(part?.minutes ?? 0) : ""
        let facts = [place, depth, time].filter { !$0.isEmpty }
        NavigationLink(value: Route.dive(dive.id)) {
            HStack(spacing: 8) {
                IconBadge(symbol: Water.of(dive.water)?.symbol ?? "water.waves", tint: .royal, size: 36)
                    .overlay(alignment: .bottomTrailing) { WaterDot(water: dive.water, size: 12).overlay(Circle().stroke(Look.card, lineWidth: 2)) }
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: dive.day.isEmpty ? "Day not said" : Day.shown(dive.day)).font(.subheadline.weight(.semibold))
                    if !facts.isEmpty { Text(verbatim: facts.joined(separator: " · ")).font(.footnote).foregroundStyle(Look.quiet) }
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(Tint.royal.color)
            }
            .frame(minHeight: 40).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Dive of \(dive.day.isEmpty ? "a day not said" : Day.shown(dive.day)), \(facts.joined(separator: ", "))")
    }
}

/// A card with a heading and a list of dives (a long list stays fast: it is built as it scrolls).
struct StoryDiveList: View {
    let title: String
    let symbol: String
    let dives: [Dive]
    var identifier = ""
    var body: some View {
        Card {
            Heading(title, symbol: symbol)
            LazyVStack(alignment: .leading, spacing: 2) {
                ForEach(dives) { d in StoryDiveRow(dive: d) }
            }
        }
        .accessibilityIdentifier(identifier)
    }
}

/// A row that opens a record: a title, a quiet line, with a figure beside the title when there is one.
struct StoryLinkRow: View {
    let route: Route
    let title: String
    var figure = ""
    var line = ""
    var symbol = "chevron.right.circle.fill"
    var tint: Tint = .periwinkle
    var body: some View {
        NavigationLink(value: route) {
            HStack(spacing: 8) {
                IconBadge(symbol: symbol, tint: tint, size: 36)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(verbatim: title).font(.body.weight(.semibold))
                        if !figure.isEmpty { Text(verbatim: figure).font(.subheadline.weight(.semibold)).foregroundStyle(tint.color) }
                    }
                    if !line.isEmpty { Text(verbatim: line).font(.footnote).foregroundStyle(Look.quiet) }
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(tint.color)
            }
            .frame(minHeight: 40).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Picking from a long list

struct StoryPickItem: Identifiable, Equatable {
    let id: String
    let title: String
    var subtitle = ""
}

/// A searchable list to tick things from (the dives of a project, the places of a story). Done closes it.
struct StoryPickSheet: View {
    let title: String
    let items: [StoryPickItem]
    @Binding var selected: [String]
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    var body: some View {
        let q = search.trimmingCharacters(in: .whitespaces).lowercased()
        let shown = q.isEmpty ? items : items.filter { $0.title.lowercased().contains(q) || $0.subtitle.lowercased().contains(q) }
        let picked = Set(selected)
        NavigationStack {
            VStack(spacing: 4) {
                TextField("Search", text: $search)
                    .textFieldStyle(.plain).padding(.horizontal, 8).frame(minHeight: 36)
                    .background(Look.field, in: RoundedRectangle(cornerRadius: 8))
                    .padding(.horizontal, 8).padding(.top, 4)
                    .accessibilityIdentifier("story.pick.search")
                Text("\(selected.count) picked").font(.footnote.weight(.semibold)).foregroundStyle(Tint.marigold.color)
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(shown) { item in
                            Button {
                                if let i = selected.firstIndex(of: item.id) { selected.remove(at: i) } else { selected.append(item.id) }
                            } label: {
                                HStack(spacing: 8) {
                                    IconBadge(symbol: picked.contains(item.id) ? "checkmark" : "plus", tint: picked.contains(item.id) ? .marigold : .periwinkle, size: 34)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(verbatim: item.title).font(.subheadline.weight(.semibold))
                                        if !item.subtitle.isEmpty { Text(verbatim: item.subtitle).font(.footnote).foregroundStyle(Look.quiet) }
                                    }
                                    Spacer(minLength: 0)
                                }
                                .frame(minHeight: 40).padding(.horizontal, 8).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(picked.contains(item.id) ? .isSelected : [])
                        }
                    }
                }
            }
            .background(Look.bg).foregroundStyle(Look.text)
            .navigationTitle(title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.accessibilityIdentifier("story.pick.done") } }
        }
        .preferredColorScheme(.dark)
        #if os(macOS)
        .frame(minWidth: 480, minHeight: 520)
        #endif
    }
}

/// The dives of the logbook as list items, newest first: "14 Aug 2026 · Coral wall", "Dive 2380 · 22 m".
@MainActor func storyDiveItems(_ store: Store) -> [StoryPickItem] {
    let me = store.me?.id ?? ""
    return store.data.divesNewestFirst.map { d in
        let p = store.data.part(d, me) ?? d.parts.first
        let number = (p?.number ?? "").isEmpty ? "" : "Dive \(p?.number ?? "")"
        let depth = (p?.maxDepth ?? 0) > 0 ? Num.text(p?.maxDepth ?? 0) + " m" : ""
        let title = [d.day.isEmpty ? "Day not said" : Day.shown(d.day), store.data.placeName(d)].filter { !$0.isEmpty }.joined(separator: " · ")
        return StoryPickItem(id: d.id, title: title, subtitle: [number, depth].filter { !$0.isEmpty }.joined(separator: " · "))
    }
}

// MARK: - Asking for the place (only when the button is tapped)

final class StoryLocator: NSObject, ObservableObject, CLLocationManagerDelegate {
    struct Fix: Equatable { var lat: Double; var lon: Double; var stamp = UUID() }
    @Published var fix: Fix?
    @Published var message = ""
    private let manager = CLLocationManager()
    private static let off = "Your place is switched off for this app. Type the coordinates or tap the map instead."
    func ask() {
        manager.delegate = self
        message = "Looking for your place …"
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .denied, .restricted: message = StoryLocator.off
        default: manager.requestLocation()
        }
    }
    func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        switch m.authorizationStatus {
        case .denied, .restricted: message = StoryLocator.off
        case .notDetermined: break
        default: if !message.isEmpty { m.requestLocation() }
        }
    }
    func locationManager(_ m: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let c = locations.last?.coordinate else { return }
        fix = Fix(lat: c.latitude, lon: c.longitude)
        message = "The pin is at your place now."
    }
    func locationManager(_ m: CLLocationManager, didFailWithError error: Error) { message = "Your place could not be found. Tap the map instead." }
}

/// A typed pair of coordinates as a map coordinate (nil when one is missing or out of range).
func storyCoordinate(_ lat: Double?, _ lon: Double?) -> CLLocationCoordinate2D? {
    guard let lat, let lon, abs(lat) <= 90, abs(lon) <= 180 else { return nil }
    return CLLocationCoordinate2D(latitude: lat, longitude: lon)
}

/// A strip bound to ONE file id (a cover photo, a person's photo): adding a second replaces the first.
func storySingle(_ id: Binding<String>) -> Binding<[String]> {
    Binding(get: { id.wrappedValue.isEmpty ? [] : [id.wrappedValue] }, set: { id.wrappedValue = $0.last ?? "" })
}

/// A day or a span of days in words: "10 Aug 2026", "10 Aug 2026 to 20 Aug 2026", "" when none.
func storySpan(_ a: String, _ b: String) -> String {
    switch (a.isEmpty, b.isEmpty || b == a) {
    case (true, true): return ""
    case (true, false): return Day.shown(b)
    case (false, true): return Day.shown(a)
    default: return Day.shown(a) + " to " + Day.shown(b)
    }
}
