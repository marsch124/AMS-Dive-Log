import Foundation
import ImageIO
import CoreGraphics

// 0.10 story lane: the rules behind the day photos, the photo wall, sea life on a photo, the position from a
// photo, the project timeline, the survey table, the team and the booklet. No screens here, so they are tested in seconds.

public enum Story010 {

    // MARK: Survey (item 24)

    /// Total penetration: the sum of the distances from station to station.
    public static func totalPenetration(_ s: [SurveyStation]) -> Double { s.reduce(0) { $0 + max(0, $1.distance) } }
    /// The deepest station.
    public static func deepest(_ s: [SurveyStation]) -> Double { s.map(\.depth).max() ?? 0 }
    /// The running total at each station (the first station's own distance counts, usually 0).
    public static func running(_ s: [SurveyStation]) -> [Double] {
        var sum = 0.0
        return s.map { sum += max(0, $0.distance); return sum }
    }
    /// A station dragged onto another goes to that place; every other station keeps its order. Unknown ids change nothing.
    public static func moving<T: Identifiable>(_ list: [T], id: T.ID, onto target: T.ID) -> [T] {
        guard let from = list.firstIndex(where: { $0.id == id }), let to = list.firstIndex(where: { $0.id == target }), from != to else { return list }
        var out = list
        let item = out.remove(at: from)
        out.insert(item, at: to)
        return out
    }
    /// The name a new station gets: "S" and the next number.
    public static func nextStationName(_ s: [SurveyStation]) -> String { "S\(s.count + 1)" }

    // MARK: Team (item 25)

    public static let teamRoles = ["Lead", "Surveyor", "Support diver", "Safety diver", "Photographer", "Video", "Boat", "Land support"]

    // MARK: Project highlights

    /// A highlight is a project when it is an exploration, or already holds a journal, a survey or a team.
    public static func isProject(_ h: Highlight) -> Bool {
        h.kind == HighlightKind.exploration.rawValue || !h.journal.isEmpty || !h.survey.isEmpty || !h.team.isEmpty
    }

    // MARK: Day photos (item 16)

    /// How a photo from the library is remembered on the file it became: in `FileRef.name`, never in the caption
    /// (the caption is the owner's own words). The name is only a note of where the file came from.
    public static let libraryPrefix = "photos:"
    public static func libraryName(_ localIdentifier: String) -> String { libraryPrefix + localIdentifier }
    /// The library identifiers already kept with this dive.
    public static func addedLibraryIDs(of dive: Dive, in data: AppData) -> Set<String> {
        Set(dive.photoFileIDs.compactMap { data.file($0)?.name }.filter { $0.hasPrefix(libraryPrefix) }.map { String($0.dropFirst(libraryPrefix.count)) })
    }
    /// "09:30" → minutes since midnight; nil when not a time.
    public static func minutes(ofTime t: String) -> Int? {
        let p = t.split(separator: ":")
        guard p.count >= 2, let h = Int(p[0]), let m = Int(p[1].prefix(2)), (0..<24).contains(h), (0..<60).contains(m) else { return nil }
        return h * 60 + m
    }
    /// Photos of the day, preferring those within `hours` of the time the dive began. With no time on the dive, or no
    /// photo near it, every photo of the day is offered (`narrowed` = false).
    public static func nearTime(_ photos: [(id: String, date: Date)], day: String, timeIn: String, hours: Double = 3, zone: TimeZone = .current) -> (ids: [String], narrowed: Bool) {
        let all = photos.sorted { $0.date < $1.date }.map(\.id)
        guard let bounds = Day.localBounds(day, in: zone), let m = minutes(ofTime: timeIn) else { return (all, false) }
        let at = bounds.start.addingTimeInterval(Double(m) * 60)
        let near = photos.filter { abs($0.date.timeIntervalSince(at)) <= hours * 3600 }.sorted { $0.date < $1.date }.map(\.id)
        return near.isEmpty ? (all, false) : (near, true)
    }

