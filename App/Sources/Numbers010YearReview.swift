import SwiftUI
import DiveCore

// 0.10, numbers lane: the year in review. Reached from Numbers ("Year in review") and from the Board in January.

struct Numbers010YearReviewScreen: View {
    let diverID: String
    @State var year: Int
    @EnvironmentObject var store: Store

    var body: some View {
        let years = YearReviewRules.years(store.data, diverID: diverID)
        let r = YearReviewRules.of(store.data, diverID: diverID, year: year)
        Page {
            if years.count > 1 {
                Card {
                    Heading("Pick a year", symbol: "calendar")
                    Flow(spacing: 4) {
                        ForEach(years, id: \.self) { y in
                            Chip(title: String(y), symbol: "calendar", on: y == year) { year = y }.accessibilityIdentifier("numbers.yearReview.\(y)")
                        }
                    }
                }
            }
            if r.dives == 0 && r.freeSessions == 0 {
                EmptyInvite(symbol: "calendar", title: "No dives logged in \(String(year)).")
            } else {
                Card {
                    HStack(spacing: 6) {
                        Text(verbatim: String(year)).font(.largeTitle.weight(.bold)).foregroundStyle(Tint.marigold.color)
                        Text("in review").font(.title3.weight(.semibold)).foregroundStyle(Look.quiet)
                    }
                    FactGrid(minimum: 150) {
                        StatBlock("Dives", Num.grouped(r.dives), symbol: "water.waves", tint: .royal)
                        StatBlock("Under water", HoursRules.text(minutes: r.minutes), symbol: "clock.fill", tint: .marigold)
                        if r.freeSessions > 0 { StatBlock("Freediving sessions", Num.grouped(r.freeSessions), symbol: "lungs.fill", tint: .pink) }
                        if !r.countries.isEmpty { StatBlock("Countries", Num.grouped(r.countries.count), symbol: "globe.europe.africa.fill", tint: .magenta) }
                    }
                }
                if r.deepest > 0 || r.longest > 0 {
                    Card {
                        Heading("Deepest and longest", symbol: "trophy.fill")
                        if r.deepest > 0 { link(r.deepestDiveID, "Deepest", Num.text(r.deepest) + " m", "arrow.down.to.line", .royal) }
                        if r.longest > 0 { link(r.longestDiveID, "Longest", Num.minutes(r.longest), "timer", .violet) }
                    }
                }
                if !r.newSites.isEmpty { list("New dive sites", Part.sites.symbol, r.newSites, .green) }
                if !r.countries.isEmpty { list("Countries", "globe.europe.africa.fill", r.countries, .magenta) }
                if !r.buddies.isEmpty { list("Buddies", "person.2.fill", r.buddies, .violet) }
                if !r.seaLifeFirsts.isEmpty { list("Sea life seen for the first time", "fish", r.seaLifeFirsts, .coral) }
                if !r.bestPhotoFileID.isEmpty {
                    Card {
                        Heading("Best photo", symbol: "photo.on.rectangle")
                        Text("The first photo of the first starred dive of the year.").font(.footnote).foregroundStyle(Look.quiet)
                        NavigationLink(value: Route.dive(r.bestPhotoDiveID)) { FileThumb(id: r.bestPhotoFileID, side: 220) }.buttonStyle(.plain)
                    }
                }
            }
        }
        .part(.marigold)
        .navigationTitle("Year in review")
        .accessibilityIdentifier("numbers.yearReview.page")
    }

    private func link(_ diveID: String, _ title: String, _ value: String, _ symbol: String, _ tint: Tint) -> some View {
        NavigationLink(value: Route.dive(diveID)) {
            HStack(spacing: 8) {
                IconBadge(symbol: symbol, tint: tint, size: 40)
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).font(.caption.weight(.semibold)).foregroundStyle(tint.color)
                    Text(verbatim: value).font(.title3.weight(.bold))
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(tint.color)
            }.frame(minHeight: 40).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    private func list(_ title: String, _ symbol: String, _ items: [String], _ tint: Tint) -> some View {
        Card {
            Heading(title, symbol: symbol)
            Flow(spacing: 4) {
                ForEach(items.prefix(40), id: \.self) { n in
                    Text(verbatim: n).font(.footnote.weight(.semibold)).foregroundStyle(tint.ink).padding(.horizontal, 8).frame(minHeight: 26).background(tint.color, in: Capsule())
                }
            }
            if items.count > 40 { Text("and \(items.count - 40) more").font(.footnote).foregroundStyle(Look.quiet) }
        }
    }
}
