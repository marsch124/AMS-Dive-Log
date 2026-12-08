import Foundation

// Dive-computer files: UDDF (the open standard dive software exports; UDDF 3.2, uddf.org) and a Shearwater Cloud CSV export.
// Both readers are tolerant: unknown tags and columns are skipped, a broken line is skipped, never fatal.
// 🚨 Tests use invented files only.

public struct ComputerSample: Equatable {
    public var seconds: Double
    public var depth: Double
    public var temperature: Double?
    public init(seconds: Double, depth: Double, temperature: Double? = nil) { self.seconds = seconds; self.depth = depth; self.temperature = temperature }
}

/// One dive as a computer recorded it.
public struct ComputerDive: Equatable, Identifiable {
    public var id: Int { index }
    /// Which dive inside its file (0 = the first).
    public var index = 0
    /// "2025-08-12", or "" when the file does not say.
    public var day = ""
    /// "09:14", or "".
    public var time = ""
    public var maxDepth = 0.0
    public var avgDepth = 0.0
    public var minutes = 0.0
    /// Lowest water temperature in °C.
    public var temperature: Double? = nil
    public var diveNumber = ""
    public var samples: [ComputerSample] = []
    /// True when the file wrote the date as "12/7/2025" and month first was only a guess.
    public var dateGuessed = false
    public init() {}

    /// Fills what the file left out from the samples (maximum, length, average depth).
    mutating func finish() {
        let s = samples.sorted { $0.seconds < $1.seconds }
        samples = s
        if maxDepth <= 0, let m = s.map(\.depth).max() { maxDepth = m }
        if minutes <= 0, let l = s.last?.seconds, l > 0 { minutes = l / 60 }
        if avgDepth <= 0, s.count > 1 {
            var area = 0.0
            for i in 1..<s.count { area += (s[i].depth + s[i - 1].depth) / 2 * (s[i].seconds - s[i - 1].seconds) }
            let span = s[s.count - 1].seconds - s[0].seconds
            if span > 0 { avgDepth = area / span }
        }
        if temperature == nil, let t = s.compactMap(\.temperature).min() { temperature = t }
        maxDepth = (maxDepth * 10).rounded() / 10
        avgDepth = (avgDepth * 10).rounded() / 10
        minutes = (minutes * 10).rounded() / 10
        if let t = temperature { temperature = (t * 10).rounded() / 10 }
    }
}

public enum ComputerFile {
    /// Reads a computer file: XML (Shearwater's own XML, else UDDF) or a Shearwater CSV. Empty when it is none of them
    /// (a Shearwater ".db" database is not read: export UDDF or XML from Shearwater Cloud instead).
    public static func parse(_ data: Data, fileName: String = "") -> [ComputerDive] {
        if data.prefix(15) == Data("SQLite format 3".utf8) { return [] }
        guard var text = decode(data) else { return [] }
        let first = text.first { !$0.isWhitespace && $0 != "\u{FEFF}" }
        if first == "<" {
            // Some Shearwater files say encoding="utf-16" but are not: say what they are.
            if let r = text.range(of: #"encoding\s*=\s*["'][^"']*["']"#, options: .regularExpression) { text.replaceSubrange(r, with: "encoding=\"utf-8\"") }
            let bytes = Data(text.utf8)
            if text.contains("<diveLog") { return ShearwaterXMLReader().read(bytes) }
            return UDDFReader().read(bytes)
        }
        return ShearwaterCSV.read(text, fileName: fileName)
    }

    private static func decode(_ data: Data) -> String? {
        if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]) { return String(data: data, encoding: .utf16) }
        return String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1)
    }

    /// "2025-08-12T09:14:00+02:00" or "2025-08-12 09:14" → ("2025-08-12", "09:14"). The time is read as written (local time).
    public static func dayAndTime(_ text: String) -> (day: String, time: String)? {
        guard let m = rx(#"(\d{4})-(\d{2})-(\d{2})(?:[T\s]+(\d{1,2}):(\d{2}))?"#, text) else { return nil }
        let t = (m.count > 5 && !m[4].isEmpty) ? String(format: "%02d:%@", Int(m[4]) ?? 0, m[5]) : ""
        return ("\(m[1])-\(m[2])-\(m[3])", t)
    }
}

