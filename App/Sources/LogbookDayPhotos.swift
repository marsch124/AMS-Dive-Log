import SwiftUI
import DiveCore
#if canImport(Photos)
import Photos
#endif

/// "Photos from this day": asked for only when tapped. The photos taken on the day of the dive are shown and the
/// person picks which to keep with the dive. Nothing is copied before he presses Keep.
struct LogbookDayPhotos: View {
    let day: String
    let onKeep: ([Data]) -> Void
    @Environment(\.dismiss) private var dismiss

    #if canImport(Photos)
    private enum Phase { case asking, refused, noDay, ready }
    @State private var phase = Phase.asking
    @State private var assets: [PHAsset] = []
    @State private var chosen: Set<String> = []
    @State private var keeping = false
    #endif

    var body: some View {
        NavigationStack {
            Group {
                #if canImport(Photos)
                switch phase {
                case .asking: ProgressView("Looking at the photos of this day …")
                case .refused: message("The app may not look at your photos. You can allow it in Settings, under Privacy and Photos. You can also add photos with the Photos button on the dive.", symbol: "hand.raised.fill", tint: .orange)
                case .noDay: message("Pick the exact day of the dive first, then ask again.", symbol: "calendar", tint: .coral)
                case .ready:
                    if assets.isEmpty { message("No photos were taken on \(Day.shown(day)).", symbol: "photo.on.rectangle", tint: .magenta) } else { grid }
                }
                #else
                message("Photos from this day are not available here. Add photos with the Photos button on the dive.", symbol: "photo.on.rectangle", tint: .magenta)
                #endif
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Look.bg)
            .foregroundStyle(Look.text)
            .navigationTitle("Photos from \(Day.shown(day))")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                #if canImport(Photos)
                ToolbarItem(placement: .confirmationAction) {
                    Button(chosen.isEmpty ? "Keep" : "Keep \(chosen.count)") { keep() }.disabled(chosen.isEmpty || keeping).accessibilityIdentifier("dayphotos.keep")
                }
                #endif
            }
            #if canImport(Photos)
            .task { await load() }
            #endif
        }
        .preferredColorScheme(.dark)
        #if os(macOS)
        .frame(minWidth: 560, minHeight: 480)
        #endif
    }

    private func message(_ text: String, symbol: String, tint: Tint) -> some View {
        Page { EmptyInvite(symbol: symbol, title: text) }.part(tint)
    }

    #if canImport(Photos)
    private var grid: some View {
        Page {
            Card {
                Heading("Photos from this day", symbol: "photo.on.rectangle")
                Text("Tap the photos you want to keep with this dive.").font(.footnote).foregroundStyle(Look.quiet)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 4)], spacing: 4) {
                    ForEach(assets, id: \.localIdentifier) { a in
                        let on = chosen.contains(a.localIdentifier)
                        Button { if on { chosen.remove(a.localIdentifier) } else { chosen.insert(a.localIdentifier) } } label: {
                            AssetThumb(asset: a)
                                .overlay(alignment: .topTrailing) {
                                    Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.title3).padding(4)
                                        .foregroundStyle(on ? Tint.lime.color : Color.white).shadow(radius: 2)
                                }
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(on ? Tint.lime.color : Color.clear, lineWidth: 3))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(on ? "Photo, chosen" : "Photo")
                    }
                }
            }
        }
        .part(.magenta)
    }

    private func load() async {
        guard Day.isExact(day), let bounds = Day.localBounds(day) else { phase = .noDay; return }
        let (start, end) = (bounds.start, bounds.end)
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        guard status == .authorized || status == .limited else { phase = .refused; return }
        let opts = PHFetchOptions()
        opts.predicate = NSPredicate(format: "creationDate >= %@ AND creationDate < %@ AND mediaType == %d", start as NSDate, end as NSDate, PHAssetMediaType.image.rawValue)
        opts.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
        opts.fetchLimit = 120
        let found = PHAsset.fetchAssets(with: opts)
        var list: [PHAsset] = []
        found.enumerateObjects { a, _, _ in list.append(a) }
        assets = list
        phase = .ready
    }

    private func keep() {
        keeping = true
        let picked = assets.filter { chosen.contains($0.localIdentifier) }
        Task {
            var out: [Data] = []
            for a in picked {
                if let d = await AssetThumb.fullData(a), let jpg = Pictures.jpeg(from: d) { out.append(jpg) }
            }
            onKeep(out)
            dismiss()
        }
    }
    #endif
}

#if canImport(Photos)
/// One small picture of a photo in the library.
private struct AssetThumb: View {
    let asset: PHAsset
    @State private var image: CGImage?
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8).fill(Look.field)
            if let image { Image(decorative: image, scale: 1).resizable().scaledToFill() }
        }
        .frame(minWidth: 96, minHeight: 96)
        .aspectRatio(1, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .task(id: asset.localIdentifier) { image = await AssetThumb.small(asset) }
    }

    static func small(_ a: PHAsset) async -> CGImage? {
        await withCheckedContinuation { cont in
            let o = PHImageRequestOptions()
            o.isNetworkAccessAllowed = true
            o.deliveryMode = .highQualityFormat
            o.resizeMode = .fast
            var done = false
            PHImageManager.default().requestImage(for: a, targetSize: CGSize(width: 300, height: 300), contentMode: .aspectFill, options: o) { img, _ in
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
