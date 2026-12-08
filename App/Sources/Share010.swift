import SwiftUI
import UniformTypeIdentifiers
import DiveCore

// 0.10 (28): the partner sees and adds to her side on her own iPhone, through one iCloud Drive folder the owner
// shares with her. The rules (who owns which part) are in Core `ShareRules`; this is the folder and the screens.

@MainActor enum ShareFolder {
    static let bookmarkKey = "shareFolderBookmark"
    static let guestKey = "shareGuest"
    static let lastKey = "shareLast"

    static var isSet: Bool { UserDefaults.standard.data(forKey: bookmarkKey) != nil }
    /// True on the partner's own device (she joined from the welcome page).
    static var amGuest: Bool { UserDefaults.standard.bool(forKey: guestKey) }
    static var lastLine: String { UserDefaults.standard.string(forKey: lastKey) ?? "" }

    static func remember(_ url: URL, guest: Bool) -> Bool {
        let ok = url.startAccessingSecurityScopedResource()
        defer { if ok { url.stopAccessingSecurityScopedResource() } }
        #if os(macOS)
        let opts: URL.BookmarkCreationOptions = [.withSecurityScope]
        #else
        let opts: URL.BookmarkCreationOptions = []
        #endif
        guard let data = try? url.bookmarkData(options: opts, includingResourceValuesForKeys: nil, relativeTo: nil) else { return false }
        UserDefaults.standard.set(data, forKey: bookmarkKey)
        UserDefaults.standard.set(guest, forKey: guestKey)
        return true
    }
    static func forget() {
        UserDefaults.standard.removeObject(forKey: bookmarkKey)
        UserDefaults.standard.removeObject(forKey: guestKey)
        UserDefaults.standard.removeObject(forKey: lastKey)
    }
    static func folder() -> URL? {
        guard let data = UserDefaults.standard.data(forKey: bookmarkKey) else { return nil }
        var stale = false
        #if os(macOS)
        let opts: URL.BookmarkResolutionOptions = [.withSecurityScope]
        #else
        let opts: URL.BookmarkResolutionOptions = []
        #endif
        guard let url = try? URL(resolvingBookmarkData: data, options: opts, relativeTo: nil, bookmarkDataIsStale: &stale) else { return nil }
        if stale { _ = remember(url, guest: amGuest) }
        return url
    }

    static func encoder() -> JSONEncoder { let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; e.outputFormatting = [.sortedKeys]; return e }
    static func decoder() -> JSONDecoder { let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601; return d }

    /// The other side's files in the folder (never this device's own).
    static func readOthers(in folder: URL, writerID: String) -> [ShareFile] {
        let mine = ShareRules.fileName(writerID: writerID)
        let names = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        var out: [ShareFile] = []
        for url in names {
            var name = url.lastPathComponent
            // A file not yet downloaded shows as ".from-x.json.icloud": ask iCloud for it, read it next time.
            if name.hasPrefix(".") && name.hasSuffix(".icloud") {
                name = String(name.dropFirst().dropLast(".icloud".count))
                try? FileManager.default.startDownloadingUbiquitousItem(at: folder.appendingPathComponent(name))
                continue
            }
            guard name.hasPrefix("from-"), name.hasSuffix(".json"), name != mine else { continue }
            var data: Data?
            var err: NSError?
            NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &err) { data = try? Data(contentsOf: $0) }
            if let data, let f = try? decoder().decode(ShareFile.self, from: data) { out.append(f) }
        }
        return out
    }

    static func write(_ file: ShareFile, in folder: URL) -> Bool {
        guard let data = try? encoder().encode(file) else { return false }
        let url = folder.appendingPathComponent(ShareRules.fileName(writerID: file.writerID))
        var ok = false
        var err: NSError?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forReplacing, error: &err) { u in ok = (try? data.write(to: u, options: .atomic)) != nil }
        return ok
    }

    /// Reads the other side, brings in what belongs to it, then writes this side. Returns words for the screen.
    @discardableResult
    static func sync(_ store: Store) -> String {
        guard let folder = folder() else { return "" }
        // Never before this device's own logbook has been read: the other side's file would be merged into nothing.
        guard store.fileState == .ready, !store.needsUpdate else { return "The logbook is still loading; sharing waits." }
        guard let me = store.me else { return "No diver on this device yet." }
        let guestID = amGuest ? me.id : (store.partner?.id ?? "")
        guard !guestID.isEmpty else { return "Add your dive partner first (Settings › Divers)." }
        let ok = folder.startAccessingSecurityScopedResource()
        defer { if ok { folder.stopAccessingSecurityScopedResource() } }
        var added = 0, changed = 0
        for f in readOthers(in: folder, writerID: me.id) where f.guestID == guestID {
            let m = ShareRules.merge(f, into: store.data, amGuest: amGuest)
            if !m.sites.isEmpty { store.putAll(m.sites, in: \.sites, action: "shared") }
            if !m.trips.isEmpty { store.putAll(m.trips, in: \.trips, action: "shared") }
            if !m.dives.isEmpty { store.putAll(m.dives, in: \.dives, action: "shared") }
            added += m.added; changed += m.changed
        }
        let wrote = write(ShareRules.export(store.data, writerID: me.id, guestID: guestID), in: folder)
        let time = Date().formatted(date: .omitted, time: .shortened)
        let line = wrote ? "Shared at \(time): \(added) new and \(changed) changed dives came in." : "The shared folder could not be written at \(time). Check that it is still shared."
        UserDefaults.standard.set(line, forKey: lastKey)
        return line
    }
}