/// Small regular-expression helper: the groups of the first match (index 0 = whole match), or nil.
func rx(_ pattern: String, _ s: String, options: NSRegularExpression.Options = [.caseInsensitive]) -> [String]? {
    guard let re = try? NSRegularExpression(pattern: pattern, options: options) else { return nil }
    let ns = s as NSString
    guard let m = re.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) else { return nil }
    return (0..<m.numberOfRanges).map { i in m.range(at: i).location == NSNotFound ? "" : ns.substring(with: m.range(at: i)) }
}
func rxAll(_ pattern: String, _ s: String, options: NSRegularExpression.Options = [.caseInsensitive]) -> [[String]] {
    guard let re = try? NSRegularExpression(pattern: pattern, options: options) else { return [] }
    let ns = s as NSString
    return re.matches(in: s, range: NSRange(location: 0, length: ns.length)).map { m in
        (0..<m.numberOfRanges).map { i in m.range(at: i).location == NSNotFound ? "" : ns.substring(with: m.range(at: i)) }
    }
}

// MARK: - UDDF

/// UDDF 3.2: dives live in <profiledata><repetitiongroup><dive>. Seconds, metres and kelvin throughout.
final class UDDFReader: NSObject, XMLParserDelegate {
    private var stack: [String] = []
    private var text = ""
    private var dives: [ComputerDive] = []
    private var cur: ComputerDive?
    private var wpDepth: Double?, wpTime: Double?, wpTemp: Double?

    func read(_ data: Data) -> [ComputerDive] {
        let p = XMLParser(data: data)
        p.delegate = self
        p.shouldResolveExternalEntities = false
        _ = p.parse()   // a broken file keeps the dives read so far
        return dives
    }

    private func local(_ name: String) -> String { (name.split(separator: ":").last.map(String.init) ?? name).lowercased() }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        let n = local(elementName)
        stack.append(n); text = ""
        if n == "dive" { var d = ComputerDive(); d.index = dives.count; cur = d }
        if n == "waypoint" { wpDepth = nil; wpTime = nil; wpTemp = nil }
    }
    func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }

    private func kelvin(_ v: Double) -> Double { v > 150 ? v - 273.15 : v }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        let n = local(elementName)
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let v = Double(t.replacingOccurrences(of: ",", with: "."))
        defer { _ = stack.popLast(); text = "" }
        guard cur != nil || n == "dive" else { return }
        let inWaypoint = stack.contains("waypoint")
        let before = stack.contains("informationbeforedive")
        let after = stack.contains("informationafterdive")
        switch n {
        case "datetime" where before:
            if let dt = ComputerFile.dayAndTime(t) { cur?.day = dt.day; cur?.time = dt.time }
        case "divenumber" where before: cur?.diveNumber = t
        case "depth" where inWaypoint: wpDepth = v
        case "divetime" where inWaypoint: wpTime = v
        case "temperature" where inWaypoint: wpTemp = v.map(kelvin)
        case "waypoint":
            if let d = wpDepth, let s = wpTime, d >= 0, s >= 0 { cur?.samples.append(ComputerSample(seconds: s, depth: d, temperature: wpTemp)) }
        case "greatestdepth" where after: if let v { cur?.maxDepth = v }
        case "averagedepth" where after: if let v { cur?.avgDepth = v }
        case "diveduration" where after: if let v { cur?.minutes = v / 60 }
        case "lowesttemperature" where after: if let v { cur?.temperature = kelvin(v) }
        case "dive":
            if var d = cur { d.finish(); if d.maxDepth > 0 || d.minutes > 0 || !d.day.isEmpty { dives.append(d) } }
            cur = nil
        default: break
        }
    }
}

