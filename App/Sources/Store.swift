import Foundation
import SwiftUI
import CryptoKit
import DiveCore

/// Everything the app knows, and the only thing allowed to touch disk.
/// One file in the app's iCloud folder (iPhone, iPad and Mac read the same one), merged per record before every
/// write; this device's own full copy outside iCloud; a safety copy each day (60 kept, each read back before it
/// counts); every change written to a log with its before and after.
/// The pattern is AMS Health Mgt's hardened store (safety review of 30 Nov 2026) — keep the two in step:
///   • nothing is ever written over a file that exists but could not be read;
///   • a file that holds nothing is never written;
///   • a record that cannot be read stays in the file as it is.
/// Photos, scans, sketches and dive-computer files are plain files in `Files/` (see `FilesFolder`).
@MainActor
final class Store: ObservableObject {
    @Published private(set) var data = AppData()
    @Published var syncPlace = "This device"
    @Published private(set) var lastSynced: Date?
    @Published private(set) var safetyCopies: [URL] = []
    /// Copies iCloud had set aside (two devices wrote at the same moment) that this device merged in.
    @Published private(set) var conflictsMerged = 0
    /// The one short message at the bottom of the screen; gone by itself after four seconds.
    @Published var toast: Toast?
    private var toastWork: Task<Void, Never>?
    /// What iCloud says about the shared file right now.
    @Published private(set) var cloudState = ""
    @Published private(set) var syncing = false
    /// Why the last save did not go through; nil once a save works again.
    @Published private(set) var saveProblem: String?
    /// This device's own settings (tile order, who is at the keyboard). Never synced.
    @Published var device: DeviceSettings { didSet { if device != oldValue { device.save(to: defaults) } } }
    /// A newer version of the app saved the shared file. This older one does not write it.
    var needsUpdate: Bool { data.format > AppData.currentFormat }

    let isTestRun: Bool
    /// The app's own folder (in iCloud when iCloud Drive is on).
    let home: URL
    let files: FilesFolder
    private let dataURL: URL
    /// This device's own full copy, outside iCloud. Read first at every start and written at every save.
    private let localURL: URL
    let copiesURL: URL
    let logURL: URL
    let defaults: UserDefaults
    /// Made with the watcher as its presenter, so the app does not wake itself up with its own writes.
    private lazy var coordinator = NSFileCoordinator(filePresenter: watcher)
    private var saveWork: Task<Void, Never>?
    private var watcher: FileWatcher?

    /// Where the shared file stands. Nothing is ever written to it before it has been read (or is known not to exist).
    enum FileState: Equatable {
        case ready      // read, or known not to exist
        case looking    // iCloud has not said yet whether a file exists
        case waiting    // the file exists but cannot be read right now
        case damaged    // read but damaged; its bytes are parked under Safety copies
    }
    @Published private(set) var fileState: FileState = .ready
    /// True once the shared file has been read or is known not to exist. Until then saves go to this device only.
    private var sharedLoaded = false
    /// Changes that are on this device but not yet in the shared file.
    @Published private(set) var waitingToShare = false
    private var startedLooking = Date()

    static let containerID = "iCloud.com.schabbauer.AMSDiveLog"
    static let fileName = "divelog.json"

    /// `root` + `local` + `drillDefaults` are for tests of two "devices" on one ordinary folder.
    init(root: URL? = nil, local: URL? = nil, drillDefaults: UserDefaults? = nil) {
        let args = ProcessInfo.processInfo.arguments
        isTestRun = args.contains("-uiTesting") && drillDefaults == nil
        let d = drillDefaults ?? (isTestRun ? (UserDefaults(suiteName: "AMSDiveLog-UITest") ?? .standard) : .standard)
        if isTestRun { d.removePersistentDomain(forName: "AMSDiveLog-UITest") }
        defaults = d
        device = DeviceSettings.load(from: d)
        home = root ?? Store.defaultRoot(freshForTests: isTestRun)
        let fm = FileManager.default
        try? fm.createDirectory(at: home, withIntermediateDirectories: true)
        dataURL = home.appendingPathComponent(Store.fileName)
        let localDir = local ?? ((isTestRun || root != nil) ? home : Store.localRoot())
        try? fm.createDirectory(at: localDir, withIntermediateDirectories: true)
        localURL = localDir.appendingPathComponent("divelog-local.json")
        copiesURL = home.appendingPathComponent("Safety copies")
        logURL = home.appendingPathComponent("Log")
        try? fm.createDirectory(at: copiesURL, withIntermediateDirectories: true)
        try? fm.createDirectory(at: logURL, withIntermediateDirectories: true)
        files = FilesFolder(folder: home.appendingPathComponent("Files"))
        // Live updates: another device's save shows up here by itself. (Not for tests and not for a given root.)
        if !isTestRun && root == nil {
            watcher = FileWatcher(url: dataURL) { [weak self] in Task { @MainActor in self?.loadSoon() } }
        }
        // 1. What this device itself last knew — also everything typed while iCloud was off or out of reach.
        //    Only for the SAME Apple account: after a change of account the old copy is set aside, never merged
        //    into someone else's iCloud.
        if !isTestRun {
            let account = Store.accountMark()
            let last = d.string(forKey: "accountMark")
            if let account, let last, account != last {
                for url in [localURL, localDir.appendingPathComponent(Store.fileName)] where fm.fileExists(atPath: url.path) && url != dataURL {
                    try? fm.moveItem(at: url, to: localDir.appendingPathComponent("From another iCloud account " + Store.stamp() + " " + url.lastPathComponent))
                }
                accountChanged = true
            } else {
                for url in [localURL, localDir.appendingPathComponent(Store.fileName)] where url != dataURL {
                    if let raw = try? Data(contentsOf: url), let own = try? JSONDecoder.app.decode(AppData.self, from: raw) { data = AppData.merged(data, own) }
                }
            }
            if let account { d.set(account, forKey: "accountMark") }
        }
        // 2. The shared file.
        load()
        // Tests and guide pictures: invented divers and dives (DiveCore's Sample).
        if isTestRun && args.contains("-sample") { data = Sample.data; data.settings.lastRestoreProofAt = Date() }
        if isTestRun && args.contains("-needsUpdate") { data.format = AppData.currentFormat + 1 }
        if isTestRun && args.contains("-saveProblem") { saveProblem = "The file could not be written." }
        if isTestRun && args.contains("-waitingForCloud") { fileState = .waiting; sharedLoaded = false }
    }

