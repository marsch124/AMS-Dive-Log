import Foundation

/// Which part of How it works belongs to which part of the app: the How it works button in a part's top bar
/// opens the guide at that part. Settings has none (its own "How it works" row opens the guide at the top).
public enum GuideKeys {
    /// The guide part for a part of the app, by the part's name in the code (`Part.rawValue`); nil = no button.
    public static func forPart(_ part: String) -> String? {
        switch part {
        case "scuba": return "scubalist"
        case "oldBooks": return "books"
        case "settings": return nil
        case "free", "highlights", "sites", "life", "people", "trips", "certificates", "career",
             "equipment", "planning", "due", "numbers", "medical": return part
        default: return nil
        }
    }
}