    // MARK: Photo wall (item 17)

    /// Every picture (never a video) of these dives, then the place's own files; each once, in that order.
    public static func wallIDs(dives: [Dive], own: [String], in data: AppData) -> [String] {
        // One lookup table: a site can hold thousands of photos and `data.file` scans the whole list.
        let byID = Dictionary(data.files.filter { !$0.isRemoved }.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var seen = Set<String>(), out: [String] = []
        for id in dives.flatMap(\.photoFileIDs) + own {
            guard let f = byID[id], f.kind == "photo", !DiveMedia.isVideo(f), seen.insert(id).inserted else { continue }
            out.append(id)
        }
        return out
    }

    // MARK: Sea life on a photo (item 18)

    /// Files that carry this kind of sea life, oldest day first (a day-less file after the dated ones), live ones only.
    public static func taggedPhotos(of speciesID: String, in data: AppData) -> [String] {
        data.live(data.files).filter { $0.speciesIDs.contains(speciesID) && !DiveMedia.isVideo($0) }
            .sorted { ($0.day.isEmpty ? "9" : $0.day, $0.id) < ($1.day.isEmpty ? "9" : $1.day, $1.id) }.map(\.id)
    }
    /// Every kind of sea life with the photos tagged with it (one pass over the files, for the whole life list).
    public static func taggedMap(_ data: AppData) -> [String: [String]] {
        var out: [String: [String]] = [:]
        let files = data.live(data.files).filter { !$0.speciesIDs.isEmpty && !DiveMedia.isVideo($0) }
            .sorted { ($0.day.isEmpty ? "9" : $0.day, $0.id) < ($1.day.isEmpty ? "9" : $1.day, $1.id) }
        for f in files { for s in f.speciesIDs { out[s, default: []].append(f.id) } }
        return out
    }
    /// The file with the kind added or taken off its tags.
    public static func tagging(_ f: FileRef, species: String, on: Bool) -> FileRef {
        var out = f
        out.speciesIDs.removeAll { $0 == species }
        if on { out.speciesIDs.append(species) }
        return out
    }
    /// The dives that hold this photo.
    public static func dives(holding fileID: String, in data: AppData) -> [Dive] { data.live(data.dives).filter { $0.photoFileIDs.contains(fileID) } }

    // MARK: Position from a photo (item 21)

    /// Latitude and longitude kept in a picture's own GPS tags; nil when it has none.
    public static func coordinate(data: Data) -> (lat: Double, lon: Double)? {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return coordinate(source: src)
    }
    public static func coordinate(url: URL) -> (lat: Double, lon: Double)? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return coordinate(source: src)
    }
    private static func coordinate(source: CGImageSource) -> (lat: Double, lon: Double)? {
        guard let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let gps = props[kCGImagePropertyGPSDictionary] as? [CFString: Any],
              let lat = (gps[kCGImagePropertyGPSLatitude] as? NSNumber)?.doubleValue,
              let lon = (gps[kCGImagePropertyGPSLongitude] as? NSNumber)?.doubleValue else { return nil }
        let s = (gps[kCGImagePropertyGPSLatitudeRef] as? String) == "S" ? -1.0 : 1.0
        let w = (gps[kCGImagePropertyGPSLongitudeRef] as? String) == "W" ? -1.0 : 1.0
        guard abs(lat) <= 90, abs(lon) <= 180, !(lat == 0 && lon == 0) else { return nil }
        return (s * lat, w * lon)
    }
    /// The same JPEG with the place it was taken written into its GPS tags, so a photo kept from the library can
    /// later give a dive site its position. Returns the original bytes when it cannot be done.
    public static func addingGPS(to jpeg: Data, latitude: Double, longitude: Double) -> Data {
        guard let src = CGImageSourceCreateWithData(jpeg as CFData, nil), let type = CGImageSourceGetType(src) else { return jpeg }
        let gps: [CFString: Any] = [
            kCGImagePropertyGPSLatitude: abs(latitude), kCGImagePropertyGPSLatitudeRef: latitude < 0 ? "S" : "N",
            kCGImagePropertyGPSLongitude: abs(longitude), kCGImagePropertyGPSLongitudeRef: longitude < 0 ? "W" : "E",
        ]
        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out, type, 1, nil) else { return jpeg }
        // Write the one picture again with the added tag; quality kept high so it is not visibly worse.
        let props: [CFString: Any] = [kCGImagePropertyGPSDictionary: gps, kCGImageDestinationLossyCompressionQuality: 0.95]
        CGImageDestinationAddImageFromSource(dest, src, 0, props as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return jpeg }
        return out as Data
    }

    // MARK: Timeline (item 22)

    public struct TimelineItem: Equatable, Identifiable {
        public enum Kind: String { case journal, dive, map, book }
        public var kind: Kind
        public var id: String
        public var day: String
        public var title: String
        public var line: String
        fileprivate var sort: String
    }

    /// Journal entries, dives and map / book files of a project, by date, oldest first. A partial day ("2013",
    /// "2013-12") sorts before the exact days of its year or month.
    public static func timeline(_ h: Highlight, in data: AppData) -> [TimelineItem] {
        var items: [TimelineItem] = []
        for e in h.journal {
            items.append(TimelineItem(kind: .journal, id: e.id, day: e.day, title: e.text, line: "Journal", sort: StoryRules.dayKey(e.day) + " 0"))
        }
        for d in h.diveIDs.compactMap({ data.dive($0) }) {
            let depth = d.parts.map(\.maxDepth).max() ?? 0
            let place = data.placeName(d)
            items.append(TimelineItem(kind: .dive, id: d.id, day: d.day, title: place.isEmpty ? "Dive" : place,
                                      line: depth > 0 ? "Dive · " + Num.text(depth) + " m" : "Dive",
                                      sort: StoryRules.dayKey(d.day) + " 2" + (d.timeIn.isEmpty ? "" : " " + d.timeIn)))
        }
        for f in h.fileIDs.compactMap({ data.file($0) }) {
            let k = StoryRules.fileKind(f)
            guard k == "map" || k == "book" else { continue }
            let name = !f.caption.isEmpty ? f.caption : (!f.name.isEmpty ? f.name : (k == "map" ? "Map" : "Book"))
            items.append(TimelineItem(kind: k == "map" ? .map : .book, id: f.id, day: f.day, title: name, line: k == "map" ? "Map" : "Book", sort: StoryRules.dayKey(f.day) + " 1"))
        }
        return items.enumerated().sorted { ($0.element.sort, $0.offset) < ($1.element.sort, $1.offset) }.map(\.element)
    }

    // MARK: Booklet (item 23)

    /// A long text cut into pages of at most `maxChars`, at a paragraph, a line, a sentence or a word — in that
    /// order of preference — never in the middle of a word. Always at least one page.
    public static func paginate(_ text: String, maxChars: Int) -> [String] {
        let limit = max(40, maxChars)
        var pages: [String] = [], current = ""
        func flush() { let t = current.trimmingCharacters(in: .whitespacesAndNewlines); if !t.isEmpty { pages.append(t) }; current = "" }
        for para in text.components(separatedBy: "\n") {
            var rest = Substring(para)
            while rest.count > limit {
                // cut at the last sentence end or space before the limit
                let window = rest.prefix(limit)
                let cut = window.lastIndex(where: { ".!?".contains($0) }).map { window.index(after: $0) } ?? window.lastIndex(of: " ") ?? window.endIndex
                let head = rest[rest.startIndex..<cut]
                if current.count + head.count + 1 > limit { flush() }
                current += (current.isEmpty ? "" : "\n") + head
                rest = rest[cut...].drop(while: { $0 == " " })
                flush()
            }
            if current.count + rest.count + 1 > limit { flush() }
            current += (current.isEmpty ? "" : "\n") + rest
        }
        flush()
        return pages.isEmpty ? [""] : pages
    }
}
