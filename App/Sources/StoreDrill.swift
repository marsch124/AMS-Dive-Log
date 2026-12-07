#if DEBUG
import Foundation
import DiveCore

/// The store drill: the REAL saving code run against real files in a throwaway folder — two "devices" on one
/// shared file, a file that cannot be read, a damaged file, a restore, removed dives, attachments, the change log.
/// Start a debug build with `-storeDrill:/path/to/result.txt`: it writes one PASS/FAIL line per check and quits
/// (exit code = the number of failures) before any window opens. Invented data only; nothing of the app's real
/// folders, iCloud or settings is touched. (iCloud's own behaviour — downloads, eviction — cannot be drilled here.)
@MainActor
enum StoreDrill {
    static func runIfAsked() {
        guard let out = RunMode.value("storeDrill") else { return }
        var lines: [String] = []
        var fails = 0
        func check(_ name: String, _ ok: Bool, _ detail: String = "") {
            lines.append((ok ? "PASS  " : "FAIL  ") + name + (detail.isEmpty ? "" : "  — " + detail))
            if !ok { fails += 1 }
        }
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appendingPathComponent("AMSDiveLog-drill-\(UUID().uuidString)")
        func dir(_ name: String) -> URL { let u = base.appendingPathComponent(name); try? fm.createDirectory(at: u, withIntermediateDirectories: true); return u }
        func device(_ shared: URL, _ name: String) -> Store {
            let suite = "AMSDiveLog-Drill-\(name)-\(UUID().uuidString)"
            return Store(root: shared, local: dir("local-" + name + "-" + String(UUID().uuidString.prefix(4))), drillDefaults: UserDefaults(suiteName: suite))
        }
        func file(_ shared: URL) -> URL { shared.appendingPathComponent(Store.fileName) }
        func onDisk(_ shared: URL) -> AppData? { (try? Data(contentsOf: file(shared))).flatMap { try? JSONDecoder.app.decode(AppData.self, from: $0) } }
        func bytes(_ shared: URL) -> Data? { try? Data(contentsOf: file(shared)) }
        func lock(_ url: URL, _ on: Bool) { try? fm.setAttributes([.posixPermissions: on ? 0o000 : 0o644], ofItemAtPath: url.path) }
        func later() { usleep(30_000) }            // change stamps are whole milliseconds: let one pass so "newer" is really newer
        func dive(_ id: String, _ site: String, _ notes: String = "") -> Dive {
            var d = Dive(); d.id = id; d.day = "2026-08-14"; d.siteName = site; d.notes = notes; return d
        }
        func ids(_ d: AppData?) -> Set<String> { Set((d?.dives ?? []).filter { !$0.isRemoved }.map(\.id)) }

        // 1. Two devices, one file: nothing either of them saved is lost; the divers are made once.
        let R = dir("shared-1")
        let a = device(R, "A"), b = device(R, "B")
        a.makeDivers(me: "Erik Testsson", partner: "Maria Testsson")
        var site = Site(); site.id = "s1"; site.name = "Kallviken Quarry"
        a.put(site, in: \.sites)
        a.put(dive("d1", "Kallviken Quarry", "first"), in: \.dives); a.saveNow()
        b.load()
        check("1a a second device reads what the first saved", ids(b.data) == ["d1"] && b.data.sites.map(\.id) == ["s1"])
        check("1b the owner and partner made on A are the ones B sees (no second pair)",
              b.data.liveDivers.count == 2 && b.me?.name == "Erik Testsson" && b.partner?.name == "Maria Testsson" && b.me?.id == a.me?.id && b.me?.isOwner == true)
        b.makeDivers(me: "Erik Testsson", partner: "Maria Testsson"); b.saveNow()
        check("1c making them again on B adds no second pair", b.data.liveDivers.count == 2 && onDisk(R)?.liveDivers.count == 2)
        b.put(dive("d2", "Sandviken Pier"), in: \.dives); b.saveNow()
        a.put(dive("d3", "Hälsö Wreck"), in: \.dives); a.saveNow()           // A has not loaded B's save
        let after1 = onDisk(R)
        check("1d both devices' dives are in the file", ids(after1) == ["d1", "d2", "d3"])
        check("1e the saving device now holds the other's dive too", ids(a.data).contains("d2"))

        // 1f. The same dive changed on both: the newer change wins, the rest is untouched.
        b.load()
        var onA = a.data.dive("d1")!; onA.notes = "changed on A"
        a.put(onA, in: \.dives); a.saveNow()
        later()
        var onB = b.data.dive("d1")!; onB.notes = "changed on B, later"
        b.put(onB, in: \.dives); b.saveNow()
        a.load()
        let d1 = onDisk(R)?.dive("d1")
        check("1f the same dive changed on both: the newer change wins", d1?.notes == "changed on B, later" && a.data.dive("d1")?.notes == "changed on B, later")
        check("1g the other dives are untouched by it", onDisk(R)?.dive("d2")?.siteName == "Sandviken Pier" && onDisk(R)?.dive("d3")?.siteName == "Hälsö Wreck")

        // 2. A file that exists but cannot be read is never written over.
        let before2 = bytes(R)
        lock(file(R), true)
        a.put(dive("d4", "Gullmarsfjorden"), in: \.dives); a.saveNow()
        lock(file(R), false)
        check("2a an unreadable file is left exactly as it was", bytes(R) == before2 && before2 != nil)
        check("2b the change waits on the device", a.waitingToShare && a.data.dive("d4") != nil)
        a.load(); a.saveNow()
        check("2c once readable, the change goes in and nothing else is lost", ids(onDisk(R)) == ["d1", "d2", "d3", "d4"] && !a.waitingToShare)

        // 3. A new, empty device: never the first-start state while the file is unreadable, never a write.
        lock(file(R), true)
        let c = device(R, "C")
        check("3a a new device waits instead of starting from nothing", c.fileState == .waiting && c.data.liveDivers.isEmpty)
        let before3 = { lock(file(R), false); let x = bytes(R); lock(file(R), true); return x }()
        c.saveNow()
        lock(file(R), false)
        check("3b the waiting device wrote nothing", bytes(R) == before3)
        c.load()
        check("3c once readable it shows everything", c.fileState == .ready && c.data.liveDivers.count == 2 && ids(c.data).count == 4)
        let R2 = dir("shared-2")
        let d0 = device(R2, "D"); d0.saveNow()
        check("3d a store that holds nothing never creates a file", !fm.fileExists(atPath: file(R2).path))

        // 4. A damaged shared file: parked, never written over by itself; the person can choose to go on.
        let R3 = dir("shared-3")
        let e0 = device(R3, "E")
        e0.put(dive("e1", "Lysekil Pier"), in: \.dives); e0.saveNow()
        let eLocal = e0.localCopyFolder
        try? Data("{ this is not a readable file".utf8).write(to: file(R3))
        let garbage = bytes(R3)
        let e = Store(root: R3, local: eLocal, drillDefaults: UserDefaults(suiteName: "AMSDiveLog-Drill-E2-\(UUID().uuidString)"))
        check("4a a damaged file is noticed, and the device still shows its own copy", e.fileState == .damaged && ids(e.data) == ["e1"])
        e.put(dive("e2", "Tjärnö"), in: \.dives); e.saveNow()
        check("4b the damaged file is not written over by itself", bytes(R3) == garbage)
        let parked = ((try? fm.contentsOfDirectory(atPath: e.copiesURL.path)) ?? []).filter { $0.hasPrefix("Could not be read") }
        check("4c its bytes are parked once", parked.count == 1, "\(parked.count) parked")
        e.keepThisDevice()
        check("4d after the person's choice the file holds this device's dives", ids(onDisk(R3)) == ["e1", "e2"])

        // 5. An entry the app cannot read stays in the file through loads and saves; the proof of a copy works.
        let R4 = dir("shared-4")
        try? Data(#"{"format":1,"divers":[{"id":"x1","name":"Erik Testsson","isOwner":true}],"dives":[{"id":"ok","day":"2026-01-05","siteName":"Tjörn"},{"id":"odd","day":"2026-01-06","waterTemp":"cold","notes":"KeepMe"}]}"#.utf8).write(to: file(R4))
        let f = device(R4, "F")
        f.put(dive("new", "Marstrand"), in: \.dives); f.saveNow(); f.load(); f.saveNow()
        let text5 = String(data: bytes(R4) ?? Data(), encoding: .utf8) ?? ""
        check("5a an unreadable record survives, written back unchanged", text5.contains("KeepMe") && text5.contains("\"cold\"") && f.data.unreadableCount == 1 && ids(f.data) == ["ok", "new"], "unreadable: \(f.data.unreadableCount)")
        check("5b a safety copy is proved by reading it back (proveRestore)", f.proveRestore())

        // 6. A removed dive stays removed after the other device saves; Undo puts it back.
        b.load(); a.load()
        a.remove("d2", in: \.dives); a.saveNow()
        later()
        b.put(dive("d5", "Smögen"), in: \.dives); b.saveNow()            // B still held d2 as live
        a.load()
        check("6a a removed dive stays removed after the other device saves", onDisk(R)?.dive("d2") == nil && onDisk(R)?.dives.first { $0.id == "d2" }?.isRemoved == true && b.data.dive("d2") == nil && a.data.dive("d2") == nil)
        check("6b the other device's new dive is kept", onDisk(R)?.dive("d5") != nil)
        later()
        a.remove("d3", in: \.dives, undoWord: "Dive")
        let undo = a.toast?.undo
        later()
        undo?()
        a.saveNow(); b.load()
        check("6c Undo puts the dive back, on both devices", undo != nil && a.data.dive("d3")?.siteName == "Hälsö Wreck" && b.data.dive("d3") != nil && onDisk(R)?.dive("d3") != nil)

        // 7. A safety copy can be written, read back and restored without losing anything newer.
        b.load()
        check("7pre a safety copy can be made", a.writeCopy(named: "Drill"))
        let copy = a.safetyCopies.first { $0.lastPathComponent.hasPrefix("Drill") }
        later()
        var wrong = a.data.dive("d1")!; wrong.notes = "WRONG"
        a.put(wrong, in: \.dives); a.put(dive("d9", "Added by mistake"), in: \.dives); a.saveNow()
        b.load()                                                           // B now holds the mistakes too
        later()
        let restored = copy.map { a.restore(from: $0) } ?? false
        later()
        var site2 = Site(); site2.id = "s2"; site2.name = "Ursholmen"
        b.put(site2, in: \.sites); b.saveNow()                             // B saves a minute later, with its old memory
        a.load()
        check("7a the restore is not undone by the other device", restored && onDisk(R)?.dive("d1")?.notes == "changed on B, later" && a.data.dive("d1")?.notes == "changed on B, later")
        check("7b what was added after the copy is removed with a tombstone, on both", onDisk(R)?.dives.first { $0.id == "d9" }?.isRemoved == true && b.data.dive("d9") == nil)
        check("7c the other device's own new record is kept", onDisk(R)?.sites.contains { $0.id == "s2" && !$0.isRemoved } == true)
        check("7d a copy of 'now' was kept before putting back", a.safetyCopies.contains { $0.lastPathComponent.hasPrefix("Before putting back") })

        // 8. Attachments: bytes are plain files in the files folder; the second device reads them by id.
        let photo = Data("invented photo bytes, 1".utf8)
        let fid = a.addFile(photo, ext: "JPG", kind: "photo", name: "reef.jpg", day: "2026-08-14")
        a.saveNow(); b.load()
        let ref = fid.flatMap { b.data.file($0) }
        check("8a addFile writes the bytes into the files folder", fid != nil && fm.contents(atPath: a.files.folder.appendingPathComponent(ref?.fileName ?? "-").path) == photo && ref?.ext == "jpg")
        check("8b the second device reads them by id", fid.flatMap { b.fileData($0) } == photo && ref?.sha == Store.sha256(photo) && ref?.bytes == photo.count)
        let missing = FileRef.drillRef(id: "file-notyet", ext: "jpg")
        b.put(missing, in: \.files); b.saveNow()
        check("8c a FileRef whose bytes are not there yet reads as nil, no crash", b.fileData("file-notyet") == nil && b.data.file("file-notyet") != nil && b.fileData("no-such-id") == nil && b.fileURL("no-such-id") == nil)
        let sk1 = Data("sketch v1".utf8), sk2 = Data("sketch v2, drawn on again".utf8)
        let sid = a.addFile(sk1, ext: "png", kind: "sketch")
                if let sid { a.replaceFile(sid, with: sk2) }
        a.saveNow(); b.load()
        check("8d replaceFile keeps the id and puts in the new bytes", sid != nil && a.data.files.filter { $0.id == sid }.count == 1 && b.data.files.filter { $0.id == sid }.count == 1 && sid.flatMap { b.fileData($0) } == sk2 && sid.flatMap { b.data.file($0)?.sha } == Store.sha256(sk2) && sid.flatMap { b.data.file($0)?.bytes } == sk2.count,
              "id \(sid != nil) bytes \(sid.flatMap { b.fileData($0) }?.count ?? -1)/\(sk2.count) sha \(sid.flatMap { b.data.file($0)?.sha } == Store.sha256(sk2)) size \(sid.flatMap { b.data.file($0)?.bytes } ?? -1)")
        if let fid { a.replaceFile(fid, with: Data("other".utf8)) }
        check("8e a photo is never replaced", fid.flatMap { a.fileData($0) } == photo)

        // 9. Old removed records lose their content once — and that does not start a round of saves.
        let R5 = dir("shared-5")
        var old = dive("gone", "Old Site", "old words")
        old.meta = Meta(now: Date().addingTimeInterval(-50 * 86_400))
        old.meta.deletedAt = Date().addingTimeInterval(-40 * 86_400).toMillisecond; old.meta.modifiedAt = old.meta.deletedAt!
        var seed = AppData(); var dv = Diver(); dv.id = "x1"; dv.name = "Erik Testsson"; dv.isOwner = true; seed.divers = [dv]; seed.dives = [old]
        try? JSONEncoder.app.encode(seed).write(to: file(R5))
        let g = device(R5, "G"); g.saveNow()
        let first9 = onDisk(R5)?.dives
        g.load(); g.saveNow(); g.load(); g.saveNow()
        check("9a a dive removed 40 days ago has no content left", first9?.first?.notes == "" && first9?.first?.siteName == "" && first9?.first?.isRemoved == true)
        check("9b and later loads and saves change nothing more", onDisk(R5)?.dives == first9)

        // 10. The change log gets a line per change and is only ever added to.
        func logLines(_ s: Store) -> Int { s.readLog(limit: .max).count }
        let n0 = logLines(a)
        a.put(dive("g0", "Log Site"), in: \.dives)
        var ch = a.data.dive("g0")!; ch.notes = "changed"; a.put(ch, in: \.dives)
        a.remove("g0", in: \.dives)
        check("10a a new, a changed and a removed dive give a line each", logLines(a) == n0 + 3, "\(n0) → \(logLines(a))")
        let logFile = ((try? fm.contentsOfDirectory(at: a.logURL, includingPropertiesForKeys: nil)) ?? []).first { $0.lastPathComponent.contains(a.defaults.string(forKey: "deviceID") ?? "?") }
        if let logFile {
            let n1 = logLines(a)
            lock(logFile, true)
            a.put(dive("g1", "Held Site"), in: \.dives)               // cannot be written now: must wait, never replace
            lock(logFile, false)
            a.put(dive("g2", "Free Site"), in: \.dives)
            check("10b no log line is lost and none replaced", logLines(a) == n1 + 2, "\(n1) → \(logLines(a))")
        } else { check("10b this device has its own log file", false) }

        lines.append(fails == 0 ? "ALL \(lines.count) CHECKS PASSED" : "\(fails) CHECKS FAILED")
        try? lines.joined(separator: "\n").appending("\n").write(to: URL(fileURLWithPath: out), atomically: true, encoding: .utf8)
        try? fm.removeItem(at: base)
        exit(Int32(min(fails, 100)))
    }
}

private extension FileRef {
    /// A record for a file whose bytes have not arrived yet (iCloud has not delivered them).
    static func drillRef(id: String, ext: String) -> FileRef {
        var r = FileRef(); r.id = id; r.kind = "photo"; r.ext = ext; r.bytes = 10; r.sha = "0000"; return r
    }
}
#endif
