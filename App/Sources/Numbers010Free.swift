import SwiftUI
import Charts
import DiveCore

// 0.10, numbers lane: the personal best over time, one step chart for each discipline.

struct Numbers010BestCurves: View {
    let diverID: String
    @EnvironmentObject var store: Store
    var body: some View {
        let disciplines = BestCurve.disciplines(store.data, diverID: diverID)
        if !disciplines.isEmpty {
            Card {
                Heading("Best over time", symbol: "chart.line.uptrend.xyaxis")
                Text("Each step is a clean training dive that beat every earlier one. Sessions with only a year or month as day are left out.").font(.footnote).foregroundStyle(Look.quiet)
                ForEach(disciplines, id: \.self) { dis in curve(dis) }
            }
            .part(.marigold)
            .accessibilityIdentifier("free.bestCurve")
        }
    }

    private func curve(_ dis: String) -> some View {
        let steps = BestCurve.steps(store.data, diverID: diverID, discipline: dis)
        let tint = Discipline.of(dis)?.tint ?? .marigold
        let seconds = Discipline.of(dis)?.measure == .seconds
        let days = steps.compactMap { Day.date($0.day) }
        let end = max(days.max() ?? Date(), Date())
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(verbatim: dis).font(.headline).foregroundStyle(tint.color)
                Text(Discipline.of(dis)?.title ?? "").font(.footnote).foregroundStyle(Look.quiet)
            }
            Text(BestCurve.sentence(steps, discipline: dis)).font(.footnote).foregroundStyle(Look.quiet)
            Chart {
                ForEach(steps) { s in
                    if let x = Day.date(s.day) {
                        LineMark(x: .value("Day", x), y: .value(seconds ? "Seconds" : "Metres", s.value)).interpolationMethod(.stepEnd).foregroundStyle(tint.color)
                        PointMark(x: .value("Day", x), y: .value(seconds ? "Seconds" : "Metres", s.value)).foregroundStyle(tint.color).symbolSize(50)
                    }
                }
                // The best stands until today: the last step runs on to the right.
                if let last = steps.last { RuleMark(xStart: .value("Day", Day.date(last.day) ?? end), xEnd: .value("Day", end), y: .value("Best", last.value)).foregroundStyle(tint.color).lineStyle(StrokeStyle(lineWidth: 2)) }
            }
            .chartYAxis {
                AxisMarks { v in
                    AxisGridLine().foregroundStyle(Look.line)
                    AxisValueLabel { if let n = v.as(Double.self) { Text(verbatim: FreeFormat.value(n, discipline: dis)).foregroundStyle(Look.quiet) } }
                }
            }
            .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { _ in AxisGridLine().foregroundStyle(Look.line); AxisValueLabel(format: .dateTime.year()).foregroundStyle(Look.quiet) } }
            .chartPlotStyle { $0.padding(.trailing, 14) }
            .frame(height: 130)
            .accessibilityLabel(BestCurve.sentence(steps, discipline: dis))
        }
        .padding(.vertical, 2)
    }
}
