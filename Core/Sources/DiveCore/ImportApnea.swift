import Foundation

// The owner's other app "AMS Apnea" keeps its sessions in a backup file:
//   { "format": "ams-apnea-backup", "db": { "people": [ { "id", "name", "sessions": [ { "t": ms since 1970, "type": "co2"|"o2"|"pb"|…,
//     "hold": secs, "marks": [secs], "holds": [ { "planned", "secs", "marks", "done" } ], "complete", "note", "name", "feel", "dur" } ] } ] } }
// Read only. Every session is a static-apnea session (single hold or a table of holds).

public struct ApneaPerson: Equatable, Identifiable {
    public var id: String
    public var name: String
    public var sessions: Int
}

public struct ApneaBackup {
    public var people: [ApneaPerson]
    fileprivate var raw: [String: [[String: Any]]]   // person id → sessions
    fileprivate var names: [String: String]

    /// Reads a backup file; nil when it is not one. A person's or a session's broken entry is skipped.
    public static func read(_ bytes: Data) -> ApneaBackup? {
        guard let root = try? JSONSerialization.jsonObject(with: bytes) as? [String: Any] else { return nil }
        let db: [String: Any]
        if root["format"] as? String == "ams-apnea-backup", let d = root["db"] as? [String: Any] { db = d }
        else if root["people"] != nil { db = root }
        else { return nil }
        guard let peopleAny = db["people"] as? [Any] else { return nil }
        let people = peopleAny.compactMap { $0 as? [String: Any] }
        var out = ApneaBackup(people: [], raw: [:], names: [:])
        for (i, p) in people.enumerated() {
            let id = (p["id"] as? String) ?? "person\(i)"
            let name = (p["name"] as? String) ?? "Person \(i + 1)"
            let sessionsAny = (p["sessions"] as? [Any]) ?? []
            let sessions = sessionsAny.map { ($0 as? [String: Any]) ?? [:] }   // a broken entry stays as an empty one: counted as skipped later
            out.raw[id] = sessions; out.names[id] = name
            out.people.append(ApneaPerson(id: id, name: name, sessions: sessions.count))
        }
        return out
    }

    /// The sessions of one person as logbook sessions for one diver. The id is made from the source session, so the same backup
    /// imported twice gives the same records. `skipped` = sessions without any hold, left out.
    public func sessions(of personID: String, for diverID: String, timeZone: TimeZone = TimeZone(identifier: "Europe/Stockholm")!) -> (sessions: [FreeSession], skipped: Int) {
        var out: [FreeSession] = [], skipped = 0
        var cal = Calendar(identifier: .gregorian); cal.timeZone = timeZone
        for s in raw[personID] ?? [] {
            guard let t = Self.number(s["t"]), t > 0 else { skipped += 1; continue }
            var holds: [FreeDive] = []
            func hold(_ secs: Double, _ marks: [Double], note: String) {
                guard secs > 0 else { return }
                var f = FreeDive(); f.id = "fd_apnea_\(Int(t))_\(holds.count)"
                f.discipline = Discipline.STA.rawValue; f.seconds = secs; f.contractionsAt = marks.first ?? 0; f.note = note
                holds.append(f)
            }
            let type = (s["type"] as? String) ?? ""
            let marks = Self.numbers(s["marks"])
            if let hs = s["holds"] as? [Any], !hs.isEmpty {
                for (n, any) in hs.enumerated() {
                    guard let h = any as? [String: Any] else { continue }
                    let done = (h["done"] as? Bool) ?? true
                    hold(Self.number(h["secs"]) ?? 0, Self.numbers(h["marks"]), note: done ? "" : "Hold \(n + 1) of the table, not finished")
                }
            } else if let secs = Self.number(s["hold"]) {
                hold(secs, marks, note: (s["complete"] as? Bool) == false ? "Not finished" : "")
            }
            guard !holds.isEmpty else { skipped += 1; continue }
            let date = Date(timeIntervalSince1970: t / 1000)
            var f = FreeSession()
            f.id = "free_apnea_\(personID)_\(Int(t))"
            f.apneaID = "\(personID)/\(Int(t))"
            f.meta = Meta(now: date, origin: "AMS Apnea")
            f.diverID = diverID
            f.kind = SessionKind.staticHold.rawValue
            let c = cal.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            f.day = String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
            f.timeStart = String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
            f.dives = holds
            var words: [String] = []
            switch type {
            case "co2": words.append("CO₂ table")
            case "o2": words.append("O₂ table")
            case "pb": words.append("Max hold")
            default: if let n = s["name"] as? String, !n.isEmpty { words.append(n) } else if !type.isEmpty { words.append(type) }
            }
            if let n = s["name"] as? String, !n.isEmpty, !words.contains(n) { words.append(n) }
            if let feel = Self.number(s["feel"]), feel > 0 { words.append("Felt \(Int(feel)) of 5") }
            if let note = s["note"] as? String, !note.isEmpty { words.append(note) }
            f.notes = words.joined(separator: ". ")
            out.append(f)
        }
        return (out, skipped)
    }

    private static func number(_ v: Any?) -> Double? {
        if let n = v as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() { return n.doubleValue }
        if let s = v as? String { return Double(s) }
        return nil
    }
    private static func numbers(_ v: Any?) -> [Double] { ((v as? [Any]) ?? []).compactMap { number($0) } }
}
