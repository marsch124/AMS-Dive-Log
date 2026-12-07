import SwiftUI
import DiveCore

// The "logbook" lane lives in the Logbook*.swift files:
//   ScubaLogScreen (list) — LogbookList.swift      DivePage — LogbookDivePage.swift
//   DiveEditor — LogbookEditor.swift               DrawingSheet — LogbookDrawing.swift
// The names and inputs other parts call are documented on the types themselves.
// This file holds the small pieces of the new full-colour look that the logbook screens share.

enum LogbookLook {
    /// Words and symbols ON a water colour: navy on the light waters, white on the deep blue.
    static func ink(_ w: Water) -> Color { w == .deep ? .white : Look.bg }

    /// The colour of a kind of dive (a tick). Never the amber of "To check", the red of "Overdue" or the star's marigold.
    static func tint(_ t: DiveTick) -> Tint {
        switch t {
        case .deco: .orange
        case .trimix: .magenta
        case .nitrox: .lime
        case .wreck: .coral
        case .cave: .violet
        case .night: .periwinkle
        case .drift: .ice
        case .boat: .sky
        case .liveaboard: .rose
        case .teaching: .pink
        case .photo: .paper
        case .altitude: .lime
        case .drysuit: .periwinkle
        }
    }

    /// Year headings take turns in colour.
    static func yearTint(_ year: String) -> Tint {
        let all: [Tint] = [.coral, .sky, .lime, .violet, .pink, .orange, .rose, .periwinkle]
        return all[(Int(year) ?? 0) % all.count]
    }

    /// The colour of a kind of gear.
    static func gearTint(_ kind: String) -> Tint {
        let all: [Tint] = [.orange, .sky, .periwinkle, .coral, .lime, .pink, .violet, .paper, .rose, .ice, .magenta]
        let i = GearKind.allCases.firstIndex { $0.rawValue == kind } ?? 0
        return all[i % all.count]
    }
}

/// The water of a dive as a large rounded square in the water's own colour, with the kind's symbol in it.
struct LogbookWaterMark: View {
    let water: String
    var size: CGFloat = 38
    var body: some View {
        if let w = Water.of(water) {
            Image(systemName: FilledSymbol.of(w.symbol))
                .font(.system(size: size * 0.54, weight: .semibold))
                .foregroundStyle(LogbookLook.ink(w))
                .frame(width: size, height: size)
                .background(Look.water(w), in: RoundedRectangle(cornerRadius: size * 0.28))
                .accessibilityLabel(w.title)
        } else {
            Image(systemName: "water.waves")
                .font(.system(size: size * 0.54, weight: .semibold))
                .foregroundStyle(Tint.periwinkle.color)
                .frame(width: size, height: size)
                .background(Look.field, in: RoundedRectangle(cornerRadius: size * 0.28))
                .overlay(RoundedRectangle(cornerRadius: size * 0.28).strokeBorder(Tint.periwinkle.color, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])))
                .accessibilityLabel("Water not said")
        }
    }
}

/// A kind of dive as a small full-colour badge (read only).
struct LogbookTickBadge: View {
    let tick: DiveTick?
    let raw: String
    var body: some View {
        let tint = tick.map(LogbookLook.tint) ?? .periwinkle
        HStack(spacing: 3) {
            Image(systemName: FilledSymbol.of(tick?.symbol ?? "tag")).font(.caption.weight(.bold))
            Text(tick?.title ?? raw).font(.caption.weight(.semibold))
        }
        .foregroundStyle(tint.ink)
        .padding(.horizontal, 7).frame(minHeight: 22)
        .background(tint.color, in: Capsule())
    }
}

/// A water choice in its own colour: filled when chosen, an outline when not.
struct LogbookWaterChip: View {
    let water: Water
    let on: Bool
    let action: () -> Void
    var body: some View {
        let c = Look.water(water)
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: on ? "checkmark" : FilledSymbol.of(water.symbol)).font(.footnote.weight(.bold))
                Text(water.title).font(.subheadline.weight(on ? .semibold : .regular))
            }
            .padding(.horizontal, 8).frame(minHeight: 34)
            .foregroundStyle(on ? LogbookLook.ink(water) : Look.text)
            .background(on ? c : c.opacity(0.14), in: Capsule())
            .overlay(Capsule().strokeBorder(c, lineWidth: 1.5))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// A fact that the app worked out: the figure, and "ƒ calculated" under it so the mark sits inside the fact.
struct LogbookFact: View {
    let name: String
    let value: String
    var calculated = false
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Fact(name, value)
            if calculated {
                HStack(spacing: 5) { Color.clear.frame(width: 32, height: 1); CalculatedMark() }
            }
        }
    }
}

/// A row of a page that leads somewhere (or is picked): a large badge, a name, a few words under it.
struct LogbookRowLook: View {
    let symbol: String
    let tint: Tint
    let title: String
    var caption = ""
    var trailing: String? = "chevron.right"
    var body: some View {
        HStack(spacing: 8) {
            IconBadge(symbol: FilledSymbol.of(symbol), tint: tint, size: 36)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Look.text).lineLimit(2)
                if !caption.isEmpty { Text(caption).font(.caption.weight(.medium)).foregroundStyle(tint.color) }
            }
            Spacer(minLength: 0)
            if let trailing { Image(systemName: trailing).font(.footnote.weight(.bold)).foregroundStyle(tint.color) }
        }
        .padding(4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Look.field.opacity(0.55), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(tint.color.opacity(0.5), lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 10))
    }
}

/// A small heading inside a card: a 26-pt badge and a few words in colour.
struct LogbookSubHeading: View {
    let title: String
    let symbol: String
    let tint: Tint
    var body: some View {
        HStack(spacing: 5) {
            IconBadge(symbol: FilledSymbol.of(symbol), tint: tint, size: 26)
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(tint.color)
        }
        .accessibilityAddTraits(.isHeader)
    }
}
