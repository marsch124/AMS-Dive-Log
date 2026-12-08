import WidgetKit
import SwiftUI
import Security

/// The trip's emergency card on the Lock Screen, only during the trip's days. The app keeps a small copy of the card
/// in its own keychain group (no App Group needed); this widget only reads it.
struct EmergencySnapshot: Codable {
    var trip: String
    var start: String   // "2026-12-01"
    var end: String
    var lines: [[String]]   // [what, value]
}

enum EmergencyStore {
    static let service = "amsdivelog.emergency"
    static let group = "D24ENP83QQ.com.schabbauer.AMSDiveLog"
    static func read() -> EmergencySnapshot? {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                kSecAttrAccessGroup as String: group, kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return try? JSONDecoder().decode(EmergencySnapshot.self, from: data)
    }
}

struct EmergencyEntry: TimelineEntry { let date: Date; let card: EmergencySnapshot? }

struct EmergencyProvider: TimelineProvider {
    func placeholder(in context: Context) -> EmergencyEntry {
        EmergencyEntry(date: .now, card: EmergencySnapshot(trip: "Trip", start: "", end: "", lines: [["DAN", "+00 000 000"], ["Nearest chamber", "Town · +00 000"]]))
    }
    func getSnapshot(in context: Context, completion: @escaping (EmergencyEntry) -> Void) { completion(entry(for: .now)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<EmergencyEntry>) -> Void) {
        // One entry now and one at each of the next midnights of the trip, so the card appears and goes by itself.
        let cal = Calendar.current
        var entries = [entry(for: .now)]
        for n in 1...14 { if let d = cal.date(byAdding: .day, value: n, to: cal.startOfDay(for: .now)) { entries.append(entry(for: d)) } }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
    private func entry(for date: Date) -> EmergencyEntry {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX")
        let day = f.string(from: date)
        guard let c = EmergencyStore.read(), c.start <= day, day <= (c.end.isEmpty ? c.start : c.end) else { return EmergencyEntry(date: date, card: nil) }
        return EmergencyEntry(date: date, card: c)
    }
}

struct EmergencyWidgetView: View {
    let entry: EmergencyEntry
    var body: some View {
        Group {
            if let c = entry.card {
                VStack(alignment: .leading, spacing: 0) {
                    Label("Emergency", systemImage: "cross.case.fill").font(.caption.weight(.bold))
                    ForEach(Array(c.lines.prefix(3).enumerated()), id: \.offset) { _, l in
                        Text(verbatim: "\(l.first ?? ""): \(l.last ?? "")").font(.caption2).lineLimit(1).minimumScaleFactor(0.7)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Label("No trip today", systemImage: "cross.case").font(.caption)
            }
        }
        .widgetURL(URL(string: "amsdivelog://emergency"))
        .containerBackground(.clear, for: .widget)
    }
}

struct EmergencyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "EmergencyCard", provider: EmergencyProvider()) { EmergencyWidgetView(entry: $0) }
            .configurationDisplayName("Emergency card")
            .description("During a trip: the nearest chamber, DAN and the local emergency number.")
            .supportedFamilies([.accessoryRectangular])
    }
}
