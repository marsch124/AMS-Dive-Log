import Foundation

// 0.10 (28): the partner keeps her side on her own iPhone. The two apps meet in one iCloud Drive folder that the owner
// shares with her. Each app writes ONE file there ("from-<diver id>.json") and reads the other's.
//
// Who owns what — so nothing is ever overwritten by the wrong side:
// • the GUEST (the partner) owns her own part of each dive (her depth, time, gas, notes, signature id) and the dives she
//   logs alone;
// • the HOST (the owner's logbook) owns everything else: the dive's day, place, conditions and his own part.
// Removing a dive is never carried over (a removed dive stays removed where it was removed). Photos and other files
// are not carried; only the words and figures.

public struct ShareFile: Codable, Equatable {
    public var version = 1
    /// The diver whose app wrote this file.
    public var writerID = ""
    /// The partner the share is about (the same on both sides).
    public var guestID = ""
    public var writtenAt = Date()
    public var divers: [Diver] = []
    public var dives: [Dive] = []
    public var sites: [Site] = []
    public var trips: [Trip] = []
    public init() {}
}

public enum ShareRules {
    public static func fileName(writerID: String) -> String { "from-\(writerID).json" }

    /// What this app writes: every live dive that has a part of the guest, with the places and trips they name.
    public static func export(_ data: AppData, writerID: String, guestID: String, now: Date = Date()) -> ShareFile {
        var f = ShareFile()
        f.writerID = writerID; f.guestID = guestID; f.writtenAt = now
        f.dives = data.live(data.dives).filter { d in d.parts.contains { $0.diverID == guestID } }
        let siteIDs = Set(f.dives.map(\.siteID)), tripIDs = Set(f.dives.map(\.tripID))
        f.sites = data.live(data.sites).filter { siteIDs.contains($0.id) }
        f.trips = data.live(data.trips).filter { tripIDs.contains($0.id) }
        f.divers = data.liveDivers
        return f
    }

    public struct Merge: Equatable {
        public var dives: [Dive] = []
        public var sites: [Site] = []
        public var trips: [Trip] = []
        public var added = 0
        public var changed = 0
        public var isEmpty: Bool { dives.isEmpty && sites.isEmpty && trips.isEmpty }
    }

    /// What to change in this logbook after reading the other side's file. `amGuest` = this device is the partner's.
    /// Only real changes are returned (meta is ignored when comparing), so the two apps never ping-pong.
    public static func merge(_ file: ShareFile, into data: AppData, amGuest: Bool) -> Merge {
        var out = Merge()
        let guest = file.guestID
        for theirs in file.dives {
            if let mine = data.dives.first(where: { $0.id == theirs.id }) {
                if mine.isRemoved { continue }
                var next = mine
                // Only a NEWER change from the other side is taken; an older copy never undoes an edit made here.
                guard theirs.meta.modifiedAt > mine.meta.modifiedAt else { continue }
                if amGuest {
                    // Everything from the host, except my own part.
                    next = theirs
                    next.meta = mine.meta
                    next.parts = theirs.parts.filter { $0.diverID != guest } + mine.parts.filter { $0.diverID == guest }
                } else if let herPart = theirs.parts.first(where: { $0.diverID == guest }) {
                    if let i = next.parts.firstIndex(where: { $0.diverID == guest }) { next.parts[i] = herPart } else { next.parts.append(herPart) }
                }
                if !sameIgnoringMeta(next, mine) { out.dives.append(next); out.changed += 1 }
            } else {
                // A dive only the other side has: a dive she logged (host side), or any shared dive (guest side).
                if !amGuest && !theirs.parts.contains(where: { $0.diverID == guest }) { continue }
                var d = theirs
                d.meta.origin = "shared"
                out.dives.append(d); out.added += 1
            }
        }
        out.sites = file.sites.filter { s in !data.sites.contains { $0.id == s.id } }
        out.trips = file.trips.filter { t in !data.trips.contains { $0.id == t.id } }
        return out
    }

    /// The partner's iPhone joins: the divers of the host's file, with HER marked as the owner of this logbook.
    public static func joiningDivers(_ file: ShareFile) -> [Diver] {
        file.divers.map { d in
            var x = d
            x.isOwner = d.id == file.guestID
            x.order = d.id == file.guestID ? 0 : 1
            return x
        }
    }

    static func sameIgnoringMeta(_ a: Dive, _ b: Dive) -> Bool {
        var x = a, y = b
        x.meta = Meta(); y.meta = Meta()
        return x == y
    }
}
