import SwiftUI
import PDFKit
import DiveCore

/// A book page, a photo or a map big: the picture with its look, page row, the 0.10 panel and the page tools.
/// Used by "Read it big" and by the file viewer.
struct Pages010Reader: View {
    @EnvironmentObject var store: Store
    let fileID: String
    @Binding var page: Int
    @StateObject private var kit = Pages010Session()
    @State private var zoom: CGFloat = 1
    @State private var adjusting = false
    @State private var count = 1

    var body: some View {
        VStack(spacing: 8) {
            if let ref = store.data.file(fileID), let url = store.fileURL(fileID) {
                let isPDF = ref.ext.lowercased() == "pdf"
                let p = isPDF ? min(max(page, 1), max(count, 1)) : 1
                let look = ref.pageLook(p)
                HStack(spacing: 6) {
                    Pages010SideThumbs(fileID: fileID, url: url, count: count, page: $page).disabled(kit.mode == .draw)
                    LookedPage(url: url, page: p, look: look, longSide: BookPages.bigSide, zoom: $zoom,
                               overlay: { size in AnyView(Pages010Overlay(kit: kit, fileID: fileID, page: p, look: look, size: size)) },
                               lockScroll: kit.mode != .none)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                if isPDF && count > 1 { BookPageRow(page: $page, count: count).disabled(kit.mode == .draw) }
                ScrollView {
                    VStack(spacing: 8) {
                        Pages010Panel(kit: kit, fileID: fileID, url: url, count: count, page: Binding(get: { p }, set: { page = $0 }), zoom: $zoom)
                        BookPageTools(fileID: fileID, page: p, zoom: $zoom, onAdjust: { adjusting = true })
                            .sheet(isPresented: $adjusting) { PageAdjustSheet(url: url, fileID: fileID, page: p) }
                    }
                }
                .frame(maxHeight: 330)
                .task(id: fileID) { count = isPDF ? max(1, await Task.detached { PDFPageView.pageCount(url) }.value) : 1 }
            } else {
                Text("This file is gone.")
            }
        }
        .onChange(of: page) { zoom = 1; kit.clearLine() }
        .onChange(of: store.data.file(fileID)?.pageLook(page).turn) { zoom = 1; kit.clearLine() }
    }
}

/// "Side by side": two panes, each shows a book page or a map and zooms on its own. On the iPhone one above the other.
struct Pages010SideBySide: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var sizeClass
    let startFileID: String
    let startPage: Int
    @State private var other = ""

    @State private var openLists: Set<String> = []
    var body: some View {
        NavigationStack {
            let ids = candidates()
            Group {
                if sizeClass == .compact {
                    VStack(spacing: 8) { panes(ids) }
                } else {
                    HStack(spacing: 8) { panes(ids) }
                }
            }
            .padding(8)
            .background(Look.bg).foregroundStyle(Look.text).part(.marigold)
            .navigationTitle("Side by side")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.keyboardShortcut(openLists.isEmpty ? .cancelAction : nil).accessibilityIdentifier("pages.sideBySide.done") } }
            .onAppear { if other.isEmpty { other = ids.first { $0 != startFileID } ?? startFileID } }
        }
        .environment(\.pickOpen, $openLists)
        .preferredColorScheme(.dark)
        #if os(macOS)
        .frame(minWidth: 980, minHeight: 680)
        #endif
    }

    @ViewBuilder private func panes(_ ids: [String]) -> some View {
        Pages010Pane(fileID: startFileID, startPage: startPage, choices: ids).accessibilityIdentifier("pages.sideBySide.left")
        Pages010Pane(fileID: other.isEmpty ? startFileID : other, startPage: other == startFileID ? startPage : 1, choices: ids).id(other).accessibilityIdentifier("pages.sideBySide.right")
    }

    /// Every book and map of the logbook (the one open first), by name.
    private func candidates() -> [String] {
        var ids = store.data.files.filter { !$0.isRemoved && ["map", "book"].contains(StoryRules.fileKind($0)) }.map(\.id)
        if !ids.contains(startFileID) { ids.insert(startFileID, at: 0) }
        return ids
    }
}

private struct Pages010Pane: View {
    @EnvironmentObject var store: Store
    @State var fileID: String
    @State var startPage: Int
    let choices: [String]
    @State private var page = 1
    @State private var zoom: CGFloat = 1
    @State private var count = 1
    @State private var ready = false
    var body: some View {
        VStack(spacing: 6) {
            if DivePicks.isLong(choices.count) {
                PickOpener(items: choices.map { PickItem(id: $0, name: title($0)) }, chosen: [fileID], key: "pages-book",
                           pick: { fileID = $0; page = 1; zoom = 1 }) { Label(title(fileID), systemImage: "book").lineLimit(1).frame(maxWidth: .infinity) }
                    .buttonStyle(SmallButtonStyle())
            } else {
                Menu {
                    ForEach(choices, id: \.self) { id in
                        Button(title(id)) { fileID = id; page = 1; zoom = 1 }
                    }
                } label: { Label(title(fileID), systemImage: "book").lineLimit(1).frame(maxWidth: .infinity) }
                    .buttonStyle(SmallButtonStyle())
            }
            if let ref = store.data.file(fileID), let url = store.fileURL(fileID) {
                let isPDF = ref.ext.lowercased() == "pdf"
                let p = isPDF ? min(max(page, 1), max(count, 1)) : 1
                LookedPage(url: url, page: p, look: ref.pageLook(p), longSide: 2000, zoom: $zoom)
                    .background(.black.opacity(0.35)).clipShape(RoundedRectangle(cornerRadius: 8))
                    .task(id: fileID) { count = isPDF ? max(1, await Task.detached { PDFPageView.pageCount(url) }.value) : 1 }
                if isPDF && count > 1 { BookPageRow(page: $page, count: count) }
                HStack(spacing: 8) {
                    Button { withAnimation { zoom = max(1, zoom / 1.5) } } label: { Label("Zoom out", systemImage: "minus.magnifyingglass").frame(maxWidth: .infinity) }.disabled(zoom <= 1)
                    Button { withAnimation { zoom = min(8, zoom * 1.5) } } label: { Label("Zoom in", systemImage: "plus.magnifyingglass").frame(maxWidth: .infinity) }
                }.buttonStyle(SmallButtonStyle())
            } else {
                Text("This file is gone.").frame(maxHeight: .infinity)
            }
        }
        .onAppear { if !ready { ready = true; page = startPage } }
        .onChange(of: page) { zoom = 1 }
    }
    private func title(_ id: String) -> String {
        guard let f = store.data.file(id) else { return "Choose" }
        return f.caption.isEmpty ? (f.name.isEmpty ? "Book or map" : f.name) : f.caption
    }
}

enum Pages010 {
    static let imageExts: Set<String> = ["jpg", "jpeg", "png", "heic", "heif", "tif", "tiff"]
    /// Books, maps and photos open in the reader (turn, adjust, notes …); sketches, signatures and other files keep the plain viewer.
    static func opensInReader(_ ref: FileRef) -> Bool {
        let ext = ref.ext.lowercased()
        if ext == "pdf" { return ["map", "book"].contains(StoryRules.fileKind(ref)) }
        return imageExts.contains(ext) && !["signature", "sketch", "drawing", "computer"].contains(ref.kind)
    }
}
