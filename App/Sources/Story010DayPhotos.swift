import SwiftUI
import DiveCore
#if canImport(Photos)
import Photos
#endif

/// Item 16: on the dive page, the photos taken on the day of the dive, one tap to add. Photos is asked only when
/// "Look for photos from this day" is tapped; when the app may already look, the line shows at once. Nothing is
/// copied until "Add". Where a photo came from is kept in `FileRef.name` ("photos:<library id>"), so it is never offered twice.
struct Story010DayPhotosCard: View {
    @EnvironmentObject var store: Store
    let diveID: String

    #if canImport(Photos)
    private enum Phase { case checking, canAsk, loading, ready, hidden }
    @State private var phase = Phase.checking
    @State private var assets: [PHAsset] = []
    @State private var progress = ""
    @State private var busy = false

    var body: some View {
        if let dive = store.data.dive(diveID), Day.isExact(dive.day) {
            Group {
                switch phase {
                case .hidden: EmptyView()
                default: card(dive)
                }
            }
            .task(id: dive.day) { await start() }
        }
    }

    private func candidates(_ dive: Dive) -> (assets: [PHAsset], narrowed: Bool) {
        let done = Story010.addedLibraryIDs(of: dive, in: store.data)
        let fresh = assets.filter { !done.contains($0.localIdentifier) }
        let near = Story010.nearTime(fresh.map { ($0.localIdentifier, $0.creationDate ?? .distantPast) }, day: dive.day, timeIn: dive.timeIn)
        let order = Dictionary(uniqueKeysWithValues: near.ids.enumerated().map { ($1, $0) })
        return (fresh.filter { order[$0.localIdentifier] != nil }.sorted { order[$0.localIdentifier]! < order[$1.localIdentifier]! }, near.narrowed)
    }

    @ViewBuilder private func card(_ dive: Dive) -> some View {
        let c = candidates(dive)
        if phase == .ready && c.assets.isEmpty {
            EmptyView()
        } else {
            Card {
                Heading("Photos from this day", symbol: "photo.badge.plus")
                switch phase {
                case .canAsk:
                    Text("The app looks at your photos only when you ask.").font(.footnote).foregroundStyle(Look.quiet)
                    Button { Task { await ask() } } label: { Label("Look for photos from this day", systemImage: "magnifyingglass") }
                        .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("dive.dayPhotos.look")
                case .checking, .loading:
                    ProgressView("Looking at the photos of this day …").font(.footnote)
                default:
                    Text(verbatim: "Photos from this day: \(c.assets.count) in your library" + (c.narrowed ? " near the dive time" : ""))
                        .font(.subheadline.weight(.semibold))
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(alignment: .top, spacing: 8) {
                            ForEach(c.assets, id: \.localIdentifier) { a in
                                VStack(spacing: 4) {
                                    Story010AssetThumb(asset: a).frame(width: 72, height: 72)
                                    Button("Add") { add([a], to: dive) }.buttonStyle(SmallButtonStyle()).disabled(busy)
                                        .accessibilityLabel("Add this photo to the dive")
                                }
                            }
                        }
                    }
                    HStack(spacing: 8) {
                        Button { add(c.assets, to: dive) } label: { Label("Add all \(c.assets.count)", systemImage: "plus.circle.fill") }
                            .buttonStyle(SmallButtonStyle()).disabled(busy).accessibilityIdentifier("dive.dayPhotos.addAll")
                        if !progress.isEmpty { Text(verbatim: progress).font(.footnote).foregroundStyle(Look.quiet) }
                    }
                }
            }
            .accessibilityIdentifier("dive.dayPhotos")
        }
    }

    private func start() async {
        switch PHPhotoLibrary.authorizationStatus(for: .readWrite) {
        case .authorized, .limited: await load()
        case .notDetermined: phase = .canAsk
        default: phase = .hidden   // refused: the editor's "Photos from this day" explains how to allow it
        }
    }

    private func ask() async {
        phase = .loading
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        if status == .authorized || status == .limited { await load() } else {
            phase = .hidden
            store.showToast("The app may not look at your photos. You can allow it in Settings, under Privacy and Photos.")
        }
    }

    private func load() async {
        guard let day = store.data.dive(diveID)?.day, let b = Day.localBounds(day) else { phase = .hidden; return }
        let opts = PHFetchOptions()
        opts.predicate = NSPredicate(format: "creationDate >= %@ AND creationDate < %@ AND mediaType == %d", b.start as NSDate, b.end as NSDate, PHAssetMediaType.image.rawValue)
        opts.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
        opts.fetchLimit = 300
        var list: [PHAsset] = []
        PHAsset.fetchAssets(with: opts).enumerateObjects { a, _, _ in list.append(a) }
        assets = list
        phase = .ready
    }

    /// Kept like the Photos button does it (a JPEG, upright), plus the place the photo was taken, so the site can
    /// later take its position from it. The dive is read again at the end, so nothing typed meanwhile is lost.
    private func add(_ picked: [PHAsset], to dive: Dive) {
        guard !picked.isEmpty, !busy else { return }
        busy = true
        let day = dive.day
        Task { @MainActor in
            var added: [String] = []
            for (i, a) in picked.enumerated() {
                if picked.count > 1 { progress = "Adding \(i + 1) of \(picked.count) …" }
                guard let raw = await Story010AssetThumb.fullData(a), var jpg = Pictures.jpeg(from: raw) else { continue }
                if let loc = a.location { jpg = Story010.addingGPS(to: jpg, latitude: loc.coordinate.latitude, longitude: loc.coordinate.longitude) }
                if let id = store.addFile(jpg, ext: "jpg", kind: "photo", name: Story010.libraryName(a.localIdentifier), day: day) { added.append(id) }
            }
            progress = ""
            busy = false
            guard !added.isEmpty, var d = store.data.dive(diveID) else {
                store.showToast("The photos could not be added. They may still be on their way from iCloud Photos; try again in a moment.")
                return
            }
            d.photoFileIDs += added
            store.put(d, in: \.dives, action: "photos added")
            store.showToast(Num.count(added.count, "photo", "photos") + " added to this dive.")
        }
    }
    #else
    var body: some View { EmptyView() }
    #endif
}

#if canImport(Photos)
/// One small picture of a photo in the library.
struct Story010AssetThumb: View {
    let asset: PHAsset
    @State private var image: CGImage?
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8).fill(Look.field)
            if let image { Image(decorative: image, scale: 1).resizable().scaledToFill() }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .task(id: asset.localIdentifier) { image = await Story010AssetThumb.small(asset) }
        .accessibilityLabel("Photo from this day")
    }

    static func small(_ a: PHAsset) async -> CGImage? {
        await withCheckedContinuation { cont in
            let o = PHImageRequestOptions()
            o.isNetworkAccessAllowed = true
            o.deliveryMode = .highQualityFormat
            o.resizeMode = .fast
            var done = false
            PHImageManager.default().requestImage(for: a, targetSize: CGSize(width: 220, height: 220), contentMode: .aspectFill, options: o) { img, _ in
                guard !done else { return }
                done = true
                cont.resume(returning: img.flatMap { Pictures.cg($0) })
            }
        }
    }

    static func fullData(_ a: PHAsset) async -> Data? {
        await withCheckedContinuation { cont in
            let o = PHImageRequestOptions()
            o.isNetworkAccessAllowed = true
            o.deliveryMode = .highQualityFormat
            PHImageManager.default().requestImageDataAndOrientation(for: a, options: o) { data, _, _, _ in cont.resume(returning: data) }
        }
    }
}
#endif