    /// A short mark of the Apple account iCloud is signed in to (nil when signed out or iCloud Drive is off).
    private static func accountMark() -> String? {
        guard let token = FileManager.default.ubiquityIdentityToken,
              let bytes = try? NSKeyedArchiver.archivedData(withRootObject: token, requiringSecureCoding: false) else { return nil }
        return String(Store.sha256(bytes).prefix(16))
    }
    /// True when this device was last used with another Apple account: its old local copy was set aside.
    private(set) var accountChanged = false

    static func sha256(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }

    /// This device's own folder, outside iCloud.
    private static func localRoot() -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("AMSDiveLog")
    }

    private static func defaultRoot(freshForTests: Bool) -> URL {
        let fm = FileManager.default
        if freshForTests { return fm.temporaryDirectory.appendingPathComponent("AMSDiveLog-UITest-\(UUID().uuidString)") }
        if let cloud = fm.url(forUbiquityContainerIdentifier: containerID) {
            // Not in the visible "Documents" part: the records file and its files are the app's own.
            let dir = cloud.appendingPathComponent("Data")
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
            return dir
        }
        return localRoot()
    }

    // MARK: Load & save

    /// What a look at the shared file can find.
    private enum Found { case read(AppData), damaged(Data), unreadable, absent }

    /// True when the shared file is on this device in its newest version (or we are not in iCloud at all).
    private var sharedIsLocal: Bool {
        guard inCloud else { return true }
        guard let v = try? dataURL.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]), let status = v.ubiquitousItemDownloadingStatus else { return true }
        return status == .current
    }

    private func readShared() -> Found {
        let fm = FileManager.default
        if inCloud { try? fm.startDownloadingUbiquitousItem(at: dataURL) }
        let standIn = dataURL.deletingLastPathComponent().appendingPathComponent("." + dataURL.lastPathComponent + ".icloud")
        let here = fm.fileExists(atPath: dataURL.path)
        if !here {
            // Not on this device. In iCloud (a stand-in file, or iCloud's own list says so)? Then: wait.
            return (inCloud && (fm.fileExists(atPath: standIn.path) || watcher?.cloudHasFile == true)) ? .unreadable : .absent
        }
        // There, but iCloud still has to fetch the content: come back when it has (the watcher calls load again).
        guard sharedIsLocal else { return .unreadable }
        var found = Found.unreadable
        var seen: String?
        var err: NSError?
        coordinator.coordinate(readingItemAt: dataURL, options: [.withoutChanges], error: &err) { url in
            guard let raw = try? Data(contentsOf: url) else { return }
            if raw.isEmpty { found = .absent; return }
            if let d = try? JSONDecoder.app.decode(AppData.self, from: raw) { found = .read(d); seen = Store.signature(url) } else { found = .damaged(raw) }
        }
        if err == nil, case .read = found { lastSeen = seen }
        return err == nil ? found : .unreadable
    }

    /// iCloud's signals come in bursts (upload progress, then "uploaded", each twice): one look for the whole burst.
    private var loadWork: Task<Void, Never>?
    func loadSoon() {
        loadWork?.cancel()
        loadWork = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 700_000_000)
            guard !Task.isCancelled else { return }
            self?.load()
        }
    }

    /// Size + date of the shared file as last read or written here. The same again = nothing new to read.
    private var lastSeen: String?
    nonisolated static func signature(_ url: URL) -> String? {
        // Asked of the disk each time (a URL keeps old answers about its file).
        guard let a = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = a[.size] as? Int, let date = a[.modificationDate] as? Date else { return nil }
        return "\(size)-\(date.timeIntervalSinceReferenceDate)"
    }
    /// Sets a published value only when it really changes: every published change redraws every screen,
    /// and with 1,400 dives a redraw is what made the Mac stop answering.
    private func set<T: Equatable>(_ path: ReferenceWritableKeyPath<Store, T>, _ value: T) {
        if self[keyPath: path] != value { self[keyPath: path] = value }
    }

    func load() {
        // Nothing new since the last read or write here (e.g. iCloud reporting on our own upload): no re-read,
        // no redraw. Conflict copies are still looked at.
        if sharedLoaded, fileState == .ready, !waitingToShare, let seen = lastSeen, Store.signature(dataURL) == seen,
           NSFileVersion.unresolvedConflictVersionsOfItem(at: dataURL)?.isEmpty ?? true {
            refreshCloudState()
            return
        }
        switch readShared() {
        case .read(let shared):
            // Merge, never a blind replace: anything this device changed that is not saved yet stays.
            let merged = AppData.merged(data, shared)
            let changed = merged != data
            if changed { data = merged }
            if changed || lastSynced.map({ Date().timeIntervalSince($0) > 60 }) ?? true { lastSynced = Date() }
            let first = !sharedLoaded
            sharedLoaded = true
            set(\.fileState, .ready)
            if first || waitingToShare { scheduleSave() }
        case .damaged(let raw):
            // Never written over blind: its bytes are parked (once per content), and a person decides.
            park(raw)
            if !sharedLoaded { set(\.fileState, .damaged) }
        case .unreadable:
            if !sharedLoaded { set(\.fileState, .waiting) }
        case .absent:
            if sharedLoaded { break }
            if !inCloud || isTestRun {
                sharedLoaded = true; set(\.fileState, .ready)
            } else if data.holdsNothing {
                // A device with nothing on it: "there is no file" is never decided by a timer or by iCloud's first
                // (often empty) answer. It stays "looking" until the file shows up — or the person says there is none.
                set(\.fileState, .looking)
            } else if watcher?.cloudListIsKnown == true || Date().timeIntervalSince(startedLooking) > 45 {
                // This device HOLDS records and iCloud lists no file: writing them cannot destroy anything.
                sharedLoaded = true; set(\.fileState, .ready)
                scheduleSave()
            } else {
                set(\.fileState, .looking)
            }
        }
        mergeConflictCopies()
        set(\.syncPlace, inCloud ? "iCloud" : "This device")
        tidy()
        refreshCopies()
        refreshCloudState()
    }

    /// The person says there is nothing from before (only offered after iCloud has had its time to answer).
    func startWithoutWaiting() {
        guard fileState == .looking else { return }
        sharedLoaded = true
        fileState = .ready
    }

    /// The shared file is damaged and the person chose to go on with what this device holds.
    func keepThisDevice() {
        guard fileState == .damaged else { return }
        sharedLoaded = true
        fileState = .ready
        saveNow()
    }

    /// Parks bytes that could not be read, once per content (named by their fingerprint, so they never pile up).
    private func park(_ raw: Data) {
        let url = copiesURL.appendingPathComponent("Could not be read " + Store.sha256(raw).prefix(8) + ".json")
        if !FileManager.default.fileExists(atPath: url.path) { try? raw.write(to: url, options: .atomic) }
    }

    /// Removed records lose their content after 30 days (the empty tombstone stays for good).
    private func tidy() {
        let t = DataGuard.blankOldTombstones(data)
        if t.changed { data = t.data; scheduleSave() }
    }

    /// One plain line for the first screen when something about saving needs saying; nil when all is well.
    var storageNotice: String? {
        switch fileState {
        case .looking: return "Looking for your logbook in iCloud …"
        case .waiting: return "Waiting for iCloud: your logbook is there but has not reached this device yet. What you change is kept here and joins it as soon as it can be read."
        case .damaged: return "The shared file could not be read. It is kept untouched under Settings › Safety copies. What you change is kept on this device until you have put a copy back."
        case .ready:
            if !inCloud && !isTestRun { return "Kept on this device only: iCloud Drive is not on for the app." }
            if accountChanged { return "This device changed its iCloud account. What was here from the other account is set aside and was not brought over." }
            if data.unreadableCount > 0 { return "\(Num.count(data.unreadableCount, "entry", "entries")) in the file could not be read. They stay in the file untouched and are not shown." }
            if waitingToShare { return "Changes are waiting to reach iCloud." }
            return nil
        }
    }

    var inCloud: Bool { dataURL.path.contains("Mobile Documents") }

    func refreshCloudState() {
        guard inCloud else { set(\.cloudState, "Not in iCloud — turn on iCloud Drive for the app on every device"); return }
        let keys: Set<URLResourceKey> = [.ubiquitousItemDownloadingStatusKey, .ubiquitousItemIsDownloadingKey, .ubiquitousItemIsUploadingKey,
                                         .ubiquitousItemIsUploadedKey, .ubiquitousItemDownloadingErrorKey, .ubiquitousItemUploadingErrorKey]
        set(\.cloudState, Store.cloudWords(try? dataURL.resourceValues(forKeys: keys)))
    }
    private static func cloudWords(_ v: URLResourceValues?) -> String {
        guard let v else { return "No shared file yet" }
        if let e = v.ubiquitousItemUploadingError { return "The upload failed: \(e.localizedDescription)" }
        if let e = v.ubiquitousItemDownloadingError { return "The download failed: \(e.localizedDescription)" }
        if v.ubiquitousItemIsDownloading == true { return "Downloading…" }
        if v.ubiquitousItemIsUploading == true { return "Uploading…" }
        if let s = v.ubiquitousItemDownloadingStatus, s != .current { return "A newer version is waiting in iCloud" }
        if v.ubiquitousItemIsUploaded == false { return "Waiting to upload" }
        return "Up to date"
    }

    private var hasNewestVersion: Bool {
        guard inCloud, let v = try? dataURL.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey, .ubiquitousItemIsDownloadingKey]) else { return true }
        return v.ubiquitousItemIsDownloading != true && (v.ubiquitousItemDownloadingStatus ?? .current) == .current
    }

    /// When two devices write at the same moment, iCloud keeps one write as the file and sets the other aside
    /// as a "conflict copy" nobody sees. Every copy set aside is merged in here, then cleared.
    private func mergeConflictCopies() {
        guard !isTestRun, inCloud else { return }
        let copies = NSFileVersion.unresolvedConflictVersionsOfItem(at: dataURL) ?? []
        guard !copies.isEmpty else { return }
        var merged = 0
        for v in copies {
            // A copy that cannot be read NOW (not fetched yet) stays where it is — it is another device's save.
            guard let raw = try? Data(contentsOf: v.url) else { continue }
            if let other = try? JSONDecoder.app.decode(AppData.self, from: raw) {
                data = AppData.merged(data, other)
                merged += 1
            } else if !raw.isEmpty {
                park(raw)
            }
            v.isResolved = true
            try? v.remove()
        }
        if merged > 0 { conflictsMerged += merged; scheduleSave() }
    }

    /// Settings › Sync now (and every return to the app): fetch the newest version, merge it in, write the result back.
    func syncNow() {
        guard !syncing else { return }
        syncing = true
        Task { [weak self] in
            guard let self else { return }
            if inCloud {
                try? FileManager.default.startDownloadingUbiquitousItem(at: dataURL)
                for _ in 0..<20 where !hasNewestVersion {
                    refreshCloudState()
                    try? await Task.sleep(nanoseconds: 500_000_000)
                }
            }
            saveWork?.cancel()
            load()
            saveNow()
            lastSynced = Date()
            refreshCloudState()
            syncing = false
        }
    }

    func scheduleSave() {
        saveWork?.cancel()
        saveWork = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    /// Writes this device's own copy (always), then the shared file — merged with what is there, and never over a
    /// file that exists but could not be read.
    func saveNow() {
        data.savedAt = .stamp
        writeLocal()
        guard sharedLoaded else { waitingToShare = true; refreshCloudState(); return }
        // A file that holds nothing is never written: it could only ever replace something.
        guard !data.holdsNothing else { refreshCloudState(); return }
        // iCloud has a newer version that is not on this device yet: fetch it first, write afterwards.
        guard sharedIsLocal else {
            try? FileManager.default.startDownloadingUbiquitousItem(at: dataURL)
            waitingToShare = true; retrySoon(); refreshCloudState(); return
        }
        var toWrite = data
        var err: NSError?
        var problem: String?
        var held = false
        var blocked = false
        var written: String?
        let fm = FileManager.default
        coordinator.coordinate(writingItemAt: dataURL, options: .forMerging, error: &err) { url in
            if fm.fileExists(atPath: url.path) {
                guard let raw = try? Data(contentsOf: url) else { blocked = true; return }   // there, but not readable now
                if let onDisk = try? JSONDecoder.app.decode(AppData.self, from: raw) {
                    toWrite = AppData.merged(onDisk, toWrite)
                } else if !raw.isEmpty {
                    // Damaged since this device last read it. Its bytes are parked first; this device holds
                    // everything from its last good read, so writing is safe.
                    park(raw)
                }
            }
            // A file a newer version saved is never written by this older one.
            guard toWrite.format <= AppData.currentFormat else { held = true; return }
            do { try JSONEncoder.app.encode(toWrite).write(to: url, options: [.atomic, .completeFileProtectionUnlessOpen]); written = Store.signature(url) } catch { problem = error.localizedDescription }
        }
        if problem == nil, err == nil, let written { lastSeen = written }
        if let err { problem = err.localizedDescription }
        if blocked {
            // Not a failure to alarm anyone about: the change IS stored on this device.
            waitingToShare = true
            retrySoon()
            refreshCloudState()
            return
        }
        if held { data = toWrite; refreshCloudState(); return }
        if problem == nil { if toWrite != data { data = toWrite }; set(\.waitingToShare, false); writeLocal(); setAsideOfflineFile() } else { waitingToShare = true; retrySoon() }
        noteSave(problem)
        dailySafetyCopy()
        refreshCloudState()
    }

    private func writeLocal() {
        guard !isTestRun, !needsUpdate, localURL != dataURL, let bytes = try? JSONEncoder.app.encode(data) else { return }
        try? bytes.write(to: localURL, options: [.atomic, .completeFileProtectionUnlessOpen])
    }

    /// A file written while iCloud was off has now been merged into the shared file: it is kept as a named copy.
    private func setAsideOfflineFile() {
        let offline = localURL.deletingLastPathComponent().appendingPathComponent(Store.fileName)
        guard offline != dataURL, FileManager.default.fileExists(atPath: offline.path) else { return }
        try? FileManager.default.moveItem(at: offline, to: copiesURL.appendingPathComponent("Saved without iCloud " + Store.stamp() + ".json"))
    }

    private var retryWork: Task<Void, Never>?
    private func retrySoon() {
        retryWork?.cancel()
        retryWork = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 20_000_000_000)
            guard !Task.isCancelled else { return }
            self?.load()
            if self?.waitingToShare == true { self?.saveNow() }
        }
    }

    private func noteSave(_ problem: String?) {
        if isTestRun && ProcessInfo.processInfo.arguments.contains("-saveProblem") { return }
        if problem != nil, saveProblem == nil { showToast("Could not reach iCloud. Your changes are kept on this device.") }
        if saveProblem != problem { saveProblem = problem }
    }

    // MARK: Safety copies — each one is read back before it counts

    private func dailySafetyCopy() {
        let url = copiesURL.appendingPathComponent("Daily " + Day.today + ".json")
        guard !FileManager.default.fileExists(atPath: url.path), !data.isEmpty else { return }
        writeCopy(to: url)
    }

    @discardableResult
    func writeCopy(named: String? = nil, to target: URL? = nil) -> Bool {
        let url = target ?? copiesURL.appendingPathComponent((named ?? "Copy") + " " + Store.stamp() + ".json")
        guard !needsUpdate else { return false }
        guard let payload = try? JSONEncoder.app.encode(data) else { return false }
        try? payload.write(to: url, options: .atomic)
        // Proved: read back, decoded, and the same number of every kind of record.
        guard let back = try? Data(contentsOf: url), let decoded = try? JSONDecoder.app.decode(AppData.self, from: back), decoded.counts == data.counts else {
            try? FileManager.default.removeItem(at: url)
            return false
        }
        pruneCopies()
        refreshCopies()
        return true
    }

    /// "2026-11-09T13.07.08" — a moment that is safe in a file name.
    static func stamp() -> String {
        Date().formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false)).replacingOccurrences(of: ":", with: ".")
    }

    /// Daily copies: keep 60. Named copies ("Before putting back"): keep all.
    private func pruneCopies() {
        let all = (try? FileManager.default.contentsOfDirectory(at: copiesURL, includingPropertiesForKeys: nil)) ?? []
        let old = all.filter { $0.lastPathComponent.hasPrefix("Daily ") }.sorted { $0.lastPathComponent > $1.lastPathComponent }.dropFirst(60)
        for u in old { try? FileManager.default.removeItem(at: u) }
    }

    func refreshCopies() {
        set(\.safetyCopies, ((try? FileManager.default.contentsOfDirectory(at: copiesURL, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [])
            .filter { $0.pathExtension == "json" }
            .sorted { (mod($0) ?? .distantPast) > (mod($1) ?? .distantPast) })
    }
    func mod(_ u: URL) -> Date? { (try? u.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate }

    func peek(_ url: URL) -> AppData? {
        (try? Data(contentsOf: url)).flatMap { try? JSONDecoder.app.decode(AppData.self, from: $0) }
    }

    /// Puts everything back as it was in the copy — after keeping a copy of now. The restored records are stamped
    /// "now" so they hold on every device; what exists now but not in the copy is removed with a tombstone.
    @discardableResult
    func restore(from url: URL) -> Bool {
        guard !needsUpdate, let incoming = peek(url) else { return false }
        if !data.isEmpty, !writeCopy(named: "Before putting back") {
            showToast("Could not keep a copy of now. Nothing was put back.")
            return false
        }
        let r = DataGuard.restored(copy: incoming, current: data, by: operatorName)
        data = r.data
        log(ChangeLine(by: operatorName, device: deviceName, kind: "Safety copy", recordID: url.lastPathComponent, action: "put back",
                       changes: ["copy: \(url.deletingPathExtension().lastPathComponent)", "records back: \(r.broughtBack)", "records made after the copy and removed: \(r.removed)"]))
        if fileState == .damaged { sharedLoaded = true; fileState = .ready }     // the person chose what the file shall hold
        saveNow()
        showToast(r.removed > 0 ? "Put back. \(r.removed) records made after the copy were removed." : "Put back.")
        return true
    }

    /// The proof: a fresh copy is written, read back byte for byte, decoded, and counted.
    func proveRestore() -> Bool {
        let url = copiesURL.appendingPathComponent("Proof " + Store.stamp() + ".json")
        guard writeCopy(to: url), let onDisk = try? Data(contentsOf: url), let expected = try? JSONEncoder.app.encode(data),
              let back = try? JSONDecoder.app.decode(AppData.self, from: onDisk) else { return false }
        let same = onDisk == expected && back.counts == data.counts && back.unreadableCount == data.unreadableCount
        if same { updateSettings { $0.lastRestoreProofAt = .stamp } }
        return same
    }

    // MARK: Records — one way in for every kind; every change goes to the log

    /// Who is at the keyboard on this device, for the log ("Erik").
    var operatorName: String { (data.diver(device.operatorID) ?? data.owner)?.firstName ?? "Unknown" }
    var deviceName: String {
        #if os(iOS)
        return UIDevice.current.name
        #else
        return Host.current().localizedName ?? "Mac"
        #endif
    }

    /// Saves a record (new or changed): stamps it, writes the log line, saves.
    @discardableResult
    func put<T: Record>(_ record: T, in path: WritableKeyPath<AppData, [T]>, action: String? = nil) -> Bool {
        guard !needsUpdate else { showToast("Update this device first."); return false }
        var r = record
        // A dive or session keeps its place's NAME too, so it still reads right if the dive site is ever removed.
        if var d = r as? Dive, let s = data.site(d.siteID), !s.name.isEmpty, d.siteName != s.name { d.siteName = s.name; if let x = d as? T { r = x } }
        if var f = r as? FreeSession, let s = data.site(f.siteID), !s.name.isEmpty, f.siteName != s.name { f.siteName = s.name; if let x = f as? T { r = x } }
        let now = Date.stamp
        let before = data[keyPath: path].first { $0.id == r.id }
        // Someone else changed this record while it was open in a form here. This version is saved (it is what
        // the person at this device just chose); the other one is in the log as "before".
        if let before, before.meta.modifiedAt > record.meta.modifiedAt, before.meta.modifiedAt.timeIntervalSince(record.meta.modifiedAt) > 1, action == nil {
            showToast("This was changed on another device while you edited. Your version is saved; the other one is in the change log.")
        }
        r.meta.modifiedAt = now
        r.meta.changedBy = operatorName
        if before == nil, r.meta.createdAt == .distantPast { r.meta.createdAt = now }
        if let i = data[keyPath: path].firstIndex(where: { $0.id == r.id }) { data[keyPath: path][i] = r } else { data[keyPath: path].append(r) }
        log(ChangeLog.line(before: before, after: r, action: action, by: operatorName, device: deviceName, now: now))
        data.savedAt = now
        scheduleSave()
        return true
    }

    /// Many records at once (an import): one save, one log line each.
    func putAll<T: Record>(_ records: [T], in path: WritableKeyPath<AppData, [T]>, action: String = "imported") {
        guard !needsUpdate, !records.isEmpty else { return }
        let now = Date.stamp
        var lines: [ChangeLine] = []
        var index: [String: Int] = [:]
        for (i, r) in data[keyPath: path].enumerated() { index[r.id] = i }
        for record in records {
            var r = record
            r.meta.modifiedAt = now
            r.meta.changedBy = operatorName
            if r.meta.createdAt == .distantPast { r.meta.createdAt = now }
            let before = index[r.id].map { data[keyPath: path][$0] }
            if let i = index[r.id] { data[keyPath: path][i] = r } else { index[r.id] = data[keyPath: path].count; data[keyPath: path].append(r) }
            if let l = ChangeLog.line(before: before, after: r, action: before == nil ? action : nil, by: operatorName, device: deviceName, now: now) { lines.append(l) }
        }
        log(lines)
        data.savedAt = now
        scheduleSave()
    }

    /// Removes a record with a tombstone, so the removal reaches the other devices too. Undo puts it back.
    func remove<T: Record>(_ id: String, in path: WritableKeyPath<AppData, [T]>, undoWord: String? = nil) {
        guard !needsUpdate, let i = data[keyPath: path].firstIndex(where: { $0.id == id }) else { return }
        let before = data[keyPath: path][i]
        let now = Date.stamp
        // A dive site that leaves: its dives and sessions keep its name (older ones may not have it written down yet).
        if let site = before as? Site, !site.name.isEmpty {
            for j in data.dives.indices where data.dives[j].siteID == site.id && data.dives[j].siteName != site.name {
                data.dives[j].siteName = site.name; data.dives[j].meta.modifiedAt = now
            }
            for j in data.sessions.indices where data.sessions[j].siteID == site.id && data.sessions[j].siteName != site.name {
                data.sessions[j].siteName = site.name; data.sessions[j].meta.modifiedAt = now
            }
        }
        data[keyPath: path][i].meta.deletedAt = now
        data[keyPath: path][i].meta.modifiedAt = now
        data[keyPath: path][i].meta.changedBy = operatorName
        log(ChangeLog.line(before: before, after: data[keyPath: path][i], by: operatorName, device: deviceName, now: now))
        data.savedAt = now
        scheduleSave()
        if let undoWord {
            showToast("\(undoWord) removed") { [weak self] in
                var back = before; back.meta.deletedAt = nil
                self?.put(back, in: path, action: "put back")
            }
        }
    }

    /// A person has checked the best guesses of a record: the "to check" list is emptied.
    func markChecked<T: Record>(_ id: String, in path: WritableKeyPath<AppData, [T]>) {
        guard var r = data[keyPath: path].first(where: { $0.id == id }), !r.meta.toCheck.isEmpty else { return }
        r.meta.toCheck = []
        put(r, in: path, action: "checked")
    }

    func updateSettings(_ change: (inout AppSettings) -> Void) {
        guard !needsUpdate else { return }
        change(&data.settings)
        data.settings.modifiedAt = .stamp
        scheduleSave()
    }

    // MARK: Files (photos, scans, sketches, dive-computer files)

    /// Keeps the bytes as a file beside the records and returns the new file's id (nil when it could not be written).
    @discardableResult
    /// A video (or any big file) added from a file on disk: copied, its fingerprint read piece by piece.
    func addFile(copying source: URL, ext: String, kind: String, name: String = "", day: String = "") -> String? {
        guard !needsUpdate else { showToast("Update this device first."); return nil }
        guard let handle = try? FileHandle(forReadingFrom: source) else { return nil }
        defer { try? handle.close() }
        var hasher = SHA256(), size = 0
        while let chunk = try? handle.read(upToCount: 4 << 20), !chunk.isEmpty { hasher.update(data: chunk); size += chunk.count }
        var ref = FileRef()
        ref.meta = Meta(now: Date())
        ref.kind = kind; ref.ext = ext.lowercased(); ref.name = name; ref.day = day
        ref.bytes = size; ref.sha = hasher.finalize().map { String(format: "%02x", $0) }.joined()
        guard files.copy(from: source, to: ref.fileName) else { showToast("The file could not be kept."); return nil }
        put(ref, in: \.files)
        return ref.id
    }
    func addFile(_ bytes: Data, ext: String, kind: String, name: String = "", caption: String = "", day: String = "", drawingFileID: String = "") -> String? {
        guard !needsUpdate else { showToast("Update this device first."); return nil }
        var ref = FileRef()
        ref.meta = Meta(now: Date())
        ref.kind = kind; ref.ext = ext.lowercased(); ref.name = name; ref.caption = caption; ref.day = day
        ref.bytes = bytes.count; ref.sha = Store.sha256(bytes); ref.drawingFileID = drawingFileID
        guard files.write(bytes, to: ref.fileName) else { showToast("The file could not be kept."); return nil }
        put(ref, in: \.files)
        return ref.id
    }
    /// Replaces the bytes of a file the app itself made (a sketch drawn on again). Scans and computer files are never replaced.
    func replaceFile(_ id: String, with bytes: Data) {
        guard var ref = data.file(id), ["sketch", "drawing", "signature"].contains(ref.kind), files.write(bytes, to: ref.fileName) else { return }
        ref.bytes = bytes.count; ref.sha = Store.sha256(bytes)
        put(ref, in: \.files)
    }
    func fileURL(_ id: String) -> URL? { data.file(id).map { files.url($0.fileName) } }
    func fileData(_ id: String) -> Data? { data.file(id).flatMap { files.read($0.fileName) } }

    // MARK: The change log (one text file per device and month)

    /// The folder of this device's own copy (outside iCloud).
    var localCopyFolder: URL { localURL.deletingLastPathComponent() }

    /// A short id of this device that never changes — two devices must never write the same log file.
    private var deviceID: String {
        if let have = defaults.string(forKey: "deviceID") { return have }
        let made = String(UUID().uuidString.prefix(6)).lowercased()
        defaults.set(made, forKey: "deviceID")
        return made
    }

    /// Lines that could not be written yet (the file was out of reach); they go out with the next ones.
    private var heldLogLines: [ChangeLine] = []

    private func log(_ line: ChangeLine?) { if let line { log([line]) } }
    private func log(_ newLines: [ChangeLine]) {
        guard !isTestRun else { return }
        let lines = heldLogLines + newLines
        guard !lines.isEmpty else { return }
        let url = logURL.appendingPathComponent(ChangeLog.fileName(device: deviceName + " " + deviceID))
        let text = lines.compactMap { (try? JSONEncoder.line.encode($0)).flatMap { String(data: $0, encoding: .utf8) } }.joined(separator: "\n") + "\n"
        guard let bytes = text.data(using: .utf8) else { return }
        var written = false
        var err: NSError?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forMerging, error: &err) { u in
            if FileManager.default.fileExists(atPath: u.path) {
                // Only ever ADDED to. If it cannot be opened now, the lines wait.
                guard let h = try? FileHandle(forWritingTo: u) else { return }
                defer { try? h.close() }
                guard (try? h.seekToEnd()) != nil, (try? h.write(contentsOf: bytes)) != nil else { return }
                written = true
            } else {
                written = (try? bytes.write(to: u, options: [.withoutOverwriting, .completeFileProtectionUnlessOpen])) != nil
            }
        }
        heldLogLines = written ? [] : Array(lines.suffix(5000))
    }

    /// Every log line from every device, newest first. Read in the background by the screen that shows it.
    nonisolated func readLog(limit: Int = 2000) -> [ChangeLine] {
        let files = (try? FileManager.default.contentsOfDirectory(at: logURL, includingPropertiesForKeys: nil)) ?? []
        var out: [ChangeLine] = []
        for f in files where f.pathExtension == "jsonl" {
            guard let text = try? String(contentsOf: f, encoding: .utf8) else { continue }
            for l in text.split(separator: "\n") {
                if let line = try? JSONDecoder.app.decode(ChangeLine.self, from: Data(l.utf8)) { out.append(line) }
            }
        }
        return Array(out.sorted { $0.at > $1.at }.prefix(limit))
    }

    // MARK: The divers

    /// The diver this logbook belongs to on this device ("me").
    var me: Diver? { data.owner }
    /// The other diver (Anna's place), if there is one.
    var partner: Diver? { data.liveDivers.first { $0.id != me?.id } }
    func name(of diverID: String) -> String { data.diver(diverID)?.firstName ?? "" }

    /// The first start: the two divers are made once, with the names typed on the welcome page.
    func makeDivers(me: String, partner: String) {
        // Never while the shared file is still unknown, waiting or damaged: a second pair of divers would be made beside the real one.
        guard data.liveDivers.isEmpty, fileState == .ready else { return }
        var a = Diver(); a.name = me.trimmingCharacters(in: .whitespaces); a.isOwner = true; a.order = 0
        put(a, in: \.divers)
        let p = partner.trimmingCharacters(in: .whitespaces)
        if !p.isEmpty { var b = Diver(); b.name = p; b.order = 1; put(b, in: \.divers) }
        device.operatorID = a.id
    }

    // MARK: Toast

    func showToast(_ text: String, undo: (() -> Void)? = nil) {
        toastWork?.cancel()
        withAnimation { toast = Toast(text: text, undo: undo) }
        toastWork = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            guard !Task.isCancelled else { return }
            withAnimation { self?.toast = nil }
        }
    }
    func hideToast() { toastWork?.cancel(); withAnimation { toast = nil } }
}