// MARK: - Shearwater Cloud CSV

/// A Shearwater Cloud "Export → CSV" of one dive: optional lines above the header, then a header row with a time and a depth
/// column (and "Water Temp"), one row per sample. A list CSV (one row per dive: start, duration, max depth) is read too.
enum ShearwaterCSV {
    static func read(_ text: String, fileName: String) -> [ComputerDive] {
        let delimiter: Character = {
            let head = text.prefix(2000)
            return head.filter { $0 == ";" }.count > head.filter { $0 == "," }.count ? ";" : ","
        }()
        let rows = text.split(omittingEmptySubsequences: true, whereSeparator: { $0 == "\n" || $0 == "\r" }).map { split(String($0), delimiter) }
        let low: ([String]) -> [String] = { $0.map { $0.lowercased().trimmingCharacters(in: .whitespaces) } }
        func num(_ s: String) -> Double? {
            let t = s.trimmingCharacters(in: .whitespaces)
            return Double(delimiter == ";" ? t.replacingOccurrences(of: ",", with: ".") : t)
        }
        // A header row with a time and a depth column: the samples of one dive.
        if let hi = rows.prefix(60).firstIndex(where: { r in
            let l = low(r)
            return l.contains { isTime($0) } && l.contains { isDepth($0) }
        }) {
            let h = rows[hi], l = low(h)
            let tc = l.firstIndex { isTime($0) }!, dc = l.firstIndex { isDepth($0) }!
            // Shearwater Cloud puts two lines above the header: names ("Dive Number, Imperial Units, Start Date …") and their values.
            var meta: [String: String] = [:]
            var k = 0
            while k + 1 < hi { for (n, v) in zip(low(rows[k]), rows[k + 1]) { meta[n] = v }; k += 2 }
            let metaImperial = meta["imperial units"]?.lowercased() == "true"
            let tempc = l.firstIndex { $0.contains("temp") }
            let all = l.joined(separator: ",")
            let imperial = metaImperial || all.contains("(ft") || all.contains("ft/min") || all.contains("(f)") || all.contains("(°f")
            let feet = l[dc].contains("ft") || (imperial && !l[dc].contains("(m"))
            let fahrenheit = tempc.map { l[$0].contains("(f") || l[$0].contains("°f") || (imperial && !l[$0].contains("c)") && !l[$0].contains("°c")) } ?? false
            let minutes = l[tc].contains("min")
            let millis = l[tc].contains("(ms") || l[tc].contains("millis")
            var d = ComputerDive()
            for r in rows[(hi + 1)...] where r.count > max(tc, dc) {
                guard let t = num(r[tc]), var depth = num(r[dc]) else { continue }
                depth = abs(depth) * (feet ? 0.3048 : 1)
                var temp: Double? = nil
                if let tempc, r.count > tempc, var v = num(r[tempc]), v != 0 { if fahrenheit { v = (v - 32) / 1.8 }; temp = v }
                d.samples.append(ComputerSample(seconds: minutes ? t * 60 : (millis ? t / 1000 : t), depth: depth, temperature: temp))
            }
            guard !d.samples.isEmpty else { return [] }
            // The start: lines above the header, a date column, else the file name.
            let preamble = rows[..<hi].map { $0.joined(separator: " ") }.joined(separator: " ")
            var start = meta["start date"].flatMap { ShearwaterDate.parse($0) } ?? ShearwaterDate.parse(preamble)
            d.diveNumber = meta["dive number"] ?? ""
            if start == nil, let dateCol = l.firstIndex(where: { $0.contains("date") || $0.contains("start") || $0 == "timestamp" }), hi + 1 < rows.count, rows[hi + 1].count > dateCol {
                start = ShearwaterDate.parse(rows[hi + 1][dateCol])
            }
            if start == nil { start = ShearwaterDate.parse(fileName.replacingOccurrences(of: "_", with: " ")) }
            if let start { d.day = start.day; d.time = start.time; d.dateGuessed = start.guessed }
            d.finish()
            return [d]
        }
        // A list of dives: one row each.
        if let hi = rows.prefix(20).firstIndex(where: { low($0).contains { $0.replacingOccurrences(of: " ", with: "").hasPrefix("maxdepth") } }) {
            let l = low(rows[hi])
            let clean = l.map { $0.replacingOccurrences(of: " ", with: "") }
            guard let mc = clean.firstIndex(where: { $0.hasPrefix("maxdepth") }) else { return [] }
            let sc = l.firstIndex { $0.contains("start") || $0.contains("date") }
            let timec = l.firstIndex { $0 == "time" || $0 == "start time" || $0 == "time in" || $0 == "dive time of day" }
            let dc = l.firstIndex { $0.contains("duration") || $0.contains("dive time") || $0.contains("divetime") }
            let ac = clean.firstIndex { $0.hasPrefix("avgdepth") || $0.hasPrefix("averagedepth") }
            let tc = l.firstIndex { $0.contains("temp") }
            let nc = l.firstIndex { $0 == "#" || $0.contains("dive number") || $0 == "no" }
            let feet = l[mc].contains("ft"), secs = dc.map { l[$0].contains("sec") } ?? false
            var out: [ComputerDive] = []
            for r in rows[(hi + 1)...] where r.count > mc {
                guard let m = num(r[mc]), m > 0 else { continue }
                var d = ComputerDive(); d.index = out.count
                d.maxDepth = m * (feet ? 0.3048 : 1)
                if let sc, r.count > sc, let s = ShearwaterDate.parse(r[sc]) { d.day = s.day; d.time = s.time; d.dateGuessed = s.guessed }
                if d.time.isEmpty, let timec, r.count > timec, let s = ShearwaterDate.parse("2000-01-01 " + r[timec]) { d.time = s.time }
                if let dc, r.count > dc, let v = num(r[dc]) { d.minutes = secs ? v / 60 : v }
                if let ac, r.count > ac, let v = num(r[ac]) { d.avgDepth = v * (feet ? 0.3048 : 1) }
                if let tc, r.count > tc, let v = num(r[tc]) { d.temperature = l[tc].contains("(f") ? (v - 32) / 1.8 : v }
                if let nc, r.count > nc { d.diveNumber = r[nc].trimmingCharacters(in: .whitespaces) }
                d.finish(); out.append(d)
            }
            return out
        }
        return []
    }

