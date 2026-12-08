import SwiftUI
import DiveCore

// 0.10, numbers lane: the classic logbook page for one dive — a header with the number, the dive's facts in ruled lines,
// a notes box and a framed "Signature" box (the stored buddy signature is drawn in when there is one). White paper, dark ink.

private enum Ink {
    static let text = Color(red: 0.1, green: 0.1, blue: 0.12)
    static let quiet = Color(red: 0.38, green: 0.4, blue: 0.45)
    static let rule = Color(red: 0.55, green: 0.58, blue: 0.65)
}

struct Numbers010ClassicPage: View {
    let page: PrintPage
    let store: Store

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(page.blocks.enumerated()), id: \.offset) { _, b in block(b) }
            Spacer(minLength: 0)
        }
        .accessibilityIdentifier("print.logbookPage")
    }

    @ViewBuilder private func block(_ b: PrintBlock) -> some View {
        switch b.kind {
        case .title:
            VStack(alignment: .leading, spacing: 2) {
                Text("LOGBOOK").font(.system(size: 9, weight: .semibold)).foregroundStyle(Ink.quiet)
                Text(b.heading).font(.system(size: 30, weight: .bold))
                if !b.text.isEmpty { Text(b.text).font(.system(size: 14)).foregroundStyle(Ink.quiet) }
            }
            .padding(.bottom, 6)
            .overlay(alignment: .bottom) { Rectangle().fill(Ink.text).frame(height: 2) }
        case .facts:
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(b.rows.enumerated()), id: \.offset) { _, r in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(r.label).font(.system(size: 10)).foregroundStyle(Ink.quiet).frame(width: 120, alignment: .leading)
                        Text(r.value).font(.system(size: 13)).lineLimit(2)
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 5)
                    .overlay(alignment: .bottom) { Rectangle().fill(Ink.rule).frame(height: 0.5) }
                }
            }
            .padding(8).overlay { Rectangle().stroke(Ink.text, lineWidth: 1) }
        case .paragraph:
            VStack(alignment: .leading, spacing: 4) {
                Text(b.heading.uppercased()).font(.system(size: 9, weight: .semibold)).foregroundStyle(Ink.quiet)
                Text(b.text).font(.system(size: 12)).lineLimit(14)
                Spacer(minLength: 0)
            }
            .padding(8).frame(maxWidth: .infinity, minHeight: 200, alignment: .topLeading)
            .overlay { Rectangle().stroke(Ink.text, lineWidth: 1) }
        case .signatures:
            VStack(alignment: .leading, spacing: 4) {
                Text(b.heading.uppercased()).font(.system(size: 9, weight: .semibold)).foregroundStyle(Ink.quiet)
                if let id = b.fileIDs.first, let ref = store.data.file(id), let url = store.fileURL(id), let cg = Pictures.thumbnail(url: url, ext: ref.ext, side: 400) {
                    Image(decorative: cg, scale: 1).resizable().scaledToFit().frame(maxWidth: .infinity, maxHeight: 90, alignment: .leading)
                } else {
                    Spacer(minLength: 0)
                }
            }
            .padding(8).frame(maxWidth: .infinity, minHeight: 110, alignment: .topLeading)
            .overlay { Rectangle().stroke(Ink.text, lineWidth: 1.5) }
        default:
            EmptyView()
        }
    }
}
