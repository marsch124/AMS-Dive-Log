import Foundation

// Numbers found in the text recognised from a photographed wet-notes page. Handwriting is noisy, so every value is a best guess
// (the caller marks them "to check"). The recognising itself (Vision, on the device) is in the app; this is the rule.

public struct WetNotesFields: Equatable {
    public var day = ""
    public var timeIn = ""
    public var maxDepth: Double? = nil
    public var minutes: Double? = nil
    public var startBar: Double? = nil
    public var endBar: Double? = nil
    public var temperature: Double? = nil
    public init() {}
}

public enum WetNotesRules {
    /// `year` is used for a day written without one ("12.8").
    public static func find(in lines: [String], year: Int = Calendar.current.component(.year, from: Date())) -> WetNotesFields {
        var f = WetNotesFields()
        func num(_ s: String) -> Double? { Double(s.replacingOccurrences(of: ",", with: ".")) }

        // Day — and remove it from the line, so its dots are not read as a time or a depth.
        var cleaned = lines
        dayLoop: for (i, line) in lines.enumerated() {
            if let m = rx(#"\b(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})\b"#, line) {
                if let d = day(Int(m[1])!, Int(m[2])!, Int(m[3])!) { f.day = d; cleaned[i] = line.replacingOccurrences(of: m[0], with: " "); break dayLoop }
            }
            if let m = rx(#"\b(\d{1,2})[./-](\d{1,2})[./-](\d{4}|\d{2})\b"#, line), let a = Int(m[1]), let b = Int(m[2]), var y = Int(m[3]) {
                if y < 100 { y += 2000 }
                if let d = day(y, b, a) { f.day = d; cleaned[i] = line.replacingOccurrences(of: m[0], with: " "); break dayLoop }
            }
            if let m = rx(#"\b(\d{1,2})\s+(jan|feb|mar|apr|may|maj|jun|jul|aug|sep|oct|okt|nov|dec)[a-z]*\.?,?\s+(\d{4}|\d{2})?\b"#, line),
               let a = Int(m[1]), let mo = month(m[2]) {
                var y = Int(m[3]) ?? year; if y < 100 { y += 2000 }
                if let d = day(y, mo, a) { f.day = d; cleaned[i] = line.replacingOccurrences(of: m[0], with: " "); break dayLoop }
            }
        }

        // Time in: "09:40", "9.40" — never "48 min", never a depth like "12.40 m".
        let timePattern = #"(?<![\d.,:])([01]?\d|2[0-3])[:.]([0-5]\d)(?![\d]|\s*(?:m\b|bar|°|min|c\b))"#
        var timeHit: String?
        for line in cleaned where line.lowercased().contains("in") && !line.lowercased().contains("min") || line.lowercased().contains("time in") || line.lowercased().contains("kl") {
            if let m = rx(timePattern, line) { timeHit = String(format: "%02d:%@", Int(m[1])!, m[2]); break }
        }
        if timeHit == nil {
            for line in cleaned { if let m = rx(timePattern, line) { timeHit = String(format: "%02d:%@", Int(m[1])!, m[2]); break } }
        }
        f.timeIn = timeHit ?? ""

        // Pressures: "200 → 60 bar", "200-60", "200 to 60", "200/60 bar".
        for line in cleaned {
            if let m = rx(#"(?<!\d)(\d{2,3})\s*(?:→|->|–>|=>|-|–|—|/|>|to|till)\s*(\d{2,3})(?!\d)\s*(bar)?"#, line), let a = num(m[1]), let b = num(m[2]),
               a > b, a >= 50, a <= 350, b <= 300, !(m[3].isEmpty && line.lowercased().contains("min") && a < 100) {
                f.startBar = a; f.endBar = b; break
            }
        }
        if f.startBar == nil {
            var bars: [Double] = []
            for line in cleaned { for m in rxAll(#"(?<![\d.,])(\d{2,3})\s*bar"#, line) { if let v = num(m[1]), v >= 10, v <= 350 { bars.append(v) } } }
            if bars.count >= 2 { f.startBar = bars.max(); f.endBar = bars.min() }
        }

        // Temperature: "12°C", "12 C", "12ºC", "12oC", "temp 12".
        for line in cleaned {
            if let m = rx(#"(-?\d{1,2}(?:[.,]\d)?)\s*[°º˚o]\s*C\b"#, line) ?? rx(#"(?<![\d.,])(-?\d{1,2}(?:[.,]\d)?)\s*C\b(?!\w)"#, line, options: []), let v = num(m[1]), v >= -3, v <= 40 {
                f.temperature = v; break
            }
        }
        if f.temperature == nil {
            for line in cleaned { if let m = rx(#"(?:temp|temperatur|vatten)\w*\D{0,4}(-?\d{1,2}(?:[.,]\d)?)"#, line), let v = num(m[1]), v >= -3, v <= 40 { f.temperature = v; break } }
        }

        // Max depth: a number with m (not min), preferring a line that says depth/max/djup.
        func depths(_ line: String) -> [Double] {
            rxAll(#"(?<![\d.,])(\d{1,3}(?:[.,]\d{1,2})?)\s*m(?![a-zA-Z])"#, line).compactMap { num($0[1]) }.filter { $0 > 0 && $0 <= 250 }
        }
        let labelled = cleaned.filter { let l = $0.lowercased(); return l.contains("depth") || l.contains("max") || l.contains("djup") }
        if let v = labelled.flatMap(depths).max() { f.maxDepth = v }
        else if let v = cleaned.flatMap(depths).max() { f.maxDepth = v }
        else {
            // "Max depth 32.4" without a unit on a labelled line.
            for line in labelled { if let m = rx(#"(?:depth|max|djup)\w*\D{0,4}(\d{1,3}(?:[.,]\d{1,2})?)"#, line), let v = num(m[1]), v > 0, v <= 250 { f.maxDepth = v; break } }
        }

        // Dive time in minutes: "48 min", "48'", "dive time 48".
        func mins(_ line: String) -> [Double] {
            rxAll(#"(?<![\d.,])(\d{1,3})\s*(?:min(?:utes|s)?|m[i1l]n|')(?![a-zA-Z])"#, line).compactMap { num($0[1]) }.filter { $0 > 0 && $0 <= 400 }
        }
        let timeLabelled = cleaned.filter { let l = $0.lowercased(); return l.contains("time") || l.contains("tid") || l.contains("bottom") || l.contains("dive") }
        if let v = timeLabelled.flatMap(mins).max() { f.minutes = v }
        else if let v = cleaned.flatMap(mins).max() { f.minutes = v }
        else {
            for line in timeLabelled { if let m = rx(#"(?:time|tid)\w*\D{0,4}(\d{1,3})(?![\d:.,])"#, line), let v = num(m[1]), v > 0, v <= 400 { f.minutes = v; break } }
        }
        return f
    }

    private static func day(_ y: Int, _ m: Int, _ d: Int) -> String? {
        guard (1950...2100).contains(y), (1...12).contains(m), (1...31).contains(d) else { return nil }
        return String(format: "%04d-%02d-%02d", y, m, d)
    }
    private static func month(_ s: String) -> Int? {
        ["jan": 1, "feb": 2, "mar": 3, "apr": 4, "may": 5, "maj": 5, "jun": 6, "jul": 7, "aug": 8, "sep": 9, "oct": 10, "okt": 10, "nov": 11, "dec": 12][s.lowercased().prefix(3).description]
    }
}