    /// The time column of the samples: "Time (sec)", "Time (s)", "Time (ms)", "Time", "Seconds" — not "Time To Surface (min)".
    private static func isTime(_ h: String) -> Bool {
        if h.hasPrefix("time to") || h.contains("surface") || h.hasPrefix("time (text") { return false }
        return h.hasPrefix("time")
    }

    private static func isDepth(_ h: String) -> Bool {
        guard h.hasPrefix("depth") || h.hasPrefix("actual depth") else { return false }
        return !["stop", "ceiling", "target", "max", "avg", "average"].contains { h.contains($0) }
    }

    /// One CSV line, with "quoted, cells".
    static func split(_ line: String, _ delimiter: Character) -> [String] {
        var out: [String] = [], cur = "", quoted = false
        for ch in line {
            if ch == "\"" { quoted.toggle() }
            else if ch == delimiter && !quoted { out.append(cur); cur = "" }
            else { cur.append(ch) }
        }
        out.append(cur)
        return out.map { $0.trimmingCharacters(in: .whitespaces) }
    }
}
private func split(_ s: String, _ d: Character) -> [String] { ShearwaterCSV.split(s, d) }

// MARK: - Joining a computer dive to its logbook dive

public enum JoinResult: Equatable {
    case match(String)
    /// Two or more equally good candidates: a person chooses.
    case ambiguous([String])
    case none
}

