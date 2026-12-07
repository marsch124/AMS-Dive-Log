import SwiftUI
import DiveCore

/// Picture runs only (`-uiTesting`): "-show:editSite=site_reef" puts one editor or sheet over the window. Without "=id" it opens a new, empty one.
/// Keys: editSite, editContact, editTrip, editHighlight, editGear, editPlan, editReminder, editCert, editCareer, editCourse, editSession, editComp,
/// editFreePlan, editMedical, editEmergency, editSpecies, print, import, guide, whatsNew.
struct WalkShowHook: ViewModifier {
    @EnvironmentObject var store: Store
    @State private var key: String? = RunMode.showKey
    private var name: String { String((key ?? "").split(separator: "=").first ?? "") }
    private var arg: String? { (key ?? "").split(separator: "=").dropFirst().first.map(String.init) }
    private var shown: Binding<Bool> {
        Binding(get: { key != nil && name.hasPrefix("edit") || ["print", "import", "guide", "whatsNew"].contains(name) }, set: { if !$0 { key = nil } })
    }
    func body(content: Content) -> some View {
        content.sheet(isPresented: shown) { NavigationStack { sheet }.part(part.tint) }
    }
    /// The part an editor belongs to, so a picture shows it in its own colour.
    private var part: Part {
        switch name {
        case "editSite": .sites; case "editContact": .people; case "editTrip": .trips; case "editHighlight": .highlights; case "editSpecies": .life
        case "editGear": .equipment; case "editPlan": .planning; case "editReminder": .due; case "editCert": .certificates
        case "editCareer", "editCourse": .career; case "editSession", "editComp", "editFreePlan": .free
        case "editMedical", "editEmergency": .medical; case "print": .numbers
        default: .settings
        }
    }
    @ViewBuilder private var sheet: some View {
        let me = store.me?.id ?? ""
        switch name {
        case "editSite": SiteEditor(initial: arg.flatMap { id in store.data.sites.first { $0.id == id } } ?? Site(), isNew: arg == nil)
        case "editContact": ContactEditor(initial: arg.flatMap { id in store.data.contacts.first { $0.id == id } } ?? Contact(), isNew: arg == nil)
        case "editTrip": TripEditor(initial: arg.flatMap { id in store.data.trips.first { $0.id == id } } ?? Trip(), isNew: arg == nil)
        case "editHighlight": HighlightEditor(initial: arg.flatMap { id in store.data.highlights.first { $0.id == id } } ?? Highlight(), isNew: arg == nil)
        case "editSpecies": SpeciesEditor(initial: arg.flatMap { id in store.data.species.first { $0.id == id } } ?? Species(), isNew: arg == nil)
        case "editGear": KitGearEditor(gearID: arg)
        case "editPlan": KitPlanEditor(planID: arg)
        case "editReminder": KitReminderEditor(reminderID: arg)
        case "editCert": CertificateEditor(certificateID: arg, diverID: me)
        case "editCareer": CareerEditor(entryID: arg, diverID: me)
        case "editCourse": CourseEditor(courseID: arg, diverID: me)
        case "editSession": SessionEditor(sessionID: arg)
        case "editComp": CompetitionEditor(competitionID: arg)
        case "editFreePlan": PlanEditor(planID: arg)
        case "editMedical": KitMedicalEditor(diverID: me, noteID: arg)
        case "editEmergency": KitEmergencyEditor(diverID: me)
        case "print": PrintSheet(what: .dive(arg ?? "dive_2380"))
        case "import": ImportScreen()
        case "guide": GuideView()
        case "whatsNew": WhatsNewView()
        default: EmptyView()
        }
    }
}
