import SwiftUI
import DiveCore

/// The parts of the app. They are told apart by their name and their symbol — never by a colour
/// (colours mean the water of a dive, and nothing else).
enum Part: String, CaseIterable, Identifiable, Hashable {
    case scuba, free, oldBooks, highlights, sites, life, people, trips, certificates, career, equipment, planning, due, numbers, medical, settings
    var id: String { rawValue }
    var title: String {
        switch self {
        case .scuba: "Scuba logbook"; case .free: "Freediving logbook"; case .oldBooks: "Old logbooks"; case .highlights: "Highlights"
        case .sites: "Dive sites"; case .life: "Sea life"; case .people: "People"; case .trips: "Trips"; case .certificates: "Certificates"
        case .career: "Instructor career"; case .equipment: "Equipment"; case .planning: "Planning and checklists"; case .due: "Due soon"
        case .numbers: "Numbers and records"; case .medical: "Medical and emergency"; case .settings: "Settings"
        }
    }
    var symbol: String {
        switch self {
        case .scuba: "water.waves"; case .free: "lungs"; case .oldBooks: "books.vertical"; case .highlights: "star"
        case .sites: "map"; case .life: "fish"; case .people: "person.2"; case .trips: "airplane"; case .certificates: "person.text.rectangle"
        case .career: "graduationcap"; case .equipment: "wrench.and.screwdriver"; case .planning: "checklist"; case .due: "bell"
        case .numbers: "chart.bar"; case .medical: "cross.case"; case .settings: "gearshape"
        }
    }

    /// The screen of a part. Each screen lives in its own Lane…swift file.
    @ViewBuilder var screen: some View {
        switch self {
        case .scuba: ScubaLogScreen()
        case .free: FreeLogScreen()
        case .oldBooks: OldBooksScreen()
        case .highlights: HighlightsScreen()
        case .sites: SitesScreen()
        case .life: LifeListScreen()
        case .people: PeopleScreen()
        case .trips: TripsScreen()
        case .certificates: CertificatesScreen()
        case .career: CareerScreen()
        case .equipment: EquipmentScreen()
        case .planning: PlanningScreen()
        case .due: DueScreen()
        case .numbers: NumbersScreen()
        case .medical: MedicalScreen()
        case .settings: SettingsScreen()
        }
    }
}

/// Where a tap can lead from anywhere in the app. Push one with `NavigationLink(value: Route.dive(id))`.
enum Route: Hashable {
    case part(Part)
    case dive(String)
    case session(String)
    case site(String)
    case contact(String)
    case trip(String)
    case highlight(String)
    case gear(String)
    case certificate(String)
    case competition(String)
    case book(String)

    @ViewBuilder var screen: some View {
        switch self {
        case .part(let p): p.screen.navigationTitle(p.title)
        case .dive(let id): DivePage(diveID: id)
        case .session(let id): SessionPage(sessionID: id)
        case .site(let id): SitePage(siteID: id)
        case .contact(let id): ContactPage(contactID: id)
        case .trip(let id): TripPage(tripID: id)
        case .highlight(let id): HighlightPage(highlightID: id)
        case .gear(let id): GearPage(gearID: id)
        case .certificate(let id): CertificatePage(certificateID: id)
        case .competition(let id): CompetitionPage(competitionID: id)
        case .book(let id): BookPage(bookID: id)
        }
    }
}

/// What a stub shows until its lane has built the real screen.
struct ComingScreen: View {
    let name: String
    var body: some View { Page { EmptyInvite(symbol: "hammer", title: "\(name) is being built.") } }
}

extension Route {
    /// "dive=dive_2380", "site=…": a page named in a launch argument, for picture and test runs.
    init?(argument: String) {
        let parts = argument.split(separator: "=", maxSplits: 1).map(String.init)
        guard parts.count == 2 else { return nil }
        switch parts[0] {
        case "dive": self = .dive(parts[1]); case "session": self = .session(parts[1]); case "site": self = .site(parts[1])
        case "contact": self = .contact(parts[1]); case "trip": self = .trip(parts[1]); case "highlight": self = .highlight(parts[1])
        case "gear": self = .gear(parts[1]); case "certificate": self = .certificate(parts[1]); case "competition": self = .competition(parts[1])
        case "book": self = .book(parts[1])
        default: return nil
        }
    }
}
