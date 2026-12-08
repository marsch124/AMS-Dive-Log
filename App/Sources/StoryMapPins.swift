import SwiftUI
import DiveCore

/// A project's map with its dives on it: numbered pins (dives at the same spot share one), and below the map the
/// same numbers with their dives. A dive's pin is placed or moved by pressing "Place" or "Move", then tapping the map.
struct StoryMapCard: View {
    @EnvironmentObject var store: Store
    let map: FileRef
    let dives: [Dive]
    var onBig: () -> Void
    @State private var image: CGImage?
    /// The dive waiting for a tap on the map.
    @State private var placing: String?
    /// The pin tapped last: its dives stand out in the list.
    @State private var chosen: Int?
    /// The pin whose place name was tapped in the list: "Dives in this place" opens under it.
    @State private var placeOpen: Int?
    /// The photo shown for each dive in the pin panel (dive id → photo id), so the Mac arrows and a swipe agree.
    @State private var page: [String: String] = [:]

    /// How the map is shown (turned, cut, brighter, contrast): `pageLooks["1"]`. Pins stay stored as fractions of the
    /// original picture; here they are moved to where that spot lies on the picture as shown.
    private var look: PageLook { map.pageLook(1) }

    var body: some View {
        let pins = MapSpots.pins(dives)
        Card {
            Heading("Map to zoom into", symbol: "map")
            if let placing, let d = dives.first(where: { $0.id == placing }) { placingBar(d) }
            mapView(pins)
            if placing == nil, let c = chosen, let p = pins.first(where: { $0.number == c }) { peek(p) }
            if !map.caption.isEmpty { Text(verbatim: map.caption).font(.footnote).foregroundStyle(Look.quiet) }
            Label(placing == nil ? (pins.isEmpty ? "Tap the map to open it big, then pinch, drag or double-tap to zoom." : "Tap the map to open it big and zoom. Tap a numbered pin to see its dives and swipe through their photos. Tap a place name below for every dive there.")
                                 : "Tap the map where the dive was.",
                  systemImage: "hand.tap.fill").font(.footnote).foregroundStyle(Tint.marigold.color)
            if !dives.isEmpty { diveList(pins) }
        }
        .task(id: "\(map.id)|\(look.turn)|\(look.crop)") { await load() }
        // Pins number again when the project's dives change elsewhere: the open panel would show the wrong pin.
        .onChange(of: pins.map(\.diveIDs)) { chosen = nil; placeOpen = nil }
        .accessibilityIdentifier("highlight.map")
    }

    // MARK: The map

