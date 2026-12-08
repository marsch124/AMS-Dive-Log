import Foundation

// Shearwater Cloud files, as far as they are documented in public readers (Subsurface's shearwater.xslt, third-party parsers):
//  - XML ("Shearwater XML"): <dive><diveLog> with number, startDate, maxTime (minutes), maxDepth, imperialUnits, and
//    <diveLogRecords><diveLogRecord> with currentTime (milliseconds), currentDepth, waterTemp. Imperial files: feet and °F.
//  - CSV (per dive): two lines above the header (names, then values: Dive Number, …, Imperial Units, Start Date), then
//    "Time (sec),Depth,…,Water Temp,…" one row per sample.
// 🚨 Tests use invented files only.

enum ShearwaterDate {
    private static let months = ["jan": 1, "feb": 2, "mar": 3, "apr": 4, "may": 5, "jun": 6, "jul": 7, "aug": 8, "sep": 9, "oct": 10, "nov": 11, "dec": 12]

    /// Reads the start the way Shearwater writes it: "12/7/2025 8:39:59 PM", "15/8/2024 16:57:48", "2025-12-07 20:39:59",
    /// "Sun Dec 07 20:39:59 CET 2025". With slashes and both numbers 12 or less, month first is assumed and `guessed` says so.
    static func parse(_ text: String) -> (day: String, time: String, guessed: Bool)? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let m = rx(#"(\d{4})-(\d{2})-(\d{2})(?:[T\s]+(\d{1,2}):(\d{2}))?"#, t) {
            return ("\(m[1])-\(m[2])-\(m[3])", clock(m[4], m[5], ""), false)
        }
        if let m = rx(#"(\d{1,2})([/.\-])(\d{1,2})[/.\-](\d{4})(?:[ T,]+(\d{1,2}):(\d{2})(?::\d{2})?\s*([AP]M)?)?"#, t) {
            var a = Int(m[1]) ?? 0, b = Int(m[3]) ?? 0   // a/b/year
            var guessed = false
            if m[2] == "." { /* day.month.year */ }
            else if a > 12 { /* day first */ }
            else if b > 12 { swap(&a, &b) }
            else { swap(&a, &b); guessed = a != b }   // month first (US), only a guess
            // now a = day, b = month
            guard (1...12).contains(b), (1...31).contains(a) else { return nil }
            return (String(format: "%@-%02d-%02d", m[4], b, a), clock(m[5], m[6], m[7]), guessed)
        }
        if let m = rx(#"\b([A-Za-z]{3})[a-z]*\.?\s+(\d{1,2})\s+(\d{1,2}):(\d{2})(?::\d{2})?(?:\s+[A-Za-z0-9+:\-]+)?\s+(\d{4})"#, t),
           let mo = months[m[1].lowercased()], let d = Int(m[2]) {
            return (String(format: "%@-%02d-%02d", m[5], mo, d), clock(m[3], m[4], ""), false)
        }
        return nil
    }

    private static func clock(_ h: String, _ min: String, _ ampm: String) -> String {
        guard var hour = Int(h), !min.isEmpty else { return "" }
        let a = ampm.uppercased()
        if a == "PM", hour < 12 { hour += 12 }
        if a == "AM", hour == 12 { hour = 0 }
        return String(format: "%02d:%@", hour, min)
    }
}

/// Shearwater's own XML export: one or more <diveLog> blocks.
final class ShearwaterXMLReader: NSObject, XMLParserDelegate {
    private var text = ""
    private var dives: [ComputerDive] = []
    private var cur: ComputerDive?
    private var imperial = false
    private var times: [Double] = [], depths: [Double] = [], temps: [Double?] = []
    private var rec: (t: Double?, d: Double?, w: Double?) = (nil, nil, nil)
    private var inRecord = false
    private var maxDepthRaw: Double?, maxMinutes: Double?

    func read(_ data: Data) -> [ComputerDive] {
        let p = XMLParser(data: data)
        p.delegate = self
        p.shouldResolveExternalEntities = false
        _ = p.parse()   // a broken file keeps the dives read so far
        return dives
    }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        text = ""
        if name == "diveLog" { cur = ComputerDive(); cur?.index = dives.count; imperial = false; times = []; depths = []; temps = []; maxDepthRaw = nil; maxMinutes = nil }
        if name == "diveLogRecord" { inRecord = true; rec = (nil, nil, nil) }
    }
    func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName qName: String?) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let v = Double(t.replacingOccurrences(of: ",", with: "."))
        defer { text = "" }
        guard cur != nil else { return }
        if inRecord {
            switch name {
            case "currentTime": rec.t = v
            case "currentDepth": rec.d = v
            case "waterTemp": rec.w = v
            case "diveLogRecord":
                inRecord = false
                if let t = rec.t, let d = rec.d { times.append(t); depths.append(d); temps.append(rec.w) }
            default: break
            }
            return
        }
        switch name {
        case "number": cur?.diveNumber = t
        case "startDate": if let s = ShearwaterDate.parse(t) { cur?.day = s.day; cur?.time = s.time; cur?.dateGuessed = s.guessed }
        case "imperialUnits": imperial = t.lowercased() == "true"
        case "maxDepth": maxDepthRaw = v
        case "maxTime": maxMinutes = v
        case "diveLog":
            guard var d = cur else { return }
            cur = nil
            let feet = imperial ? 0.3048 : 1
            // currentTime is in milliseconds (Subsurface reads it that way too); a file in plain seconds has steps under 500.
            let step = zip(times.dropFirst(), times).map { $0 - $1 }.first { $0 > 0 } ?? 0
            let scale = step >= 500 ? 1000.0 : 1
            for i in times.indices {
                var temp = temps[i]
                if let x = temp { temp = x == 0 ? nil : (imperial ? (x - 32) / 1.8 : x) }
                d.samples.append(ComputerSample(seconds: times[i] / scale, depth: abs(depths[i]) * feet, temperature: temp))
            }
            if let m = maxDepthRaw { d.maxDepth = m * feet }
            if let m = maxMinutes { d.minutes = m }
            d.finish()
            if d.maxDepth > 0 || d.minutes > 0 || !d.day.isEmpty { d.index = dives.count; dives.append(d) }
        default: break
        }
    }
}
