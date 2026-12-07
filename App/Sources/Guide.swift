import SwiftUI
import DiveCore

// STUB — replaced by the "texts" helper: How it works (with "Signs in this app") and What's new.
struct GuideView: View { var body: some View { ComingScreen(name: "How it works") } }
struct WhatsNewView: View { var body: some View { ComingScreen(name: "What's new") } }

enum AppVersion {
    static var text: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "Version \(v) (\(b))"
    }
}
