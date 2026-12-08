import SwiftUI
import DiveCore
import UniformTypeIdentifiers
import CryptoKit

/// Dive-computer files (UDDF, Shearwater CSV): every computer dive is joined to its logbook dive, and a person confirms.
struct ImportComputerCard: View {
    @EnvironmentObject var store: Store
    @Binding var history: [ImportHistoryEntry]
    @State private var picking = false
    @State private var files: [Loaded] = []
    @State private var diverID = ""
    @State private var proposals: [Proposal] = []
    @State private var choices: [String: Choice] = [:]
    @State private var summary: String?
    @State private var unreadable: [String] = []

    struct Loaded: Identifiable {
        let id = UUID()
        let name: String
        let bytes: Data
        let sha: String
        let dives: [ComputerDive]
    }
    struct Proposal: Identifiable {
        let id: String
        let file: Int
        let dive: ComputerDive
        let result: JoinResult
        let joinedAlready: Bool
        var candidates: [String] { switch result { case .match(let d): [d]; case .ambiguous(let l): l; case .none: [] } }
    }
    enum Choice: Equatable { case join(String), newDive, leaveOut }

    var body: some View {
        Card {
            Heading("Dive computer files", symbol: "applewatch")
            Text("Add UDDF files, Shearwater XML files or a Shearwater Cloud CSV. Each computer dive is matched to your logbook dive by day and time; you confirm below. The file is kept with the dive, and only empty fields are filled.")
                .font(.footnote).foregroundStyle(Look.quiet)
            Text("From Shearwater Cloud (Teric, Perdix, Petrel): open the dive log, select the dives, choose Export, then UDDF, XML or CSV, and add the file here. The database (.db) file is not read.")
                .font(.footnote).foregroundStyle(Look.quiet).accessibilityIdentifier("import.shearwaterHelp")
            if let summary { Text(summary).font(.subheadline).accessibilityIdentifier("import.computer.summary") }
            ForEach(unreadable, id: \.self) { Text("\($0): This file could not be read. Send it to the developer so the reader can learn it.").font(.subheadline).foregroundStyle(Look.quiet) }
            if let partner = store.partner, let me = store.me {
                Picker("Whose dives", selection: $diverID) { Text(me.firstName).tag(me.id); Text(partner.firstName).tag(partner.id) }
                    .pickerStyle(.segmented).accessibilityIdentifier("import.computer.diver")
            }
            if !proposals.isEmpty {
                Text("Tap the choice on a line to change it.").font(.footnote).foregroundStyle(Look.quiet)
                ForEach(proposals) { p in row(p) }
                let n = proposals.filter { active($0) }.count
                Button("Add \(Num.count(n, "dive", "dives")) to the logbook") { confirm() }
                    .buttonStyle(MainButtonStyle()).disabled(n == 0).accessibilityIdentifier("import.computer.confirm")
            }
            Button { picking = true } label: { Label("Add dive computer files", systemImage: "plus") }
                .buttonStyle(proposals.isEmpty ? AnyButtonStyle(MainButtonStyle()) : AnyButtonStyle(SmallButtonStyle())).accessibilityIdentifier("import.computer.add")
            #if os(macOS)
            Text("You can also drop files on this card.").font(.footnote).foregroundStyle(Look.quiet)
            #endif
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.data], allowsMultipleSelection: true) { r in
            if case .success(let urls) = r { Task { await load(urls) } }
        }
        #if os(macOS)
        .dropDestination(for: URL.self) { urls, _ in Task { await load(urls) }; return true }
        #endif
        .onAppear { if diverID.isEmpty { diverID = store.me?.id ?? "" } }
        .onChange(of: diverID) { _, _ in Task { await propose() } }
    }

    private func active(_ p: Proposal) -> Bool { !p.joinedAlready && (choices[p.id] ?? .leaveOut) != .leaveOut }

    @ViewBuilder private func row(_ p: Proposal) -> some View {
        let current = choices[p.id] ?? .leaveOut
        HStack(alignment: .top, spacing: 8) {
        IconBadge(symbol: "applewatch", tint: .periwinkle, size: 36)
        VStack(alignment: .leading, spacing: 4) {
            Text(ComputerFill.line(p.dive)).font(.subheadline.weight(.semibold)).foregroundStyle(Tint.periwinkle.color)
            if p.dive.dateGuessed { Text("The file writes the date with numbers only; it was read as month/day. Check the day.").font(.footnote).foregroundStyle(Look.quiet) }
            if p.joinedAlready {
                Text("Already joined to a dive.").font(.footnote).foregroundStyle(Look.quiet)
            } else {
                if case .ambiguous = p.result { Text("More than one dive fits equally well. Choose one.").font(.footnote).foregroundStyle(Look.quiet) }
                Menu {
                    ForEach(p.candidates, id: \.self) { id in
                        Button("Join to \(label(id))") { choices[p.id] = .join(id) }
                    }
                    Button("Make a new dive from it") { choices[p.id] = .newDive }
                    Button("Leave it out") { choices[p.id] = .leaveOut }
                } label: {
                    Label(words(current), systemImage: symbol(current)).font(.subheadline.weight(.semibold)).frame(minHeight: 36, alignment: .leading)
                }
                .accessibilityIdentifier("import.computer.choice")
                if current == .newDive { ToCheckMark() }
            }
        }
        }
        .padding(.horizontal, 8).padding(.vertical, 4).frame(maxWidth: .infinity, alignment: .leading).background(Look.field, in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .contain)
    }

    private func words(_ c: Choice) -> String {
        switch c {
        case .join(let id): "→ \(label(id))"
        case .newDive: "Make a new dive from it"
        case .leaveOut: "No match yet: choose"
        }
    }
    private func symbol(_ c: Choice) -> String {
        switch c { case .join: "link"; case .newDive: "plus.circle"; case .leaveOut: "ellipsis.circle" }
    }
    /// "Dive 2 379, Ekenäs wreck".
    private func label(_ id: String) -> String {
        guard let d = store.data.dive(id) else { return "a dive" }
        let n = store.data.part(d, diverID)?.number ?? ""
        let num = Int(n).map { Num.grouped($0) } ?? n
        var s = num.isEmpty ? "Dive of \(Day.shown(d.day))\(d.timeIn.isEmpty ? "" : " " + d.timeIn)" : "Dive \(num)"
        let place = store.data.placeName(d)
        if !place.isEmpty { s += ", \(place)" }
        return s
    }

    // MARK: Loading and proposing

    private func load(_ urls: [URL]) async {
        summary = nil
        for url in urls {
            let loaded = await Task.detached(priority: .userInitiated) { () -> Loaded? in
                guard let bytes = ImportIO.read(url) else { return nil }
                return Loaded(name: url.lastPathComponent, bytes: bytes, sha: SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined(), dives: ComputerFile.parse(bytes, fileName: url.lastPathComponent))
            }.value
            guard let loaded else { unreadable.append(url.lastPathComponent); continue }
            if loaded.dives.isEmpty { unreadable.append(loaded.name) }
            else if !files.contains(where: { $0.sha == loaded.sha }) { files.append(loaded) }
        }
        await propose()
    }

    private func propose() async {
        let data = store.data, who = diverID.isEmpty ? (store.me?.id ?? "") : diverID, loaded = files
        let made = await Task.detached(priority: .userInitiated) { () -> [Proposal] in
            var out: [Proposal] = [], taken = Set<String>()
            for (fi, f) in loaded.enumerated() {
                let stored = data.files.first { $0.kind == "computer" && $0.sha == f.sha && !$0.isRemoved }?.id
                for d in f.dives.sorted(by: { ($0.day, $0.time) < ($1.day, $1.time) }) {
                    let r = DiveJoin.propose(d, diverID: who, in: data, taken: taken)
                    var already = false
                    if case .match(let id) = r {
                        taken.insert(id)
                        if let stored, let part = data.dive(id)?.parts.first(where: { $0.diverID == who }) {
                            already = part.computerFileIDs.contains { ImportFileRef.fileID(of: $0) == stored && ImportFileRef.index(of: $0) == d.index }
                        }
                    }
                    out.append(Proposal(id: "\(f.sha)#\(d.index)", file: fi, dive: d, result: r, joinedAlready: already))
                }
            }
            return out
        }.value
        proposals = made
        var next: [String: Choice] = [:]
        for p in made {
            if case .match(let id) = p.result { next[p.id] = .join(id) }
            else if case .none = p.result { next[p.id] = .leaveOut }
            else { next[p.id] = .leaveOut }
        }
        choices = next
    }

    // MARK: Confirming

    private func confirm() {
        let who = diverID.isEmpty ? (store.me?.id ?? "") : diverID
        var joined = 0, made = 0, failed = 0
        let now = Date()
        for (fi, f) in files.enumerated() {
            let chosen = proposals.filter { $0.file == fi && active($0) }
            guard !chosen.isEmpty else { continue }
            let isXML = f.bytes.first(where: { $0 > 0x20 && $0 != 0xEF && $0 != 0xBB && $0 != 0xBF }) == UInt8(ascii: "<") || f.bytes.starts(with: [0xFF, 0xFE])
            let ext = !isXML ? "csv" : (String(decoding: f.bytes.prefix(200_000), as: UTF8.self).contains("<diveLog") ? "xml" : "uddf")
            let known = store.data.files.first { $0.kind == "computer" && $0.sha == f.sha && !$0.isRemoved }?.id
            guard let fileID = known ?? store.addFile(f.bytes, ext: ext, kind: "computer", name: f.name, day: f.dives.first?.day ?? "") else { failed += chosen.count; continue }
            for p in chosen {
                let ref = ImportFileRef.make(fileID: fileID, index: p.dive.index, fileHasSeveral: f.dives.count > 1)
                switch choices[p.id] ?? .leaveOut {
                case .join(let id):
                    guard var d = store.data.dive(id) else { failed += 1; continue }
                    if ComputerFill.apply(p.dive, to: &d, diverID: who, fileRef: ref) { store.put(d, in: \.dives, action: "joined computer file"); joined += 1 }
                case .newDive:
                    store.put(ComputerFill.newDive(from: p.dive, diverID: who, fileRef: ref, origin: ext == "uddf" ? "uddf" : "shearwater", now: now), in: \.dives, action: "imported")
                    made += 1
                case .leaveOut: break
                }
            }
        }
        var parts: [String] = []
        if joined > 0 { parts.append("Joined \(Num.count(joined, "dive", "dives")) to their file.") }
        if made > 0 { parts.append("Made \(made) new \(made == 1 ? "dive" : "dives") to check.") }
        let left = proposals.filter { !active($0) && !$0.joinedAlready }.count
        if left > 0 { parts.append("\(left) left out.") }
        if failed > 0 { parts.append("\(failed) could not be added.") }
        let words = parts.isEmpty ? "Nothing was added." : parts.joined(separator: " ")
        summary = words
        let mark = ImportPlanner.runMark(now)
        for f in files where proposals.contains(where: { $0.file == files.firstIndex(where: { $0.id == f.id }) && active($0) }) {
            ImportIO.remember(ImportHistoryEntry(name: f.name, size: f.bytes.count, sha: f.sha, at: now, kind: "computer", mark: mark, added: made, kept: left, skipped: failed, summary: words), store)
        }
        history = ImportIO.history(store)
        files = []; proposals = []; choices = [:]; unreadable = []
    }
}