struct Toast: Equatable, Identifiable {
    let id = UUID()
    let text: String
    let undo: (() -> Void)?
    static func == (a: Toast, b: Toast) -> Bool { a.id == b.id }
}

/// Tells the store when the shared file changes — written by another device through iCloud.
final class FileWatcher: NSObject, NSFilePresenter {
    let presentedItemURL: URL?
    let presentedItemOperationQueue = OperationQueue()
    private let changed: () -> Void
    private let query = NSMetadataQuery()
    /// True once iCloud has answered what exists in the app's folder.
    private(set) var cloudListIsKnown = false
    /// True when iCloud's list holds the file (whether or not it is on this device).
    private(set) var cloudHasFile = false

    init(url: URL, changed: @escaping () -> Void) {
        presentedItemURL = url
        self.changed = changed
        super.init()
        presentedItemOperationQueue.maxConcurrentOperationCount = 1
        NSFileCoordinator.addFilePresenter(self)
        if url.path.contains("Mobile Documents") {
            query.searchScopes = [NSMetadataQueryUbiquitousDataScope]
            query.predicate = NSPredicate(format: "%K == %@", NSMetadataItemFSNameKey, url.lastPathComponent)
            NotificationCenter.default.addObserver(self, selector: #selector(queryUpdated), name: .NSMetadataQueryDidUpdate, object: query)
            NotificationCenter.default.addObserver(self, selector: #selector(queryUpdated), name: .NSMetadataQueryDidFinishGathering, object: query)
            DispatchQueue.main.async { self.query.start() }
        }
    }
    deinit { NSFileCoordinator.removeFilePresenter(self); query.stop() }
    func presentedItemDidChange() { changed() }
    @objc private func queryUpdated() {
        cloudListIsKnown = true
        cloudHasFile = query.resultCount > 0
        if let url = presentedItemURL { try? FileManager.default.startDownloadingUbiquitousItem(at: url) }
        changed()
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.changed() }
    }
}

// MARK: - The files beside the records

/// The folder of photos, scans, sketches and dive-computer files. A file is written once and never changed
/// (only sketches the app itself made are drawn on again).
final class FilesFolder {
    let folder: URL
    init(folder: URL) {
        self.folder = folder
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }
    func url(_ fileName: String) -> URL { folder.appendingPathComponent(fileName) }