/// Settings card: "Share with Anna".
struct ShareCard: View {
    @EnvironmentObject var store: Store
    @State private var picking = false
    @State private var line = ShareFolder.lastLine
    @State private var isSet = ShareFolder.isSet
    var body: some View {
        let other = ShareFolder.amGuest ? (store.partner?.firstName ?? "your partner") : (store.partner?.firstName ?? "your partner")
        Card {
            Heading("Share with \(other)", symbol: "person.2.circle")
            if isSet {
                Text(ShareFolder.amGuest
                     ? "This iPhone keeps your side. Your dives and your parts of shared dives go to \(other); the rest comes from \(other)'s logbook."
                     : "\(other)'s parts of your dives, and the dives \(other) logs alone, come in from the shared folder. Your side goes out the same way.")
                    .font(.subheadline)
                if !line.isEmpty { Text(line).font(.footnote).foregroundStyle(Look.quiet).accessibilityIdentifier("share.last") }
                HStack(spacing: 8) {
                    Button { line = ShareFolder.sync(store) } label: { Label("Share now", systemImage: "arrow.triangle.2.circlepath").frame(maxWidth: .infinity) }
                        .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("share.now")
                    Button { ShareFolder.forget(); isSet = false; line = "" } label: { Label("Stop sharing here", systemImage: "xmark.circle").frame(maxWidth: .infinity) }
                        .buttonStyle(SmallButtonStyle())
                }
                Text("It also happens by itself each time the app is opened. Photos stay on each side; words and figures travel. Nothing removed on one side is removed on the other.")
                    .font(.footnote).foregroundStyle(Look.quiet)
            } else {
                Text("1. In Files (or the Finder), make a folder in iCloud Drive, for example “Dive Log with \(other)”.\n2. Share it with \(other): Share › Collaborate, can make changes.\n3. Choose it here. On \(other)'s iPhone: install AMS Dive Log, and on its welcome page tap “Join a shared logbook” and choose the same folder.")
                    .font(.subheadline)
                Button { picking = true } label: { Label("Choose the shared folder", systemImage: "folder.badge.person.crop").frame(maxWidth: .infinity) }
                    .buttonStyle(MainButtonStyle()).accessibilityIdentifier("share.choose")
            }
        }
        .accessibilityIdentifier("settings.share")
        .fileImporter(isPresented: $picking, allowedContentTypes: [.folder]) { result in
            guard case .success(let url) = result, ShareFolder.remember(url, guest: false) else { line = "That folder could not be kept. Try again."; return }
            isSet = true
            line = ShareFolder.sync(store)
        }
    }
}

/// The partner's iPhone, first start: join instead of starting an empty logbook.
struct JoinSharedButton: View {
    @EnvironmentObject var store: Store
    @State private var picking = false
    @State private var message = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button { picking = true } label: { Label("Join a shared logbook", systemImage: "person.2.badge.plus").frame(maxWidth: .infinity) }
                .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("welcome.join")
            Text("For your partner's iPhone: choose the iCloud folder your partner shared with you.").font(.footnote).foregroundStyle(Look.quiet)
            if !message.isEmpty { Text(message).font(.subheadline).foregroundStyle(Tint.amber.color) }
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.folder]) { result in
            guard case .success(let url) = result else { return }
            let ok = url.startAccessingSecurityScopedResource()
            defer { if ok { url.stopAccessingSecurityScopedResource() } }
            guard let host = ShareFolder.readOthers(in: url, writerID: "").first else {
                message = "No shared logbook is in that folder yet. Ask your partner to choose it in Settings › Share first, then try again in a minute."
                return
            }
            guard ShareFolder.remember(url, guest: true) else { message = "That folder could not be kept. Try again."; return }
            store.putAll(ShareRules.joiningDivers(host), in: \.divers, action: "joined")
            ShareFolder.sync(store)
        }
    }
}
