import SwiftUI
import DiveCore
import UniformTypeIdentifiers

/// The owner's own apnea app: its backup file holds static sessions that become freediving sessions here.
struct ImportApneaCard: View {
    @EnvironmentObject var store: Store
    @Binding var history: [ImportHistoryEntry]
    @State private var picking = false
    @State private var backup: ApneaBackup?
    @State private var fileName = ""
    @State private var size = 0
    @State private var sha = ""
    @State private var personID = ""
    @State private var diverID = ""
    @State private var summary: String?
    @State private var problem: String?

    var body: some View {
        Card {
            Heading("AMS Apnea sessions", symbol: "lungs.fill")
            Text("Choose the backup file of your AMS Apnea app. Each static session comes in with its holds. The same backup can be imported again: nothing is added twice.")
                .font(.footnote).foregroundStyle(Look.quiet)
            if let summary { Text(summary).font(.subheadline).accessibilityIdentifier("import.apnea.summary") }
            if let problem { Text(problem).font(.subheadline).foregroundStyle(Look.quiet) }
            if let backup { preview(backup) }
            Button { picking = true } label: { Label("Import AMS Apnea sessions", systemImage: "square.and.arrow.down") }
                .buttonStyle(backup == nil ? AnyButtonStyle(MainButtonStyle()) : AnyButtonStyle(SmallButtonStyle()))
                .accessibilityIdentifier("import.apnea.choose")
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.json], allowsMultipleSelection: false) { r in
            if case .success(let urls) = r, let url = urls.first { Task { await load(url) } }
        }
    }

    @ViewBuilder private func preview(_ b: ApneaBackup) -> some View {
        let result = sessions(b)
        let plan = ImportPlanner.plan(file: file(result.sessions), here: store.data, fileName: "AMS Apnea", mark: "preview")
        HStack(alignment: .top, spacing: 8) {
        IconBadge(symbol: "lungs.fill", tint: .pink, size: 36)
        VStack(alignment: .leading, spacing: 6) {
            Text(fileName).font(.headline).foregroundStyle(Tint.pink.color)
            if b.people.count > 1 {
                Picker("Whose sessions in the backup", selection: $personID) { ForEach(b.people) { Text("\($0.name) (\($0.sessions))").tag($0.id) } }
            }
            if let partner = store.partner, let me = store.me {
                Picker("Whose sessions are they", selection: $diverID) { Text(me.firstName).tag(me.id); Text(partner.firstName).tag(partner.id) }.pickerStyle(.segmented)
            }
            let holds = result.sessions.reduce(0) { $0 + $1.dives.count }
            Text("\(Num.count(result.sessions.count, "static session", "static sessions")) with \(Num.count(holds, "hold", "holds"))").font(.subheadline)
            Text(ImportPlanner.preview(plan.total) + (result.skipped > 0 ? " · \(result.skipped) without a hold left out" : "")).font(.subheadline).foregroundStyle(Look.quiet)
            if plan.writes > 0 {
                Button("Import \(Num.count(plan.writes, "session", "sessions"))") { run(b, result.skipped) }
                    .buttonStyle(MainButtonStyle()).accessibilityIdentifier("import.apnea.run")
            }
        }
        }
        .padding(.horizontal, 8).padding(.vertical, 4).frame(maxWidth: .infinity, alignment: .leading).background(Look.field, in: RoundedRectangle(cornerRadius: 8))
    }

    private func sessions(_ b: ApneaBackup) -> (sessions: [FreeSession], skipped: Int) {
        b.sessions(of: personID, for: diverID.isEmpty ? (store.me?.id ?? "") : diverID)
    }
    private func file(_ s: [FreeSession]) -> AppData { var a = AppData(); a.sessions = s; return a }

    private func load(_ url: URL) async {
        summary = nil; problem = nil
        let loaded = await Task.detached(priority: .userInitiated) { () -> (ApneaBackup, Int, String)? in
            guard let bytes = ImportIO.read(url), let b = ApneaBackup.read(bytes) else { return nil }
            return (b, bytes.count, ImportHistory.fingerprint(bytes))
        }.value
        guard let (b, n, h) = loaded else { backup = nil; problem = "That file is not an AMS Apnea backup."; return }
        backup = b; fileName = url.lastPathComponent; size = n; sha = h
        personID = b.people.max { $0.sessions < $1.sessions }?.id ?? ""
        diverID = store.me?.id ?? ""
    }

    private func run(_ b: ApneaBackup, _ left: Int) {
        let r = sessions(b)
        let mark = ImportPlanner.runMark()
        let plan = ImportPlanner.plan(file: file(r.sessions), here: store.data, fileName: "AMS Apnea", mark: mark)
        store.putPlan(plan)
        var words = ImportPlanner.summary(plan.total)
        if r.skipped > 0 { words += " \(r.skipped) without a hold left out." }
        summary = words
        ImportIO.remember(ImportHistoryEntry(name: fileName, size: size, sha: sha, at: Date(), kind: "apnea", mark: mark, added: plan.total.new,
                                             kept: plan.total.kept, skipped: plan.total.skipped + r.skipped, summary: words), store)
        history = ImportIO.history(store)
        backup = nil
    }
}