    /// A big file (a video) copied in from disk, never held in memory whole.
    func copy(from source: URL, to fileName: String) -> Bool {
        var ok = false
        var err: NSError?
        NSFileCoordinator().coordinate(writingItemAt: url(fileName), options: .forReplacing, error: &err) { u in
            try? FileManager.default.removeItem(at: u)
            ok = (try? FileManager.default.copyItem(at: source, to: u)) != nil
        }
        return ok && err == nil
    }
    func write(_ bytes: Data, to fileName: String) -> Bool {
        var ok = false
        var err: NSError?
        NSFileCoordinator().coordinate(writingItemAt: url(fileName), options: .forReplacing, error: &err) { u in
            ok = (try? bytes.write(to: u, options: .atomic)) != nil
        }
        return ok && err == nil
    }

    /// The bytes, or nil when the file is not on this device yet (iCloud is asked to fetch it).
    func read(_ fileName: String) -> Data? {
        let u = url(fileName)
        if !FileManager.default.fileExists(atPath: u.path) || isWaitingForCloud(fileName) {
            try? FileManager.default.startDownloadingUbiquitousItem(at: u)
        }
        return try? Data(contentsOf: u)
    }

    /// True when iCloud holds the file but its content is not on this device yet.
    func isWaitingForCloud(_ fileName: String) -> Bool {
        let u = url(fileName)
        guard u.path.contains("Mobile Documents") else { return false }
        if let v = try? u.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]), let s = v.ubiquitousItemDownloadingStatus { return s != .current }
        return FileManager.default.fileExists(atPath: folder.appendingPathComponent("." + fileName + ".icloud").path)
    }
}

