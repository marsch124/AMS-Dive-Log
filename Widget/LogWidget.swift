import WidgetKit
import SwiftUI

/// The "Log a dive" button for the iPhone's home screen and lock screen. It holds no data: a tap opens the app
/// straight in a new dive (amsdivelog://log/scuba) or a new freediving session (…/free).
struct LogEntry: TimelineEntry { let date: Date }

struct LogProvider: TimelineProvider {
    func placeholder(in context: Context) -> LogEntry { LogEntry(date: .now) }
    func getSnapshot(in context: Context, completion: @escaping (LogEntry) -> Void) { completion(LogEntry(date: .now)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<LogEntry>) -> Void) {
        completion(Timeline(entries: [LogEntry(date: .now)], policy: .never))
    }
}

private let deepBlue = Color(red: 7 / 255, green: 30 / 255, blue: 61 / 255)
// The two logbooks' colours, as in the app: royal blue for scuba, hot pink for freediving.
private let scubaBlue = Color(red: 0x3D / 255, green: 0x7B / 255, blue: 1)
private let freePink = Color(red: 1, green: 0x3D / 255, blue: 0x9A / 255)
private let scubaURL = URL(string: "amsdivelog://log/scuba")!
private let freeURL = URL(string: "amsdivelog://log/free")!

struct LogWidgetView: View {
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    Image(systemName: "plus").font(.headline)
                    Text("Dive").font(.caption2)
                }
            }
            .widgetURL(scubaURL)
            .containerBackground(.clear, for: .widget)
        case .accessoryRectangular:
            Label("Log a dive", systemImage: "plus.circle")
                .font(.headline)
                .widgetURL(scubaURL)
                .containerBackground(.clear, for: .widget)
        case .systemMedium:
            HStack(spacing: 8) {
                Link(destination: scubaURL) { button("Log a dive", symbol: "water.waves", colour: scubaBlue) }
                Link(destination: freeURL) { button("Log freediving", symbol: "lungs.fill", colour: freePink) }
            }
            .containerBackground(deepBlue, for: .widget)
        default:
            button("Log a dive", symbol: "water.waves", colour: scubaBlue)
                .widgetURL(scubaURL)
                .containerBackground(deepBlue, for: .widget)
        }
    }

    private func button(_ title: String, symbol: String, colour: Color) -> some View {
        VStack(spacing: 4) {
            Image(systemName: symbol).font(.system(size: 34, weight: .semibold))
            Text(title).font(.headline).multilineTextAlignment(.center)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(colour, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct LogDiveWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LogDive", provider: LogProvider()) { _ in LogWidgetView() }
            .configurationDisplayName("Log a dive")
            .description("Opens a new dive, ready to fill in.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

@main
struct DiveLogWidgets: WidgetBundle {
    var body: some Widget { LogDiveWidget(); EmergencyWidget() }
}