    private func mapView(_ pins: [MapSpots.Pin]) -> some View {
        ZStack {
            if let image {
                Image(decorative: image, scale: 1).resizable().scaledToFit()
                    .brightness(look.bright).contrast(look.contrast)
                    .overlay { GeometryReader { g in pinLayer(pins, size: g.size) } }
                    .frame(maxWidth: .infinity, maxHeight: 560)
            } else {
                Look.field.frame(height: 280).overlay { IconBadge(symbol: "map.fill", tint: .sky, size: 44) }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(placing == nil ? .clear : Tint.rose.color, lineWidth: 3))
    }

    private func pinLayer(_ pins: [MapSpots.Pin], size: CGSize) -> some View {
        ZStack(alignment: .topLeading) {
            // The map itself: opens big, or takes the new spot while a dive is being placed.
            Color.clear.contentShape(Rectangle())
                .gesture(SpatialTapGesture().onEnded { v in
                    // A dive that left the project while the bar was open is not placed.
                    if let id = placing, dives.contains(where: { $0.id == id }) {
                        let o = look.originalPoint(shownX: min(1, max(0, v.location.x / size.width)), shownY: min(1, max(0, v.location.y / size.height)))
                        put(id, x: o.x, y: o.y)
                    }
                    else { placing = nil; onBig() }
                })
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { if placing == nil { onBig() } }
                .accessibilityLabel(placing == nil ? "Map. Opens it big to zoom into." : "Map. Tap where the dive was.")
            ForEach(pins) { p in
                // A pin outside the cut is not on the picture as shown; it keeps its place in the list below.
                if let at = look.shownPoint(x: p.x, y: p.y) {
                Button { chosen = (chosen == p.number ? nil : p.number) } label: { PinMark(number: p.number, chosen: chosen == p.number) }
                    .buttonStyle(.plain)
                    .position(x: at.x * size.width, y: at.y * size.height)
                    .accessibilityLabel("Pin \(p.number)\(p.place.isEmpty ? "" : ", \(p.place)"), \(StoryRules.diveWord(p.diveIDs.count))")
                    .accessibilityIdentifier("highlight.pin.\(p.number)")
                    .allowsHitTesting(placing == nil)
                }
            }
        }
    }

    /// A tapped pin, right under the map: each of its dives with a small photo (its first picture), day and place.
    /// A tap on a dive opens it; Close (or the pin again) puts it away.
    private func peek(_ p: MapSpots.Pin) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                PinMark(number: p.number, chosen: true)
                Text(verbatim: p.place.isEmpty ? "Pin \(p.number)" : p.place).font(.subheadline.weight(.semibold))
                Text(verbatim: StoryRules.diveWord(p.diveIDs.count)).font(.footnote).foregroundStyle(Look.quiet)
                Spacer(minLength: 4)
                Button("Close") { chosen = nil }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("highlight.peek.close")
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(p.diveIDs, id: \.self) { id in if let d = store.data.dive(id) { peekDive(d) } }
                }
            }
        }
        .padding(6)
        .background(Tint.rose.color.opacity(0.16), in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("highlight.peek")
    }

    private func peekDive(_ d: Dive) -> some View {
        NavigationLink(value: Route.dive(d.id)) {
            VStack(alignment: .leading, spacing: 2) {
                let photos = MapSpots.peekPictures(d, in: store.data)
                if !photos.isEmpty {
                    PeekPhotos(ids: photos, diveID: d.id, current: Binding(get: { page[d.id] }, set: { page[d.id] = $0 }))
                } else {
                    // No photo: the water sign in its place, so every dive looks the same size.
                    RoundedRectangle(cornerRadius: 8).fill(Look.field).frame(width: 120, height: 120)
                        .overlay { IconBadge(symbol: Water.of(d.water)?.symbol ?? "water.waves", tint: .royal, size: 40) }
                }
                Text(verbatim: d.day.isEmpty ? "Day not said" : Day.shown(d.day)).font(.footnote.weight(.semibold)).lineLimit(1)
                let place = store.data.placeName(d)
                if !place.isEmpty { Text(verbatim: place).font(.caption).foregroundStyle(Look.quiet).lineLimit(1) }
            }
            .frame(width: 120, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        #if os(macOS)
        // A mouse cannot swipe: small arrows page through the photos, outside the link so a click on them does not open the dive.
        .overlay(alignment: .top) { macArrows(d) }
        #endif
        .accessibilityLabel("Dive of \(d.day.isEmpty ? "a day not said" : Day.shown(d.day)). Opens the dive.")
        .accessibilityIdentifier("highlight.peek.\(d.id)")
    }

    #if os(macOS)
    @ViewBuilder private func macArrows(_ d: Dive) -> some View {
        let ids = MapSpots.peekPictures(d, in: store.data)
        if ids.count > 1 {
            let i = ids.firstIndex(of: page[d.id] ?? "") ?? 0
            HStack {
                arrow("chevron.left", label: "Photo before", on: i > 0) { page[d.id] = ids[i - 1] }
                Spacer(minLength: 0)
                arrow("chevron.right", label: "Next photo", on: i < ids.count - 1) { page[d.id] = ids[i + 1] }
            }
            .padding(.horizontal, 3)
            .frame(width: 120, height: 120)
        }
    }
    private func arrow(_ symbol: String, label: String, on: Bool, go: @escaping () -> Void) -> some View {
        Button { withAnimation { go() } } label: {
            Image(sign: symbol).font(.caption.weight(.bold)).foregroundStyle(.white)
                .frame(width: 22, height: 22).background(.black.opacity(0.55), in: Circle())
        }
        .buttonStyle(.plain)
        .opacity(on ? 1 : 0).disabled(!on)
        .help(label).accessibilityLabel(label)
    }
    #endif

    private func placingBar(_ d: Dive) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "mappin.and.ellipse").font(.title3).foregroundStyle(Tint.rose.color)
            VStack(alignment: .leading, spacing: 1) {
                Text("Tap the map where this dive was").font(.subheadline.weight(.semibold))
                Text(verbatim: [Day.shown(d.day), store.data.placeName(d)].filter { !$0.isEmpty }.joined(separator: " · ")).font(.footnote).foregroundStyle(Look.quiet)
            }
            Spacer(minLength: 4)
            if MapSpots.spot(d) != nil {
                Button("Take off the map") { takeOff(d.id) }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("highlight.pin.takeOff")
            }
            Button("Cancel") { placing = nil }.buttonStyle(SmallButtonStyle()).keyboardShortcut(.cancelAction).accessibilityIdentifier("highlight.pin.cancel")
        }
        .padding(8)
        .background(Tint.rose.color.opacity(0.18), in: RoundedRectangle(cornerRadius: 8))
    }

    // MARK: The list under the map

    @ViewBuilder private func diveList(_ pins: [MapSpots.Pin]) -> some View {
        let byID = Dictionary(uniqueKeysWithValues: dives.map { ($0.id, $0) })
        let loose = dives.filter { MapSpots.spot($0) == nil }
        Heading("Dives on the map", symbol: "mappin.and.ellipse")
        ForEach(pins) { p in
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    PinMark(number: p.number, chosen: chosen == p.number)
                    if p.place.isEmpty {
                        Text(verbatim: "Pin \(p.number)").font(.subheadline.weight(.semibold))
                    } else {
                        // A named place: a tap shows every dive of the project there, also from other pins with that name.
                        Button { placeOpen = (placeOpen == p.number ? nil : p.number) } label: {
                            Label(p.place, systemImage: placeOpen == p.number ? "chevron.down.circle.fill" : "chevron.right.circle.fill")
                                .font(.subheadline.weight(.semibold)).foregroundStyle(Tint.rose.color)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Shows every dive in this place.")
                        .accessibilityIdentifier("highlight.place.\(p.number)")
                    }
                    Text(verbatim: StoryRules.diveWord(p.diveIDs.count)).font(.footnote).foregroundStyle(Look.quiet)
                }
                if placeOpen == p.number { placePanel(p, pins: pins) }
                ForEach(p.diveIDs, id: \.self) { id in if let d = byID[id] { row(d, word: "Move") } }
            }
            .padding(4)
            .background(chosen == p.number ? Tint.rose.color.opacity(0.16) : .clear, in: RoundedRectangle(cornerRadius: 8))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("highlight.pinGroup.\(p.number)")
        }
        if !loose.isEmpty {
            Text("Not on the map yet").font(.subheadline.weight(.semibold)).foregroundStyle(Look.quiet).padding(.top, 4)
            ForEach(loose) { d in row(d, word: "Place") }
        }
    }

    /// "Dives in this place": every dive of this project written at the pin's place name, oldest first; each opens the dive.
    private func placePanel(_ p: MapSpots.Pin, pins: [MapSpots.Pin]) -> some View {
        let here = MapSpots.divesAt(place: p.place, in: dives)
        let pinCount = pins.filter { MapSpots.nameKey($0.place) == MapSpots.nameKey(p.place) }.count
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Image(systemName: "mappin.and.ellipse").foregroundStyle(Tint.rose.color)
                Text(verbatim: "Dives in \(p.place)").font(.subheadline.weight(.semibold))
                Text(verbatim: StoryRules.diveWord(here.count) + (pinCount > 1 ? " · \(pinCount) pins" : "")).font(.footnote).foregroundStyle(Look.quiet)
                Spacer(minLength: 4)
                Button("Close") { placeOpen = nil }.buttonStyle(SmallButtonStyle()).accessibilityIdentifier("highlight.place.close")
            }
            ForEach(here) { d in StoryDiveRow(dive: d) }
        }
        .padding(6)
        .background(Tint.rose.color.opacity(0.16), in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("highlight.placePanel")
    }

    private func row(_ d: Dive, word: String) -> some View {
        HStack(spacing: 6) {
            StoryDiveRow(dive: d)
            Button { placing = d.id; chosen = nil } label: { Label(word, systemImage: "mappin") }
                .buttonStyle(SmallButtonStyle()).fixedSize()
                .accessibilityIdentifier("highlight.pin.\(word.lowercased()).\(d.id)")
        }
    }

    // MARK: Saving

    private func put(_ id: String, x: Double, y: Double) {
        guard var d = store.data.dive(id) else { placing = nil; return }
        // A small nudge keeps the name written on the map there; a pin moved somewhere else loses it.
        MapSpots.set(&d, x: x, y: y, place: MapSpots.keepsPlace(d, x: x, y: y) ? d.details[MapSpots.placeKey] : nil)
        store.put(d, in: \.dives, action: "placed on the map")
        placing = nil
        chosen = MapSpots.pins(dives.map { $0.id == id ? d : $0 }).first { $0.diveIDs.contains(id) }?.number
    }

    private func takeOff(_ id: String) {
        guard var d = store.data.dive(id) else { placing = nil; return }
        MapSpots.clear(&d)
        store.put(d, in: \.dives, action: "taken off the map")
        placing = nil
        chosen = nil   // the pins number again without it
    }

    private func load() async {
        let url = store.files.url(map.fileName), ext = map.ext
        if store.files.isWaitingForCloud(map.fileName) { try? FileManager.default.startDownloadingUbiquitousItem(at: url) }
        // About 2,700 px (the thumbnail side is in points, times 3): the names on the map stay readable, the memory light.
        let turn = look.turn, crop = look.crop
        if turn != 0 || !crop.isEmpty {
            image = await Task.detached(priority: .utility) { BookPages.render(url: url, page: 1, turn: turn, crop: crop, longSide: 2700) }.value
            return
        }
        image = await Task.detached(priority: .utility) { Pictures.thumbnail(url: url, ext: ext, side: 900) }.value
    }
}

