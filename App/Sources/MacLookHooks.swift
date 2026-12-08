import SwiftUI
import DiveCore

/// Picture runs only ("-uiTesting -show:mac<Name>"): puts one editor or screen on the window so it can be photographed.
private struct MacLookHooks: ViewModifier {
    @EnvironmentObject var store: Store
    @State private var key: String? = nil
    func body(content: Content) -> some View {
        content
            .onAppear {
                if let k = RunMode.showKey, k.hasPrefix("mac") { key = k }
                MacLookHooks.giveMap(store)
            }
            .sheet(isPresented: Binding(get: { key != nil }, set: { if !$0 { key = nil } })) {
                switch key ?? "" {
                case "macSite": SiteEditor(initial: Site(), isNew: true)
                case "macPerson": ContactEditor(initial: Contact(), isNew: true)
                case "macTrip": TripEditor(initial: Trip(), isNew: true)
                case "macHighlight": HighlightEditor(initial: Highlight(), isNew: true)
                case "macSpecies": SpeciesEditor(initial: Species(), isNew: true)
                case "macGear": KitGearEditor(gearID: nil)
                case "macPlan": KitPlanEditor(planID: nil)
                case "macReminder": KitReminderEditor(reminderID: nil)
                case "macCert": CertificateEditor(certificateID: nil, diverID: Sample.erik)
                case "macCourse": CourseEditor(courseID: nil, diverID: Sample.erik)
                case "macCareer": CareerEditor(entryID: nil, diverID: Sample.erik)
                case "macSession": SessionEditor()
                case "macCompetition": CompetitionEditor()
                case "macTraining": PlanEditor()
                case "macMedical": KitMedicalEditor(diverID: Sample.erik, noteID: nil)
                case "macEmergency": KitEmergencyEditor(diverID: Sample.erik)
                case "macTemplate": KitTemplateEditor(templateID: nil)
                case "macBook": BookEditSheet(book: ScanBook())
                case "macPrint": PrintSheet(what: .dive("dive_2380"))
                case "macImport": NavigationStack { ImportScreen() }.frame(minWidth: 700, minHeight: 600)
                case "macGuide": NavigationStack { GuideView() }.frame(minWidth: 700, minHeight: 600)
                case "macNames": SettingsNamesSheet()
                case "macDive", "macDiveOne": NavigationStack { DivePage(diveID: "dive_2380") }
                    #if os(macOS)
                    .frame(minWidth: 900, minHeight: 640)
                    #endif
                    .task { MacLookHooks.givePhotos(store, count: key == "macDive" ? 3 : 1) }
                default: Text("No such picture key")
                }
            }
    }
}
extension MacLookHooks {
    /// Picture runs only ("-mapFile:<path>"): an invented cave map for the sample project, so its pins can be photographed.
    @MainActor static func giveMap(_ store: Store) {
        guard RunMode.isUITest, let path = RunMode.value("mapFile"), let raw = FileManager.default.contents(atPath: path),
              var h = store.data.highlights.first(where: { $0.id == "hl_cave" }), h.fileIDs.isEmpty,
              let id = store.addFile(raw, ext: "jpg", kind: "map", day: h.day) else { givePeekPhoto(store); return }
        h.fileIDs = [id]
        h.diveIDs.append("dive_2012")   // one dive not on the map yet, for the picture
        store.put(h, in: \.highlights, action: "picture run")
        givePeekPhoto(store)
    }
    /// Picture runs only: a photo on the project's pinned dive, so a tapped pin shows one (`-peekPhoto:<path>`).
    /// Its own step: the map may already be there from an earlier run, and the photo must still come.
    @MainActor static func givePeekPhoto(_ store: Store) {
        giveBook(store)
        // "-photos:3": invented photos on the sample dive, for the dive page picture.
        if RunMode.isUITest, let n = RunMode.value("photos").flatMap(Int.init) { givePhotos(store, count: n) }
        guard RunMode.isUITest, let h = store.data.highlights.first(where: { $0.id == "hl_cave" }) else { return }
        // Several photos may be given, split by "|", so the pin panel can page through them ("1 of 3").
        if let list = RunMode.value("peekPhoto"),
           var d = h.diveIDs.compactMap({ store.data.dive($0) }).first(where: { MapSpots.spot($0) != nil }), d.photoFileIDs.isEmpty {
            for path in list.split(separator: "|").map(String.init) {
                guard let bytes = FileManager.default.contents(atPath: path),
                      let pid = store.addFile(bytes, ext: "jpg", kind: "photo", day: d.day) else { continue }
                d.photoFileIDs.append(pid)
            }
            if !d.photoFileIDs.isEmpty { store.put(d, in: \.dives, action: "picture run") }
        }
    }
    /// Picture runs only: an invented PDF (a sideways map) as the book of the sample book highlight (`-bookFile:<path>`).
    @MainActor static func giveBook(_ store: Store) {
        guard RunMode.isUITest, let path = RunMode.value("bookFile"), let raw = FileManager.default.contents(atPath: path),
              var h = store.data.highlights.first(where: { $0.id == "hl_book" }),
              !h.fileIDs.contains(where: { store.data.file($0)?.kind == "book" }),
              let id = store.addFile(raw, ext: "pdf", kind: "book", day: h.day) else { return }
        h.fileIDs.append(id)
        store.put(h, in: \.highlights, action: "picture run")
    }
    /// Picture runs only: puts invented pictures (the app's own guide pictures) on the sample dive.
    @MainActor static func givePhotos(_ store: Store, count: Int) {
        guard var d = store.data.dive("dive_2380"), d.photoFileIDs.isEmpty else { return }
        for name in ["guide-sites", "guide-life", "guide-trips"].prefix(count) {
            #if os(macOS)
            let raw = NSImage(named: name)?.tiffRepresentation
            #else
            let raw = UIImage(named: name)?.pngData()
            #endif
            guard let raw, let jpg = Pictures.jpeg(from: raw),
                  let id = store.addFile(jpg, ext: "jpg", kind: "photo", day: d.day) else { continue }
            d.photoFileIDs.append(id)
        }
        store.put(d, in: \.dives, action: "picture run")
    }
}
extension View { func macLookHooks() -> some View { modifier(MacLookHooks()) } }
