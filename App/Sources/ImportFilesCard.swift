import SwiftUI
import DiveCore
import UniformTypeIdentifiers

/// Import files in the app's own record format: waiting in the Import folder, or chosen.
struct ImportFilesCard: View {
    @EnvironmentObject var store: Store
    @Binding var history: [ImportHistoryEntry]
    @State private var items: [Item] = []
    @State private var picking = false
    @State private var summary: String?
    @State private var looking = false
    /// "Look in the folder" pressed while a look is still running: look once more afterwards instead of reading twice at once.
    @State private var lookAgain = false
    @State private var moving = false

    struct Item: Identifiable {
        let id: String
        let name: String
        let size: Int
        let sha: String
        /// When the file was last changed: a changed file is read again.
        var changedAt: Date? = nil
        var file: AppData?
        var plan: ImportPlan?
        /// "<file name> files" beside the file: the bytes of its scans and pictures, when it has them.
        var bytesFolder: URL? = nil
    }

    var body: some View {
        Card {
            Heading("Files to import", symbol: "square.and.arrow.down.fill")
            Text("Files in the Import folder next to the app's data show up here. Nothing changes until you press Import, and the file itself is kept.")
                .font(.footnote).foregroundStyle(Look.quiet)
            if let summary {
                Text(summary).font(.subheadline).padding(.horizontal, 8).padding(.vertical, 4).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Look.field, in: RoundedRectangle(cornerRadius: 8)).accessibilityIdentifier("import.file.summary")
            }
            ForEach(items) { item in row(item) }
            if items.isEmpty && !looking { Text("No files are waiting in the Import folder.").font(.subheadline).foregroundStyle(Look.quiet).accessibilityIdentifier("import.file.none") }
            HStack(spacing: 8) {
                Button { picking = true } label: { Label("Choose a file…", systemImage: "doc.badge.plus").frame(maxWidth: .infinity) }
                    .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("import.file.choose")
                Button { Task { await refresh() } } label: { Label("Look in the folder", systemImage: "arrow.clockwise").frame(maxWidth: .infinity) }
                    .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("import.file.refresh")
            }
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.json], allowsMultipleSelection: true) { r in
            if case .success(let urls) = r { Task { await add(urls) } }
        }
        .task { await refresh() }
    }

    @ViewBuilder private func row(_ item: Item) -> some View {
        let last = ImportHistory.lastImport(of: item.name, size: item.size, sha: item.sha, kind: "file", in: history)
        HStack(alignment: .top, spacing: 8) {
        IconBadge(symbol: "doc.text.fill", tint: .lime, size: 36)
        VStack(alignment: .leading, spacing: 4) {
            Text(item.name).font(.headline).foregroundStyle(Tint.lime.color)
            if let plan = item.plan {
                Text("Inside: \(plan.inside)").font(.subheadline)
                Text(ImportPlanner.preview(plan.total)).font(.subheadline).foregroundStyle(Look.quiet)
                if let last { Text("Imported \(Day.shown(Day.text(last.at))). \(last.summary)").font(.footnote).foregroundStyle(Look.quiet) }
                if plan.writes > 0 && store.data.owner == nil {
                    // A file from outside names "the owner" and "the partner"; without divers here, its dives would belong to nobody.
                    Label("Start your logbook first (Board › start here): the dives in this file need you and your partner.", systemImage: "person.badge.plus")
                        .font(.footnote).foregroundStyle(Tint.amber.color)
                        .accessibilityIdentifier("import.file.needsDivers")
                } else if plan.writes > 0 {
                    Button(last == nil ? "Import" : "Import again") { run(item) }
                        .disabled(moving)
                        .buttonStyle(last == nil ? AnyButtonStyle(MainButtonStyle()) : AnyButtonStyle(SmallButtonStyle()))
                        .accessibilityIdentifier("import.file.run")
                    if moving {
                        Label("Bringing in the scans and pictures… big files may first come down from iCloud.", systemImage: "arrow.down.circle")
                            .font(.footnote).foregroundStyle(Look.quiet).accessibilityIdentifier("import.file.moving")
                    }
                } else {
                    Text("Nothing new to bring in from this file.").font(.footnote).foregroundStyle(Look.quiet)
                }
            } else {
                Text("This file is not in the app's own format, so nothing was read from it.").font(.subheadline).foregroundStyle(Look.quiet)
            }
        }
        }
        .padding(.horizontal, 8).padding(.vertical, 4).frame(maxWidth: .infinity, alignment: .leading)
        .background(Look.field, in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .contain)
    }

    private func refresh() async {
        // One look at a time: two looks running together each added the same files, so every file showed twice.
        if looking { lookAgain = true; return }
        looking = true; defer { looking = false }
        repeat {
            lookAgain = false
            let folder = ImportIO.folder(store)
            let urls = await Task.detached { ImportIO.waiting(in: folder) }.value
            let keep = Set(urls.map(Self.key))
            let inFolder = Self.key(folder) + "/"
            items.removeAll { $0.id.hasPrefix(inFolder) && !keep.contains($0.id) }
            await add(urls)
        } while lookAgain
    }

    /// One spelling per file (the picker and the folder can name the same file by two paths), so it is listed once.
    nonisolated static func key(_ url: URL) -> String { url.standardizedFileURL.resolvingSymlinksInPath().path }

    private func add(_ urls: [URL]) async {
        let here = store.data
        for url in urls {
            // Listed already: read again only when the file changed since (size or date), so a new version is never missed.
            let attrs = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
            let id = Self.key(url)
            // A changed file keeps its row while it is read again; ImportList.put then replaces that row in place.
            if let known = items.first(where: { $0.id == id }),
               known.size == (attrs?.fileSize ?? known.size) && known.changedAt == attrs?.contentModificationDate { continue }
            let changedAt = attrs?.contentModificationDate
            let item = await Task.detached(priority: .userInitiated) { () -> Item in
                let bytes = ImportIO.read(url) ?? Data()
                let file = ImportPlanner.read(bytes)
                let folderURL = URL(fileURLWithPath: url.deletingPathExtension().path + " files", isDirectory: true)
                var isDir: ObjCBool = false
                let hasFolder = FileManager.default.fileExists(atPath: folderURL.path, isDirectory: &isDir) && isDir.boolValue
                let plan = file.map { ImportPlanner.plan(file: $0, here: here, fileName: url.lastPathComponent, mark: "preview", withFiles: hasFolder) }
                return Item(id: id, name: url.lastPathComponent, size: bytes.count, sha: ImportHistory.fingerprint(bytes), changedAt: changedAt, file: file, plan: plan,
                            bytesFolder: hasFolder ? folderURL : nil)
            }.value
            items = ImportList.put(item, into: items)
        }
    }

    private func run(_ item: Item) {
        guard let file = item.file else { return }
        let mark = ImportPlanner.runMark()
        // Decided again now, against what is here at this moment.
        var plan = ImportPlanner.plan(file: file, here: store.data, fileName: item.name, mark: mark, withFiles: item.bytesFolder != nil)
        guard let src = item.bytesFolder, !plan.toWrite.files.isEmpty else { finish(item, file, plan, mark); return }
        let refs = plan.toWrite.files
        let names = refs.map(\.fileName)
        let targets = names.map { store.files.url($0) }
        let waiting = names.map { store.files.isWaitingForCloud($0) }
        moving = true
        let planned = plan
        Task {
            // Off the main thread: big scans may first come down from iCloud.
            let ok = await Task.detached { Self.bringBytes(names: names, targets: targets, waiting: waiting, from: src) }.value
            var done = planned
            done.toWrite.files = zip(refs, ok).filter { $0.1 }.map { $0.0 }
            done.dropFiles(ok.filter { !$0 }.count)
            moving = false
            finish(item, file, done, mark)
        }
    }

    /// For each file entry: true when its bytes are in the Files folder afterwards. Already there (or on its way from iCloud) = kept;
    /// otherwise moved (coordinated) from the "<file name> files" folder. A missing file or an unsafe name = false, left out.
    nonisolated static func bringBytes(names: [String], targets: [URL], waiting: [Bool], from src: URL) -> [Bool] {
        let fm = FileManager.default
        return names.indices.map { i in
            let name = names[i], target = targets[i]
            guard !name.isEmpty, !name.contains("/"), !name.hasPrefix(".") else { return false }
            if waiting[i] || fm.fileExists(atPath: target.path) { return true }
            let from = src.appendingPathComponent(name)
            let placeholder = src.appendingPathComponent("." + name + ".icloud")
            guard fm.fileExists(atPath: from.path) || fm.fileExists(atPath: placeholder.path) else { return false }
            let co = NSFileCoordinator()
            var err: NSError?
            // A coordinated read waits until iCloud has brought the file down.
            try? fm.startDownloadingUbiquitousItem(at: from)
            co.coordinate(readingItemAt: from, options: [], error: &err) { _ in }
            var done = false
            co.coordinate(writingItemAt: from, options: .forMoving, writingItemAt: target, options: .forReplacing, error: &err) { a, b in
                // Moved, not copied: the Import folder sits in the same iCloud folder, so big scans are stored once.
                if (try? fm.moveItem(at: a, to: b)) != nil { co.item(at: a, didMoveTo: b); done = true }
                else { done = (try? fm.copyItem(at: a, to: b)) != nil }
            }
            return done
        }
    }

    private func finish(_ item: Item, _ file: AppData, _ plan: ImportPlan, _ mark: String) {
        store.putPlan(plan)
        let words = ImportPlanner.summary(plan.total)
        summary = "\(item.name): \(words)"
        let entry = ImportHistoryEntry(name: item.name, size: item.size, sha: item.sha, at: Date(), kind: "file", mark: mark,
                                       added: plan.total.new, kept: plan.total.kept, skipped: plan.total.skipped, summary: words)
        ImportIO.remember(entry, store)
        history = ImportIO.history(store)
        if let i = items.firstIndex(where: { $0.id == item.id }) {
            items[i].plan = ImportPlanner.plan(file: file, here: store.data, fileName: item.name, mark: "preview", withFiles: item.bytesFolder != nil)
        }
    }
}