public enum DiveJoin {
    /// A start time within this many minutes counts as the same dive.
    public static let timeWindow = 30.0

    /// Minutes since midnight of "09:40", else nil.
    static func clock(_ t: String) -> Double? {
        let p = t.split(separator: ":"); guard p.count >= 2, let h = Double(p[0]), let m = Double(p[1]) else { return nil }
        return h * 60 + m
    }

    /// The rule: same exact day (of this diver's dives) and a start within 30 minutes; a logbook dive without a time: same day and the closest
    /// max depth and length within a tolerance (10 %, at least 1.5 m / 5 min); two candidates equally close → ask.
    /// `taken` are logbook dives another computer dive of the same batch has already been joined to.
    public static func propose(_ c: ComputerDive, diverID: String, in data: AppData, taken: Set<String> = []) -> JoinResult {
        guard Day.isExact(c.day) else { return .none }
        let sameDay = data.dives(of: diverID).filter { $0.day == c.day && !taken.contains($0.id) }
        if let ct = clock(c.time) {
            var near: [(String, Double)] = []
            for d in sameDay { if let t = clock(d.timeIn), abs(t - ct) <= timeWindow { near.append((d.id, abs(t - ct))) } }
            if !near.isEmpty {
                near.sort { $0.1 < $1.1 }
                if near.count > 1, near[1].1 - near[0].1 < 1 { return .ambiguous(near.filter { $0.1 - near[0].1 < 1 }.map(\.0)) }
                return .match(near[0].0)
            }
            return byNumbers(c, sameDay.filter { $0.timeIn.isEmpty }, diverID)
        }
        return byNumbers(c, sameDay, diverID)
    }

    private static func byNumbers(_ c: ComputerDive, _ dives: [Dive], _ diverID: String) -> JoinResult {
        var scored: [(String, Double)] = []
        for d in dives {
            guard let p = d.parts.first(where: { $0.diverID == diverID }), p.maxDepth > 0, p.minutes > 0, c.maxDepth > 0, c.minutes > 0 else { continue }
            let dd = abs(p.maxDepth - c.maxDepth), dm = abs(p.minutes - c.minutes)
            guard dd <= max(1.5, 0.1 * c.maxDepth), dm <= max(5, 0.1 * c.minutes) else { continue }
            scored.append((d.id, dd / max(c.maxDepth, 1) + dm / max(c.minutes, 1)))
        }
        scored.sort { $0.1 < $1.1 }
        guard let best = scored.first else { return .none }
        let close = scored.filter { $0.1 - best.1 < 0.02 }
        return close.count > 1 ? .ambiguous(close.map(\.0)) : .match(best.0)
    }
}

// MARK: - Putting a computer dive into a dive

/// A computer file is stored once; each dive points to it. A file with several dives is pointed to as "fileID#index".
public enum ImportFileRef {
    public static func make(fileID: String, index: Int, fileHasSeveral: Bool) -> String { fileHasSeveral ? "\(fileID)#\(index)" : fileID }
    /// The plain file id: use this before looking a stored file up.
    public static func fileID(of ref: String) -> String { String(ref.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false).first ?? "") }
    public static func index(of ref: String) -> Int { ref.contains("#") ? Int(ref.split(separator: "#").last ?? "0") ?? 0 : 0 }
}

