import SwiftUI
import DiveCore

// Small pieces of the papers part: the drawn card, a paper row, the ladder, the stat blocks of the career.

/// The paints of this part: every agency has its own colour, and the steps of a ladder climb through a ramp of colours.
/// (Red means "overdue" and amber "to check" in this app, so neither is used here.)
enum PapersPalette {
    static func tint(agency: String) -> Tint {
        switch agency.uppercased() {
        case "PADI": return .royal
        case "SSI": return .orange
        case "NAUI": return .coral
        case "CMAS": return .periwinkle
        case "TDI": return .sky
        case "IANTD": return .violet
        case "GUE": return .marigold
        case "NSS-CDS": return .green
        case "AIDA": return .pink
        case "MOLCHANOVS": return .magenta
        case "DAN": return .rose
        case "EFR": return .ice
        case "": return .lime
        default:
            let pool: [Tint] = [.lime, .marigold, .green, .violet, .sky, .coral, .pink, .orange]
            return pool[agency.unicodeScalars.reduce(0) { $0 + Int($1.value) } % pool.count]
        }
    }
    static func tint(_ c: Certificate) -> Tint { tint(agency: c.agency) }
    /// The colour of step number `i` (0-based) of a ladder.
    static func step(_ i: Int) -> Tint {
        let ramp: [Tint] = [.lime, .green, .sky, .royal, .violet, .magenta, .pink, .coral, .orange, .marigold]
        return ramp[i % ramp.count]
    }
}

/// A large rounded square with a number in it: the rung of a ladder.
struct PapersNumberBadge: View {
    let number: Int
    let tint: Tint
    var size: CGFloat = 38
    var body: some View {
        Text(verbatim: String(number)).font(.headline.weight(.bold)).foregroundStyle(tint.ink)
            .frame(width: size, height: size)
            .background(tint.color, in: RoundedRectangle(cornerRadius: size * 0.28))
            .accessibilityHidden(true)
    }
}

/// A big figure on a block of its own colour (the instructor career).
struct PapersStat: View {
    let symbol: String
    let tint: Tint
    let figure: String
    let name: String
    var body: some View {
        HStack(spacing: 8) {
            IconBadge(symbol: symbol, tint: tint, size: 40)
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: figure).font(.title.weight(.bold)).foregroundStyle(Look.text).lineLimit(1).minimumScaleFactor(0.6)
                Text(name).font(.caption.weight(.semibold)).foregroundStyle(tint.color).lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .padding(6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.color.opacity(0.22), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(tint.color, lineWidth: 1.5))
        .accessibilityElement(children: .combine)
    }
}

/// A drawn certificate card: agency, level, name, number, day. Used on the wall when there is no picture.
/// It is painted in the colour of its agency.
struct PapersDrawnCard: View {
    let cert: Certificate
    let who: String
    var body: some View {
        let tint = PapersPalette.tint(cert)
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: PaperKind(rawValue: cert.kind).map { FilledSymbol.of($0.symbol) } ?? "doc.text.fill")
                Text(cert.agency.isEmpty ? "Agency not said" : cert.agency).font(.footnote.weight(.semibold))
            }
            Text(Papers.shownTitle(cert)).font(.headline).lineLimit(3).multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Text(who).font(.subheadline)
            if !cert.number.isEmpty { Text("No. \(cert.number)").font(.footnote) }
            if !cert.issueDay.isEmpty { Text(Day.shown(cert.issueDay)).font(.footnote) }
        }
        .foregroundStyle(tint.ink)
        .padding(8)
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
        .background(LinearGradient(colors: [tint.color, tint.color.opacity(0.72)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 10))
    }
}

/// "valid until 14 Aug 2027", or the word "Overdue" with the day it ran out.
struct PapersValidity: View {
    let cert: Certificate
    var body: some View {
        switch Papers.validity(cert) {
        case .noExpiry: EmptyView()
        case .valid(let until):
            Label("valid until \(Day.shown(until))", systemImage: "calendar.badge.clock").font(.footnote).foregroundStyle(Tint.coral.color)
        case .expired(let on):
            HStack(spacing: 8) { OverdueMark(); Text("ran out \(Day.shown(on))").font(.footnote).foregroundStyle(Look.quiet) }
        }
    }
}

/// One paper in the list: a badge in its agency's colour, its name, then agency, number and day; where it runs out.
struct PapersRow: View {
    let cert: Certificate
    var body: some View {
        let tint = PapersPalette.tint(cert)
        NavigationLink(value: Route.certificate(cert.id)) {
            HStack(alignment: .center, spacing: 8) {
                IconBadge(symbol: FilledSymbol.of(PaperKind(rawValue: cert.kind)?.symbol ?? "doc.text"), tint: tint, size: 38)
                VStack(alignment: .leading, spacing: 1) {
                    Text(Papers.shownTitle(cert)).font(.body.weight(.semibold)).multilineTextAlignment(.leading)
                    HStack(spacing: 6) {
                        if !cert.agency.isEmpty { Text(cert.agency).font(.footnote.weight(.bold)).foregroundStyle(tint.color) }
                        if !facts.isEmpty { Text(facts).font(.footnote).foregroundStyle(Look.quiet).multilineTextAlignment(.leading) }
                    }
                    PapersValidity(cert: cert)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(tint.color)
            }
            .frame(minHeight: 40)
            .padding(.horizontal, 4)
            .background(tint.color.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("papers.row.\(cert.id)")
    }
    private var facts: String {
        [cert.number.isEmpty ? "" : "No. \(cert.number)", cert.issueDay.isEmpty ? "" : Day.shown(cert.issueDay)].filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

/// The ladder: each path is a card; its steps run from the first to the highest, each a numbered badge in its own colour with its year beside it.
struct PapersLadder: View {
    let ladders: [Ladder]
    var body: some View {
        ForEach(ladders) { lane in
            Card {
                Heading(lane.kind.title, symbol: lane.kind == .professional ? "graduationcap" : "chart.bar.xaxis.ascending")
                LazyVStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(lane.steps.enumerated()), id: \.element.id) { i, s in
                        let tint = PapersPalette.step(i)
                        NavigationLink(value: Route.certificate(s.certificateID)) {
                            HStack(alignment: .center, spacing: 8) {
                                PapersNumberBadge(number: i + 1, tint: tint, size: 38)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(s.title).font(.body.weight(.semibold)).multilineTextAlignment(.leading)
                                    HStack(spacing: 6) {
                                        if !s.year.isEmpty { Text(verbatim: s.year).font(.subheadline.weight(.semibold)).foregroundStyle(tint.color) }
                                        if !s.agency.isEmpty { Text(s.agency).font(.footnote).foregroundStyle(Look.quiet) }
                                    }
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(tint.color)
                            }
                            .frame(minHeight: 40)
                            .padding(.horizontal, 4)
                            .background(tint.color.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Step \(i + 1), \(s.title), \(s.year)")
                    }
                }
            }
            .accessibilityIdentifier("papers.ladder.\(lane.kind.rawValue)")
        }
    }
}
