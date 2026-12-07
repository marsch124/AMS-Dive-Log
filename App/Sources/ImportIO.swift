import SwiftUI
import DiveCore
import UniformTypeIdentifiers

/// Reading and remembering for the import screen: the Import folder, files a person chose, the list of earlier imports.
enum ImportIO {
    /// The `Import` folder beside the app's `Data` folder (the same parent: the iCloud container, or the local stand-in).
    @MainActor static func folder(_ store: Store) -> URL {
        let url = store.home.deletingLastPathComponent().appendingPathComponent("Import", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// Reads a file with the right permission and coordination (a file may be in iCloud or outside the app's folder).
    nonisolated static func read(_ url: URL) -> Data? {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        try? FileManager.default.startDownloadingUbiquitousItem(at: url)
        var result: Data?
        var err: NSError?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &err) { u in result = try? Data(contentsOf: u) }
        return err == nil ? result : nil
    }

    /// The .json files waiting in the Import folder (not hidden ones, not the app's own list of earlier imports).
    nonisolated static func waiting(in folder: URL) -> [URL] {
        let all = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.fileSizeKey], options: [.skipsHiddenFiles])) ?? []
        return all.filter { $0.pathExtension.lowercased() == "json" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    // MARK: Earlier imports — one small file beside the records (never inside the record file itself)

    @MainActor private static func historyURL(_ store: Store) -> URL { store.home.appendingPathComponent("Imports.json") }

    @MainActor static func history(_ store: Store) -> [ImportHistoryEntry] {
        guard let raw = read(historyURL(store)) else { return [] }
        return (try? JSONDecoder.app.decode([ImportHistoryEntry].self, from: raw)) ?? []
    }

    @MainActor static func remember(_ entry: ImportHistoryEntry, _ store: Store) {
        let all = ImportHistory.merged(history(store), [entry])
        guard let raw = try? JSONEncoder.app.encode(all) else { return }
        let url = historyURL(store)
        var err: NSError?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forReplacing, error: &err) { u in try? raw.write(to: u, options: .atomic) }
    }
}

extension Store {
    /// Puts every list of an import plan in, one save per list, as "imported".
    func putPlan(_ plan: ImportPlan) {
        struct Put: CollectionVisitor {
            let plan: ImportPlan; let store: Store
            mutating func visit<T: Record>(_ name: String, _ path: WritableKeyPath<AppData, [T]>) {
                MainActor.assumeIsolated { store.putAll(plan.toWrite[keyPath: path], in: path, action: "imported") }
            }
        }
        var v = Put(plan: plan, store: self)
        AppData.visit(&v)
    }
}