public enum ComputerFill {
    /// Adds the file to the diver's part and fills ONLY what is still empty (max depth, minutes, average depth; time in and water temperature of the dive).
    /// True when anything changed.
    @discardableResult
    public static func apply(_ c: ComputerDive, to dive: inout Dive, diverID: String, fileRef: String) -> Bool {
        var changed = false
        var i = dive.parts.firstIndex { $0.diverID == diverID }
        if i == nil { dive.parts.append(DiverPart(diverID: diverID)); i = dive.parts.count - 1; changed = true }
        let k = i!
        if !dive.parts[k].computerFileIDs.contains(fileRef) { dive.parts[k].computerFileIDs.append(fileRef); changed = true }
        if dive.parts[k].maxDepth == 0, c.maxDepth > 0 { dive.parts[k].maxDepth = c.maxDepth; changed = true }
        if dive.parts[k].minutes == 0, c.minutes > 0 { dive.parts[k].minutes = c.minutes; changed = true }
        if dive.parts[k].avgDepth == 0, c.avgDepth > 0 { dive.parts[k].avgDepth = c.avgDepth; changed = true }
        if dive.waterTemp == nil, let t = c.temperature { dive.waterTemp = t; changed = true }
        if dive.timeIn.isEmpty, !c.time.isEmpty { dive.timeIn = c.time; changed = true }
        return changed
    }

    /// "Make a new dive from it": marked to check, because the place, the water and the rest are still empty.
    public static func newDive(from c: ComputerDive, diverID: String, fileRef: String, origin: String, now: Date) -> Dive {
        var d = Dive()
        d.meta = Meta(now: now, origin: origin)
        d.meta.toCheck = ["day", "depth", "minutes"]
        d.day = c.day; d.timeIn = c.time; d.waterTemp = c.temperature
        var p = DiverPart(diverID: diverID)
        p.maxDepth = c.maxDepth; p.avgDepth = c.avgDepth; p.minutes = c.minutes; p.computerFileIDs = [fileRef]
        d.parts = [p]
        return d
    }

    /// "12 Aug 2025 09:14 · 42.1 m · 68 min".
    public static func line(_ c: ComputerDive) -> String {
        var parts: [String] = []
        let when = [c.day.isEmpty ? "Day not in the file" : Day.shown(c.day), c.time].filter { !$0.isEmpty }.joined(separator: " ")
        parts.append(when)
        if c.maxDepth > 0 { parts.append(Num.text(c.maxDepth) + " m") }
        if c.minutes > 0 { parts.append(Num.minutes(c.minutes)) }
        return parts.joined(separator: " · ")
    }
}

// MARK: - The depth curve

public struct DepthProfile: Equatable {
    /// At most about 400 points, for drawing.
    public var points: [ComputerSample]
    public var maxDepth: Double
    public var maxAtMinute: Int
    public var minutes: Double
    /// "Max 42.1 m at minute 14, 68 minutes"
    public var summary: String { "Max \(Num.text(maxDepth)) m at minute \(maxAtMinute), \(Int(minutes.rounded())) minutes" }
}

public enum ProfileReader {
    /// The curve of one dive of a stored computer file; `ref` may be "fileID#index". Nil when the file holds no samples.
    public static func profile(_ data: Data, fileName: String = "", ref: String) -> DepthProfile? {
        let dives = ComputerFile.parse(data, fileName: fileName)
        let i = ImportFileRef.index(of: ref)
        guard let d = dives.first(where: { $0.index == i }) ?? (dives.count == 1 ? dives.first : nil), d.samples.count > 1 else { return nil }
        let top = d.samples.max { $0.depth < $1.depth }!
        let step = max(1, d.samples.count / 400)
        var pts: [ComputerSample] = d.samples.enumerated().filter { $0.offset % step == 0 }.map(\.element)
        if let last = d.samples.last, pts.last != last { pts.append(last) }
        if !pts.contains(top) { pts.append(top); pts.sort { $0.seconds < $1.seconds } }
        return DepthProfile(points: pts, maxDepth: (max(top.depth, d.maxDepth) * 10).rounded() / 10, maxAtMinute: Int((top.seconds / 60).rounded()),
                            minutes: d.minutes > 0 ? d.minutes : (d.samples.last?.seconds ?? 0) / 60)
    }
}