/// A dive's photos in the tapped-pin panel: swipe to page through them; "2 of 3" shows where you are.
/// A tap (not a swipe) still opens the dive, through the link around it.
struct PeekPhotos: View {
    let ids: [String]
    let diveID: String
    @Binding var current: String?

    var body: some View {
        let index = ids.firstIndex(of: current ?? "") ?? 0
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 0) {
                ForEach(ids, id: \.self) { id in FileThumb(id: id, side: 120) }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $current)
        // A photo taken away while the panel is open: start again at the first, so the count and the picture agree.
        .onChange(of: ids) { current = ids.first }
        .scrollDisabled(ids.count < 2)
        .frame(width: 120, height: 120)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(alignment: .bottomTrailing) {
            let count = MapSpots.photoCount(index, of: ids.count)
            if !count.isEmpty {
                Text(verbatim: count).font(.caption2.weight(.semibold)).foregroundStyle(.white)
                    .padding(.horizontal, 5).padding(.vertical, 1)
                    .background(.black.opacity(0.55), in: Capsule())
                    .padding(4)
                    .accessibilityIdentifier("highlight.peek.count.\(diveID)")
            }
        }
        .accessibilityValue(MapSpots.photoCount(index, of: ids.count))
    }
}

/// A numbered pin: rose with a dark number; the chosen one is larger with a yellow ring.
struct PinMark: View {
    let number: Int
    var chosen = false
    var body: some View {
        Text(verbatim: "\(number)")
            .font(.caption.weight(.bold)).foregroundStyle(Tint.rose.ink)
            .frame(width: chosen ? 30 : 24, height: chosen ? 30 : 24)
            .background(Tint.rose.color, in: Circle())
            .overlay(Circle().strokeBorder(chosen ? Tint.marigold.color : .white, lineWidth: chosen ? 3 : 2))
            .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
    }
}
