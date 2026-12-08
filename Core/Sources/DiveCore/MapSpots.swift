import Foundation

/// Where a project's dive sits on the project's map. Kept in the dive's own details (two lines the dive page does not
/// show), so older copies of the app keep it when they save. "Map spot" is "x, y": fractions of the map picture, from
/// its top-left corner (0.5, 0.5 is the middle); "Map place" is the name written on the map there, if any.
public enum MapSpots {
    public static let spotKey = "Map spot"
    public static let placeKey = "Map place"
    public static let keys: Set<String> = [spotKey, placeKey]

    public static func spot(_ d: Dive) -> (x: Double, y: Double)? {
        guard let raw = d.details[spotKey] else { return nil }
        let parts = raw.split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
        guard parts.count == 2, (0...1).contains(parts[0]), (0...1).contains(parts[1]) else { return nil }
        return (parts[0], parts[1])
    }

    /// Puts the dive at (x, y), kept inside the map. A new spot drops an old place name unless one is given.
    public static func set(_ d: inout Dive, x: Double, y: Double, place: String? = nil) {
        let cx = min(1, max(0, x)), cy = min(1, max(0, y))
        d.details[spotKey] = String(format: "%.4f, %.4f", cx, cy)
        if let place { d.details[placeKey] = place.isEmpty ? nil : place } else { d.details[placeKey] = nil }
    }

    /// A pin nudged less than this (a fraction of the map) still sits at the same named place.
    public static let nudge = 0.05
    public static func keepsPlace(_ d: Dive, x: Double, y: Double) -> Bool {
        guard let old = spot(d) else { return false }
        return abs(old.x - x) < nudge && abs(old.y - y) < nudge
    }

    public static func clear(_ d: inout Dive) {
        d.details[spotKey] = nil
        d.details[placeKey] = nil
    }

    /// One pin on the map: all the dives at (nearly) the same spot share it. Pins are numbered 1, 2, 3 … in the order
    /// of their first dive, so the numbers on the map and in the list below it match.
    public struct Pin: Identifiable, Equatable {
        public let number: Int
        public let x: Double
        public let y: Double
        public let place: String
        public let diveIDs: [String]
        public var id: Int { number }
    }

    /// Dives closer together than this (a fraction of the map) share one pin.
    public static let together = 0.01

    public static func pins(_ dives: [Dive]) -> [Pin] {
        let placed = dives.compactMap { d -> (Dive, Double, Double)? in spot(d).map { (d, $0.x, $0.y) } }
            .sorted { DiveOrder.key($0.0) < DiveOrder.key($1.0) }
        var groups: [(x: Double, y: Double, place: String, ids: [String])] = []
        for (d, x, y) in placed {
            if let i = groups.firstIndex(where: { abs($0.x - x) < together && abs($0.y - y) < together }) {
                groups[i].ids.append(d.id)
                if groups[i].place.isEmpty { groups[i].place = d.details[placeKey] ?? "" }
            } else {
                groups.append((x, y, d.details[placeKey] ?? "", [d.id]))
            }
        }
        return groups.enumerated().map { Pin(number: $0.offset + 1, x: $0.element.x, y: $0.element.y, place: $0.element.place, diveIDs: $0.element.ids) }
    }

    /// The Board's Projects tile: how many projects (explorations) there are, the dives they hold, and how many of those are on a map.
    /// A dive in two projects counts once; removed projects and dives do not count.
    public struct Summary: Equatable {
        public let projects: Int
        public let dives: Int
        public let onMap: Int
        /// The project whose newest dive is the newest of all, and that dive's year ("" when its day has no year).
        public let lastProject: String?
        public let lastYear: String
        public init(projects: Int, dives: Int, onMap: Int, lastProject: String? = nil, lastYear: String = "") {
            self.projects = projects; self.dives = dives; self.onMap = onMap; self.lastProject = lastProject; self.lastYear = lastYear
        }
    }
    public static func summary(_ data: AppData) -> Summary {
        let projects = data.live(data.highlights).filter { $0.kind == HighlightKind.exploration.rawValue }
        let byID = Dictionary(data.dives.lazy.filter { !$0.isRemoved }.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var seen = Set<String>(), dives = 0, onMap = 0
        // The last project dived: the one holding the newest dated dive (a dive without a day does not count).
        var last: (key: String, title: String, year: String)?
        for h in projects {
            for id in h.diveIDs {
                guard let d = byID[id] else { continue }
                if seen.insert(id).inserted {
                    dives += 1
                    if spot(d) != nil { onMap += 1 }
                }
                guard d.day.count >= 4 else { continue }
                let key = DiveOrder.key(d)
                if last == nil || key > last!.key { last = (key, h.title, String(d.day.prefix(4))) }
            }
        }
        return Summary(projects: projects.count, dives: dives, onMap: onMap, lastProject: last?.title, lastYear: last?.year ?? "")
    }

    /// The small photo shown when a pin is tapped: the dive's first picture (never a video), if it has one.
    public static func peekPicture(_ d: Dive, in data: AppData) -> String? { DiveMedia.pictures(d, in: data).first }

    /// The photos to page through on a tapped pin: all the dive's pictures, never a video, in the dive's own order.
    public static func peekPictures(_ d: Dive, in data: AppData) -> [String] { DiveMedia.pictures(d, in: data) }

    /// "2 of 3" under a photo that pages; nothing for a single photo.
    public static func photoCount(_ index: Int, of total: Int) -> String {
        total > 1 ? "\(min(max(index, 0), total - 1) + 1) of \(total)" : ""
    }

    /// A place name as compared: upper/lower case and spaces at the ends do not matter.
    public static func nameKey(_ name: String) -> String { name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }

    /// "Dives in this place": every dive among these (one project's) written at the named place, oldest first.
    /// Pins at different spots with the same name count together. An empty name gives nothing.
    public static func divesAt(place name: String, in dives: [Dive]) -> [Dive] {
        let want = nameKey(name)
        guard !want.isEmpty else { return [] }
        return dives.filter { spot($0) != nil && nameKey($0.details[placeKey] ?? "") == want }
            .sorted { DiveOrder.key($0) < DiveOrder.key($1) }
    }
}
