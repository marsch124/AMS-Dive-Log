import SwiftUI
import Charts
import DiveCore

/// Finished curves, kept so a dive page that is opened again draws at once.
private final class ProfileBox { let value: DepthProfile?; init(_ v: DepthProfile?) { value = v } }
private enum ProfileCache {
    static let cache = NSCache<NSString, ProfileBox>()
}

/// What the view knows about one stored computer file.
private struct ProfileSlot: Identifiable {
    let id: String               // the reference as stored ("file_x" or "file_x#1")
    enum State { case loading, waiting, none, ready(DepthProfile) }
    var state: State = .loading
}

struct ImportProfileBody: View {
    let fileIDs: [String]
    @EnvironmentObject var store: Store
    @State private var slots: [ProfileSlot] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(slots) { slot in
                switch slot.state {
                case .ready(let p): ProfileCard(profile: p).accessibilityIdentifier("import.profile")
                case .waiting:
                    Card { HStack(spacing: 8) { IconBadge(symbol: "icloud.and.arrow.down.fill", tint: .sky, size: 34); Text("Still coming from iCloud. The depth curve shows when the file is here.").font(.subheadline) } }
                        .accessibilityIdentifier("import.profile.waiting")
                case .loading, .none: EmptyView()
                }
            }
        }
        .task(id: fileIDs) { await load() }
    }

    private func load() async {
        slots = fileIDs.map { ProfileSlot(id: $0) }
        var tries = 0
        while !Task.isCancelled {
            var waiting = false
            for (i, ref) in fileIDs.enumerated() {
                if case .ready = slots[i].state { continue }
                if case .none = slots[i].state { continue }
                guard let file = store.data.file(ImportFileRef.fileID(of: ref)), file.kind == "computer" else { slots[i].state = .none; continue }
                let key = "\(ref)|\(file.sha)" as NSString
                if let hit = ProfileCache.cache.object(forKey: key) { slots[i].state = hit.value.map { .ready($0) } ?? .none; continue }
                if store.files.isWaitingForCloud(file.fileName) { slots[i].state = .waiting; waiting = true; _ = store.files.read(file.fileName); continue }
                let folder = store.files, name = file.fileName, label = file.name
                let profile: DepthProfile?? = await Task.detached(priority: .userInitiated) { () -> DepthProfile?? in
                    guard let bytes = folder.read(name) else { return .none }       // not readable now: try again
                    return .some(ProfileReader.profile(bytes, fileName: label, ref: ref))
                }.value
                if let profile {
                    ProfileCache.cache.setObject(ProfileBox(profile), forKey: key)
                    slots[i].state = profile.map { .ready($0) } ?? .none
                } else { slots[i].state = .waiting; waiting = true }
            }
            tries += 1
            if !waiting || tries > 40 { break }
            try? await Task.sleep(for: .seconds(3))
        }
    }
}

private struct ProfileCard: View {
    let profile: DepthProfile
    var body: some View {
        Card {
            Heading("Depth curve", symbol: "chart.xyaxis.line")
            Text(profile.summary).font(.subheadline).foregroundStyle(Look.quiet)
            Chart {
                ForEach(Array(profile.points.enumerated()), id: \.offset) { _, s in
                    AreaMark(x: .value("Minutes", s.seconds / 60), y: .value("Depth (m)", s.depth)).foregroundStyle(Tint.royal.color.opacity(0.35))
                    LineMark(x: .value("Minutes", s.seconds / 60), y: .value("Depth (m)", s.depth)).foregroundStyle(Tint.sky.color).lineStyle(StrokeStyle(lineWidth: 2))
                }
                PointMark(x: .value("Minutes", Double(profile.maxAtMinute)), y: .value("Depth (m)", profile.maxDepth)).foregroundStyle(Tint.marigold.color).symbolSize(60)
            }
            .chartYScale(domain: .automatic(includesZero: true, reversed: true))
            .chartXAxisLabel("Minutes", alignment: .trailing)
            .chartYAxisLabel("Metres")
            .chartXAxis { AxisMarks { _ in AxisGridLine().foregroundStyle(Look.line); AxisValueLabel().foregroundStyle(Look.quiet) } }
            .chartYAxis { AxisMarks { _ in AxisGridLine().foregroundStyle(Look.line); AxisValueLabel().foregroundStyle(Look.quiet) } }
            .frame(height: 170)
            .accessibilityLabel(profile.summary)
        }
    }
}
