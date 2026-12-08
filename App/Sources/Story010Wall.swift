import SwiftUI
import DiveCore

// Item 17 (photo wall of a site or a trip) and item 21 (a site's position from a photo's GPS).

/// Every photo of the dives of a site or a trip, and the place's own files — never videos. Tap one to see it big.
/// The grid is lazy, so a place with hundreds of photos stays fast.
struct Story010PhotoWall: View {
    @EnvironmentObject var store: Store
    let dives: [Dive]
    let own: [String]
    let identifier: String
    @State private var viewing: ViewedFile?

    var body: some View {
        let ids = Story010.wallIDs(dives: dives, own: own, in: store.data)
        if !ids.isEmpty {
            Card {
                Heading("Photo wall · \(Num.count(ids.count, "photo", "photos"))", symbol: "square.grid.3x3.fill")
                Text("Tap a photo to see it big.").font(.footnote).foregroundStyle(Look.quiet)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 4)], spacing: 4) {
                    ForEach(ids, id: \.self) { id in
                        Button { viewing = ViewedFile(id: id) } label: { FileThumb(id: id, side: 84) }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Photo. Opens it big.")
                    }
                }
            }
            .accessibilityIdentifier(identifier)
            .sheet(item: $viewing) { FileViewer(id: $0.id) }
        }
    }
}

/// "Take the position from a photo": lists the photos of dives at this site that still carry their GPS; picking one
/// sets the latitude and longitude, and Undo puts the old position back. `apply` does the setting (the page saves
/// it; the editor changes its draft).
struct Story010PositionButton: View {
    @EnvironmentObject var store: Store
    let siteID: String
    /// What the site has now, so Undo can bring it back.
    let latitude: Double?
    let longitude: Double?
    let apply: (Double?, Double?) -> Void
    @State private var listing = false
    @State private var previous: (Double?, Double?)?

    var body: some View {
        HStack(spacing: 8) {
            Button { listing = true } label: { Label("Take the position from a photo", systemImage: "location.viewfinder") }
                .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("site.positionFromPhoto")
            if let previous {
                Button { apply(previous.0, previous.1); self.previous = nil } label: { Label("Undo", systemImage: "arrow.uturn.backward") }
                    .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("site.positionFromPhoto.undo")
            }
        }
        .sheet(isPresented: $listing) {
            Story010PositionSheet(siteID: siteID) { lat, lon in
                previous = (latitude, longitude)
                apply((lat * 100_000).rounded() / 100_000, (lon * 100_000).rounded() / 100_000)
                store.showToast("Position taken from a photo. Undo is next to the button.")
            }
        }
    }
}

private struct Story010GPSPhoto: Identifiable { let id: String; let lat: Double; let lon: Double }

private struct Story010PositionSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let siteID: String
    let onPick: (Double, Double) -> Void
    @State private var found: [Story010GPSPhoto] = []
    @State private var looking = true

    var body: some View {
        NavigationStack {
            Group {
                if looking { ProgressView("Reading the positions of the photos …") }
                else if found.isEmpty {
                    Page { EmptyInvite(symbol: "location.slash", title: "No photo of a dive here carries a position. Photos added with Files, or with \"Photos from this day\" on a dive, keep theirs.") }.part(.sky)
                } else {
                    Page {
                        Card {
                            Heading("Photos with a position", symbol: "location.viewfinder")
                            Text("Tap the photo that was taken at this dive site.").font(.footnote).foregroundStyle(Look.quiet)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 6)], spacing: 6) {
                                ForEach(found) { p in
                                    Button { onPick(p.lat, p.lon); dismiss() } label: {
                                        VStack(spacing: 2) {
                                            FileThumb(id: p.id, side: 120)
                                            Text(verbatim: String(format: "%.4f, %.4f", p.lat, p.lon)).font(.caption).foregroundStyle(Look.quiet)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("Photo taken at \(String(format: "%.4f, %.4f", p.lat, p.lon)). Use this position.")
                                }
                            }
                        }
                    }.part(.sky)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Look.bg)
            .foregroundStyle(Look.text)
            .navigationTitle("Position from a photo")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .task { await scan() }
        }
        .preferredColorScheme(.dark)
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 440)
        #endif
    }

    /// Reads the tags of the stored files (never changes them). Files still coming from iCloud are skipped.
    private func scan() async {
        let site = store.data.site(siteID)
        let ids = Array(Story010.wallIDs(dives: StoryRules.dives(atSite: siteID, in: store.data), own: site?.fileIDs ?? [], in: store.data).prefix(400))
        var jobs: [(String, URL)] = []
        for id in ids {
            guard let ref = store.data.file(id), !store.files.isWaitingForCloud(ref.fileName) else { continue }
            jobs.append((id, store.files.url(ref.fileName)))
        }
        let work = jobs
        let out: [Story010GPSPhoto] = await Task.detached(priority: .utility) {
            work.compactMap { id, url in Story010.coordinate(url: url).map { Story010GPSPhoto(id: id, lat: $0.lat, lon: $0.lon) } }
        }.value
        found = out
        looking = false
    }
}