/// So a button style can be chosen at run time.
struct AnyButtonStyle: ButtonStyle {
    private let make: (Configuration) -> AnyView
    init<S: ButtonStyle>(_ style: S) { make = { AnyView(style.makeBody(configuration: $0)) } }
    func makeBody(configuration: Configuration) -> some View { make(configuration) }
}

/// "Earlier imports" with their counts.
struct ImportHistoryCard: View {
    let history: [ImportHistoryEntry]
    var body: some View {
        Card {
            Heading("Earlier imports", symbol: "clock.arrow.circlepath")
            if history.isEmpty {
                Text("Nothing has been imported yet.").font(.subheadline).foregroundStyle(Look.quiet)
            }
            ForEach(ImportHistory.newestFirst(history)) { e in
                HStack(alignment: .top, spacing: 8) {
                    IconBadge(symbol: look(e.kind).symbol, tint: look(e.kind).tint, size: 34)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(e.name).font(.subheadline.weight(.semibold)).foregroundStyle(look(e.kind).tint.color)
                        Text("\(Day.shown(Day.text(e.at))) · \(kind(e.kind))").font(.footnote).foregroundStyle(Look.quiet)
                        Text(e.summary).font(.footnote)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .accessibilityIdentifier("import.history")
    }
    /// One colour per kind of import: record files lime, dive computers periwinkle, AMS Apnea pink.
    private func look(_ k: String) -> (symbol: String, tint: Tint) {
        k == "computer" ? ("applewatch", .periwinkle) : (k == "apnea" ? ("lungs.fill", .pink) : ("doc.text.fill", .lime))
    }
    private func kind(_ k: String) -> String { k == "computer" ? "dive computer files" : (k == "apnea" ? "AMS Apnea sessions" : "import file") }
}
