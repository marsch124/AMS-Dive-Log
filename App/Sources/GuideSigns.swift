import SwiftUI
import DiveCore

// "Signs in this app": every mark and colour that means something, drawn with the SAME view the app uses.

struct GuideSign<Sign: View>: View {
    let meaning: String
    @ViewBuilder var sign: Sign
    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            sign.frame(minWidth: 118, alignment: .leading).allowsHitTesting(false)
            Text(meaning).font(.subheadline).foregroundStyle(Look.text).fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct GuideSigns: View {
    @State private var dots = 3
    var body: some View {
        Card {
            Heading("Signs in this app", symbol: "questionmark.circle")
            Text("A colour or a mark means one thing in the whole app.").font(.subheadline).foregroundStyle(Look.quiet)
        }
        Card {
            Heading("Colours: the water of a dive", symbol: "drop")
            Text("A colour tells the water of a dive and nothing else.").font(.footnote).foregroundStyle(Look.quiet)
            GuideSign(meaning: "Tropical water: sun yellow.") { WaterLabel(water: "tropical") }
            GuideSign(meaning: "Home waters: green.") { WaterLabel(water: "home") }
            GuideSign(meaning: "Deep water and caves: blue.") { WaterLabel(water: "deep") }
            GuideSign(meaning: "Ice: white.") { WaterLabel(water: "ice") }
            GuideSign(meaning: "Pool: light blue.") { WaterLabel(water: "pool") }
            GuideSign(meaning: "A hollow ring: the dive has no water said yet.") { WaterLabel(water: "") }
            Text("The colours show on a dive row, on the band of a dive page, on the pins of the sites map and on the \"By water\" bars in Numbers.")
                .font(.footnote).foregroundStyle(Look.quiet)
        }
        Card {
            Heading("Marks on a dive", symbol: "water.waves")
            GuideSign(meaning: "A round number, a first, or a star you set by hand. It also lists the dive under Highlights.") { StarMark() }
            GuideSign(meaning: "A best guess that you have not looked at yet. Press Checked on the dive page when you have.") { ToCheckMark() }
            GuideSign(meaning: Completeness.skeleton.meaning + ".") { CompletenessMark(level: .skeleton) }
            GuideSign(meaning: Completeness.basic.meaning + ".") { CompletenessMark(level: .basic) }
            GuideSign(meaning: Completeness.full.meaning + ".") { CompletenessMark(level: .full) }
            GuideSign(meaning: "A figure the app worked out. Only air use can be typed over.") { CalculatedMark() }
            GuideSign(meaning: "A note only for you; it is not printed or shared unless you ask.") { PrivateMark() }
        }
        Card {
            Heading("Dates and lists", symbol: "calendar")
            GuideSign(meaning: "The day has passed and it is not done.") { OverdueMark() }
            GuideSign(meaning: "A chip with a tick is picked; with a plus it is not picked yet.") {
                Chip(title: "Night", symbol: "plus", on: true, action: {})
            }
            GuideSign(meaning: "A ticked square on a checklist: done. An empty square: not yet.") {
                HStack(spacing: 6) { Image(systemName: "checkmark.square.fill"); Image(systemName: "square") }
            }
            GuideSign(meaning: "A filled circle with a tick: a page of an old logbook is done, or a book is finished.") {
                HStack(spacing: 6) { Image(systemName: "checkmark.circle.fill"); Image(systemName: "circle") }
            }
            GuideSign(meaning: "A bar that fills: how far a training plan has come.") {
                ProgressView(value: 0.4).frame(width: 90)
            }
        }
        Card {
            Heading("Buttons and handles", symbol: "hand.tap")
            GuideSign(meaning: "The full-colour button is the main thing to do on a page. Its blue is a button, never a water.") {
                Button("Save") {}.buttonStyle(MainButtonStyle()).frame(width: 100)
            }
            GuideSign(meaning: "An outlined button: something else you can do.") {
                Button("Add") {}.buttonStyle(SmallButtonStyle())
            }
            GuideSign(meaning: "Five dots: a mark from 1 to 5. Press a dot to set it; press it again to clear it.") {
                MarkRow("Mark", value: $dots)
            }
            GuideSign(meaning: "Three lines: press and hold, then drag, to put things in your order.") { Image(systemName: "line.3.horizontal") }
            GuideSign(meaning: "Plain bars in Numbers: counts. Only the \"By water\" bars carry colour.") {
                RoundedRectangle(cornerRadius: 3).fill(Look.quiet).frame(width: 60, height: 10)
            }
        }
    }
}
