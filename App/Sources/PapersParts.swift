import SwiftUI
import DiveCore

// Small pieces of the papers part: the drawn card, a paper row, the ladder.

/// A drawn certificate card: agency, level, name, number, day. Used on the wall when there is no picture.
struct PapersDrawnCard: View {
    let cert: Certificate
    let who: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(cert.agency.isEmpty ? "Agency not said" : cert.agency).font(.footnote).foregroundStyle(Look.quiet)
            Text(Papers.shownTitle(cert)).font(.headline).lineLimit(3).multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Text(who).font(.subheadline)
            if !cert.number.isEmpty { Text("No. \(cert.number)").font(.footnote).foregroundStyle(Look.quiet) }
            if !cert.issueDay.isEmpty { Text(Day.shown(cert.issueDay)).font(.footnote).foregroundStyle(Look.quiet) }
        }
        .padding(10)
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
        .background(Look.field, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Look.line, lineWidth: 1))
    }
}

/// "valid until 14 Aug 2027", or the red-free word "Overdue" with the day it ran out.
struct PapersValidity: View {
    let cert: Certificate
    var body: some View {
        switch Papers.validity(cert) {
        case .noExpiry: EmptyView()
        case .valid(let until): Text("valid until \(Day.shown(until))").font(.footnote).foregroundStyle(Look.quiet)
        case .expired(let on):
            HStack(spacing: 8) { OverdueMark(); Text("ran out \(Day.shown(on))").font(.footnote).foregroundStyle(Look.quiet) }
        }
    }
}

/// One paper in the list: its name, then agency, number and day; where it runs out.
struct PapersRow: View {
    let cert: Certificate
    var body: some View {
        NavigationLink(value: Route.certificate(cert.id)) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: PaperKind(rawValue: cert.kind)?.symbol ?? "doc.text").foregroundStyle(Look.quiet).frame(width: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text(Papers.shownTitle(cert)).font(.body).multilineTextAlignment(.leading)
                    Text(facts).font(.footnote).foregroundStyle(Look.quiet).multilineTextAlignment(.leading)
                    PapersValidity(cert: cert)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Look.quiet)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("papers.row.\(cert.id)")
    }
    private var facts: String {
        [cert.agency, cert.number.isEmpty ? "" : "No. \(cert.number)", cert.issueDay.isEmpty ? "" : Day.shown(cert.issueDay)].filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

/// The ladder: each path is a card; its steps run from the first to the highest, each with its year beside it.
struct PapersLadder: View {
    let ladders: [Ladder]
    var body: some View {
        ForEach(ladders) { lane in
            Card {
                Heading(lane.kind.title, symbol: lane.kind == .professional ? "graduationcap" : "chart.bar.xaxis.ascending")
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(lane.steps.enumerated()), id: \.element.id) { i, s in
                        NavigationLink(value: Route.certificate(s.certificateID)) {
                            HStack(alignment: .center, spacing: 10) {
                                VStack(spacing: 0) {
                                    Rectangle().fill(i == 0 ? Color.clear : Look.line).frame(width: 2, height: 14)
                                    Circle().stroke(Look.text, lineWidth: 2).frame(width: 10, height: 10)
                                    Rectangle().fill(i == lane.steps.count - 1 ? Color.clear : Look.line).frame(width: 2, height: 14)
                                }
                                Text(s.title).font(.body).multilineTextAlignment(.leading)
                                if !s.year.isEmpty { Text(verbatim: s.year).font(.subheadline).foregroundStyle(Look.quiet) }
                                if !s.agency.isEmpty { Text(s.agency).font(.footnote).foregroundStyle(Look.quiet) }
                                Spacer(minLength: 0)
                            }
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(s.title), \(s.year)")
                    }
                }
            }
            .accessibilityIdentifier("papers.ladder.\(lane.kind.rawValue)")
        }
    }
}