// MARK: - Settings of this device only (never synced)

struct DeviceSettings: Codable, Equatable {
    /// Who uses the app on this device — written into the change log.
    var operatorID = ""
    /// The order of the tiles on the board, by tile key. Keys not listed come after, in their built-in order.
    var tileOrder: [String] = []
    /// Tiles taken off the board on this device.
    var hiddenTiles: [String] = []
    /// The logbook section last open: "scuba" or "free".
    var lastSection = "scuba"

    private static let key = "deviceSettings"
    static func load(from defaults: UserDefaults = .standard) -> DeviceSettings {
        guard let raw = defaults.data(forKey: key), let s = try? JSONDecoder().decode(DeviceSettings.self, from: raw) else { return DeviceSettings() }
        return s
    }
    func save(to defaults: UserDefaults = .standard) {
        if let raw = try? JSONEncoder().encode(self) { defaults.set(raw, forKey: DeviceSettings.key) }
    }
    init() {}
    enum CodingKeys: String, CodingKey { case operatorID, tileOrder, hiddenTiles, lastSection }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        operatorID = try c.get(.operatorID, ""); tileOrder = try c.get(.tileOrder, []); hiddenTiles = try c.get(.hiddenTiles, []); lastSection = try c.get(.lastSection, "scuba")
    }
}
