import SwiftUI
import DiveCore

// 0.10, numbers lane: "Check one after another" — the dives with a best guess still to check, one at a time.

struct Numbers010CheckWalk: View {
    @EnvironmentObject var store: Store
    @State private var ids: [String] = []
    @State private var index = 0
    @State private var started = false
    @State private var changing: CheckEdit?
    @State private var checkedCount = 0

    var body: some View {
        Page {
            if !started {
                ProgressView().frame(maxWidth: .infinity)
            } else if ids.isEmpty {
                EmptyInvite(symbol: "checkmark.circle", title: "Nothing to check. Every best guess has been looked at.")
            } else if index >= ids.count {
                Card {
                    Heading("All looked at", symbol: "checkmark.circle.fill")
                    Text("You went through \(Num.count(ids.count, "dive", "dives")) and marked \(Num.grouped(checkedCount)) as checked.").font(.subheadline)
                    Text("Dives you skipped stay on the \"to check\" list.").font(.footnote).foregroundStyle(Look.quiet)
                }
                .accessibilityIdentifier("check.walk.done")
            } else {
                walkPage(ids[index])
            }
        }
        .part(.amber)
        .navigationTitle("To check")
        .task { if !started { ids = CheckWalk.queue(store.data); started = true } }
        .sheet(item: $changing) { e in DiveEditor(diveID: e.id).part(.amber) }
        .accessibilityIdentifier("check.walk")
    }

    @ViewBuilder private func walkPage(_ id: String) -> some View {
        if let d = store.data.dive(id) {
            let p = d.parts.first { $0.diverID == store.me?.id } ?? d.parts.first
            let number = LogbookRules.numberWords(written: p?.number ?? "", byDate: store.data.countByDate(of: p?.diverID ?? "")[d.id])
            Card {
                HStack {
                    Text(verbatim: CheckWalk.counter(index: index, of: ids.count)).font(.title3.weight(.bold)).foregroundStyle(Tint.amber.color)
                        .accessibilityIdentifier("check.walk.counter")
                    Spacer(minLength: 0)
                    Text("Check one after another").font(.footnote).foregroundStyle(Look.quiet)
                }
                Text(verbatim: "Dive \(number)").font(.headline)
                FactGrid {
                    Fact("Day", d.day.isEmpty ? "not known" : Day.shown(d.day))
                    Fact("Place", store.data.placeName(d).isEmpty ? "not said" : store.data.placeName(d))
                    Fact("Max depth", (p?.maxDepth ?? 0) > 0 ? Num.text(p!.maxDepth) + " m" : "not said")
                    Fact("Dive time", (p?.minutes ?? 0) > 0 ? Num.minutes(p!.minutes) : "not said")
                }
                Text("Best guesses to look at").font(.footnote).foregroundStyle(Look.quiet)
                Flow(spacing: 4) {
                    ForEach(d.meta.toCheck, id: \.self) { w in
                        Text(w.prefix(1).uppercased() + w.dropFirst()).font(.footnote.weight(.semibold)).foregroundStyle(Tint.amber.ink)
                            .padding(.horizontal, 8).frame(minHeight: 24).background(Tint.amber.color, in: Capsule())
                    }
                }
                HStack(spacing: 6) {
                    Button { store.markChecked(d.id, in: \.dives); checkedCount += 1; index += 1 } label: { Label("Checked", systemImage: "checkmark").frame(maxWidth: .infinity) }
                        .buttonStyle(MainButtonStyle()).accessibilityIdentifier("check.walk.checked")
                    Button { index += 1 } label: { Label("Next", systemImage: "forward.fill").frame(maxWidth: .infinity) }
                        .buttonStyle(MainButtonStyle()).accessibilityIdentifier("check.walk.next")
                }
                Button { changing = CheckEdit(id: d.id) } label: { Label("Change this dive", systemImage: "pencil") }
                    .buttonStyle(SmallButtonStyle()).accessibilityIdentifier("check.walk.change")
                Text("Checked takes the marks away. Next leaves them and goes on.").font(.footnote).foregroundStyle(Look.quiet)
            }
            if d.scan.isSet, let book = store.data.book(d.scan.bookID) {
                Card {
                    Heading("Logbook page", symbol: "book")
                    Text(verbatim: (book.title.isEmpty ? "The old logbook" : book.title) + " · page \(d.scan.page)").font(.footnote).foregroundStyle(Look.quiet)
                    if let ref = store.data.file(book.fileID), !store.files.isWaitingForCloud(ref.fileName) {
                        PDFPageView(url: store.files.url(ref.fileName), page: .constant(d.scan.page))
                            .frame(height: 420).clipShape(RoundedRectangle(cornerRadius: 8))
                    } else {
                        Text("Still coming from iCloud").font(.subheadline).foregroundStyle(Look.quiet)
                    }
                }
            }
        } else {
            // Removed or changed on another device meanwhile: go on to the next.
            Color.clear.frame(height: 1).task(id: index) { index += 1 }
        }
    }
}

private struct CheckEdit: Identifiable { let id: String }
