import Foundation

/// A dive that holds both divers (Martin's and Anna's logbook entries joined into one dive).
public enum JoinedDiveRules {
    /// Every old-logbook page of a dive: the dive's own page first, then each diver's own page that differs from it.
    /// `diverID` is empty for the dive's own page.
    public static func pages(_ d: Dive) -> [(scan: ScanRef, diverID: String)] {
        var out: [(scan: ScanRef, diverID: String)] = []
        if d.scan.isSet { out.append((d.scan, "")) }
        for p in d.parts where p.scan.isSet && !out.contains(where: { $0.scan == p.scan }) { out.append((p.scan, p.diverID)) }
        return out
    }

    /// A detail that holds a buddy name as written on an old page ("Buddy", "Buddy (Anna)").
    public static func isWrittenBuddy(_ key: String) -> Bool { key == "Buddy" || key.hasPrefix("Buddy (") }

    /// The buddies as written on the old pages, for the Team panel: (label, names), in a steady order.
    public static func writtenBuddies(_ d: Dive) -> [(label: String, names: String)] {
        d.details.keys.sorted().filter(isWrittenBuddy).compactMap { k in
            let v = (d.details[k] ?? "").trimmingCharacters(in: .whitespaces)
            guard !v.isEmpty else { return nil }
            return (k == "Buddy" ? "Buddy as written" : "Buddy as written " + k.dropFirst("Buddy ".count), v)
        }
    }

    /// The divers of a dive that holds the parts of two or more different divers, in the order of the parts;
    /// empty for a dive of one diver. The Team panel shows them as "Dived together" when no buddy is written.
    public static func divedTogether(_ d: Dive) -> [String] {
        var out: [String] = []
        for p in d.parts where !p.diverID.isEmpty && !out.contains(p.diverID) { out.append(p.diverID) }
        return out.count >= 2 ? out : []
    }

    /// The place on a dive's page where one diver's own facts start (the Dive card's column with that diver's name):
    /// a tap on a name in "Dived together" scrolls there.
    public static func sideKey(_ diverID: String) -> String { "side-" + diverID }
}
