import SwiftUI
import DiveCore

/// Picture runs only ("-uiTesting -show:mac<Name>"): puts one editor or screen on the window so it can be photographed.
private struct MacLookHooks: ViewModifier {
    @EnvironmentObject var store: Store
    @State private var key: String? = nil
    func body(content: Content) -> some View {
        content
            .onAppear { if let k = RunMode.showKey, k.hasPrefix("mac") { key = k } }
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
                default: Text("No such picture key")
                }
            }
    }
}
extension View { func macLookHooks() -> some View { modifier(MacLookHooks()) } }
