import SwiftUI
import DiveCore

// "Signs in this app": every mark and colour that means something, drawn with the SAME view the app uses.

struct GuideSign<Sign: View>: View {
    let meaning: String
    @ViewBuilder var sign: Sign
    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            sign.frame(minWidth: 118, alignment: .leading).allowsHitTesting(false)
            Text(meaning).font(.subheadline).foregroundStyle(Look.text).fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct GuideSigns: View {
    @State private var dots = 3
    var body: some View {
        Card {
            TintedHeading(title: "Signs in this app", symbol: "signpost.right.fill", tint: .orange)
            Text("Colours on parts and fields are decoration; only the marks below carry a meaning.").font(.subheadline).foregroundStyle(Look.quiet)
        }
        Card {
            TintedHeading(title: "Colours of the parts", symbol: "paintpalette.fill", tint: .pink)
            Text("Every part of the app has its own colour: its tile, headings, buttons and cards.").font(.footnote).foregroundStyle(Look.quiet)
            Flow(spacing: 6) {
                ForEach(Part.allCases) { p in
                    HStack(spacing: 4) {
                        IconBadge(symbol: FilledSymbol.of(p.symbol), tint: p.tint, size: 28)
                        Text(p.title).font(.footnote.weight(.semibold)).foregroundStyle(p.tint.color)
                    }
                }
            }
        }
        Card {
            TintedHeading(title: "Colours of the fields", symbol: "square.grid.2x2.fill", tint: .periwinkle)
            Text("Every field has its own icon and colour. These colours are decoration and mean nothing more.").font(.footnote).foregroundStyle(Look.quiet)
            FactGrid(minimum: 130) {
                Fact("Food", "Fish and rice")
                Fact("Temperature", "26 °C")
                Fact("How I feel", "Calm")
                Fact("Waves", "Small")
            }
        }
        Card {
            TintedHeading(title: "The water of a dive", symbol: "drop.fill", tint: .royal)
            Text("The round dot is the water of a dive, and nothing else.").font(.footnote).foregroundStyle(Look.quiet)
            GuideSign(meaning: "Tropical water: sun yellow.") { WaterLabel(water: "tropical") }
            GuideSign(meaning: "Home waters: green.") { WaterLabel(water: "home") }
            GuideSign(meaning: "Deep water and caves: blue.") { WaterLabel(water: "deep") }
            GuideSign(meaning: "Ice: white.") { WaterLabel(water: "ice") }
            GuideSign(meaning: "Pool: light blue.") { WaterLabel(water: "pool") }
            GuideSign(meaning: "A hollow ring: no water said yet.") { WaterLabel(water: "") }
            Text("It shows on dive rows, dive pages, site pins and the \"By water\" bars in Numbers.").font(.footnote).foregroundStyle(Look.quiet)
        }
        Card {
            TintedHeading(title: "Marks on a dive", symbol: "star.fill", tint: .marigold)
            GuideSign(meaning: "The golden star: a round number, a first, or set by hand. It joins Highlights.") { StarMark() }
            GuideSign(meaning: "Amber: a best guess that someone still has to look at. Press Checked when you have.") { ToCheckMark() }
            GuideSign(meaning: "A figure the app worked out. Only air use can be typed over.") { CalculatedMark() }
            GuideSign(meaning: "A note only for you; it is not printed or shared unless you ask.") { PrivateMark() }
            GuideSign(meaning: Completeness.skeleton.meaning + ".") { CompletenessMark(level: .skeleton) }
            GuideSign(meaning: Completeness.basic.meaning + ".") { CompletenessMark(level: .basic) }
            GuideSign(meaning: Completeness.full.meaning + ".") { CompletenessMark(level: .full) }
        }
        Card {
            TintedHeading(title: "Dates and lists", symbol: "calendar", tint: .coral)
            GuideSign(meaning: "Red: the day has passed and it is not done.") { OverdueMark() }
            GuideSign(meaning: "A chip with a tick is picked; a chip without a tick is not picked yet.") {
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
            TintedHeading(title: "Buttons and handles", symbol: "hand.tap.fill", tint: .pink)
            GuideSign(meaning: "The full-colour button is the main thing to do on a page, in the colour of its part.") {
                Button("Save") {}.buttonStyle(MainButtonStyle()).frame(width: 100)
            }
            GuideSign(meaning: "An outlined button: something else you can do.") {
                Button("Add") {}.buttonStyle(SmallButtonStyle())
            }
            GuideSign(meaning: "Five dots: a mark from 1 to 5. Press a dot to set it; press it again to clear it.") {
                MarkRow("Mark", value: $dots)
            }
            GuideSign(meaning: "A question mark in a circle at the top of a part: How it works, opened at that part. On the Mac it says \"How it works\".") {
                Image(systemName: "questionmark.circle")
            }
            GuideSign(meaning: "A pressure gauge: Equipment. (The wrench stays for Service.)") { Image(systemName: "gauge.open.with.lines.needle.33percent") }
            GuideSign(meaning: "A dashed box on a dive's top band: a place for a signature picture. Drag a photo onto the page to fill it.") {
                RoundedRectangle(cornerRadius: 6).strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])).frame(width: 28, height: 28)
            }
            GuideSign(meaning: "A magenta frame over a dive: let go and the photos or videos you hold are added to this dive.") {
                RoundedRectangle(cornerRadius: 6).strokeBorder(Tint.magenta.color, lineWidth: 3).frame(width: 28, height: 28)
            }
            GuideSign(meaning: "A rose numbered pin on a project's map: where its dives were. Dives at the same spot share one pin.") {
                PinMark(number: 3)
            }
            GuideSign(meaning: "A larger pin with a yellow ring: the pin you tapped. A small panel under the map shows its dives, each with its photos to swipe through, and they stand out in the list below the map.") {
                PinMark(number: 3, chosen: true)
            }
            GuideSign(meaning: "A rose frame round a project's map: tap the map to put the dive there.") {
                RoundedRectangle(cornerRadius: 8).strokeBorder(Tint.rose.color, lineWidth: 3).frame(width: 40, height: 28)
            }
            GuideSign(meaning: "A violet button \"Let your buddy sign\": hand the device to your buddy to sign.") {
                Image(systemName: "signature").foregroundStyle(Tint.violet.color)
            }
            GuideSign(meaning: "Three lines: press and hold, then drag, to put things in your order.") { Image(systemName: "line.3.horizontal") }
            GuideSign(meaning: "Coloured bars in Numbers: counts. Each chart picks its own colours; only \"By water\" uses the water's.") {
                HStack(spacing: 3) {
                    ForEach([Tint.royal, .pink, .marigold, .green], id: \.self) { RoundedRectangle(cornerRadius: 3).fill($0.color).frame(width: 14, height: 10) }
                }
            }
        }
    }
}
