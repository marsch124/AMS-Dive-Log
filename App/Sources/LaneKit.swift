import SwiftUI
import DiveCore

// The "kit" lane: Equipment, Planning and checklists, Due soon, Medical and emergency.
// The screens live in Kit*.swift; these are the names and inputs other parts call.

/// Equipment grouped by kind, with dives and hours, and the next service or test day.
struct EquipmentScreen: View { var body: some View { KitEquipmentList() } }
/// One piece of equipment: facts, service and test notes, the days worked out, use. `Route.gear(id)` opens it.
struct GearPage: View { let gearID: String; var body: some View { KitGearPage(gearID: gearID) } }
/// Plans (planned dives, dive days, trips) and the checklist templates.
struct PlanningScreen: View { var body: some View { KitPlanningList() } }
/// Everything with a day coming up: overdue, the next 60 days, later.
struct DueScreen: View { var body: some View { KitDueScreen() } }
/// The emergency card (always open) and the private medical notes (locked).
struct MedicalScreen: View { var body: some View { KitMedicalScreen() } }
