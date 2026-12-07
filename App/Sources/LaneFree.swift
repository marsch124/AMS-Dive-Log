import SwiftUI
import DiveCore

// STUB — replaced by the "free" lane. Keep the type names and their inputs: other parts call them.

struct FreeLogScreen: View { var body: some View { ComingScreen(name: "FreeLogScreen") } }
struct SessionPage: View { let sessionID: String; var body: some View { ComingScreen(name: "SessionPage") } }
struct SessionEditor: View { var sessionID: String? = nil; var body: some View { ComingScreen(name: "SessionEditor") } }
struct CompetitionPage: View { let competitionID: String; var body: some View { ComingScreen(name: "CompetitionPage") } }
