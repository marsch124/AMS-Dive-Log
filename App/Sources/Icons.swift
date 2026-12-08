import SwiftUI

// Every field, fact and heading in the app has its own LARGE icon in its own colour.
// The icon is found from the NAME of the field ("Food", "Water", "How I feel" …), so a new field
// gets its icon by itself. The first line below whose word is in the name wins: put the longer,
// more exact words ABOVE the short ones. A name no line knows gets the part's own tag icon —
// then add a line for it here (Tools/icon-check.sh lists the names without a line).

struct FieldIcon {
    let symbol: String
    let tint: Tint

    /// The icon of a field or fact, from its name. `unit` helps with the bare "Water" and "Air" (°C = a temperature).
    /// The LONGEST word that fits wins ("dive number" beats "last"); a word only counts at the start of a word
    /// ("ice" is not in "service").
    static func of(_ name: String, unit: String = "") -> FieldIcon {
        let n = name.lowercased()
        if unit.contains("°C") { return n.contains("air") ? FieldIcon(symbol: "thermometer.sun.fill", tint: .orange) : FieldIcon(symbol: "thermometer.medium", tint: .red) }
        return best(n).map { FieldIcon(symbol: $0.symbol, tint: $0.tint) } ?? FieldIcon(symbol: "tag.fill", tint: .silver)
    }
    /// True when no line knows this name (for the check script).
    static func isUnknown(_ name: String) -> Bool { best(name.lowercased()) == nil }

    private static func best(_ n: String) -> Line? {
        var hit: Line?
        var length = 0
        for line in table {
            for w in line.words where w.count > length && startsAWord(w, in: n) { hit = line; length = w.count }
        }
        return hit
    }
    private static func startsAWord(_ w: String, in n: String) -> Bool {
        var from = n.startIndex
        while let r = n.range(of: w, range: from..<n.endIndex) {
            if r.lowerBound == n.startIndex || !n[n.index(before: r.lowerBound)].isLetter { return true }
            from = n.index(after: r.lowerBound)
        }
        return false
    }

    private struct Line { let words: [String]; let symbol: String; let tint: Tint }
    private static func l(_ words: String, _ symbol: String, _ tint: Tint) -> Line {
        Line(words: words.split(separator: "|").map { String($0) }, symbol: symbol, tint: tint)
    }

    // swiftlint:disable line_length
    private static let table: [Line] = [
        // — body and mind —
        // ▼ lane free adds its lines here ▼
        l("every dive|best", "trophy.fill", .marigold),
        l("clean training|clean dive", "checkmark.seal.fill", .green),
        l("competition|starts", "flag.checkered", .coral),
        l("weight|weights", "scalemass.fill", .amber),
        l("hold time|breath hold|breath-hold", "hourglass", .pink),
        l("kind of session", "square.stack.3d.up.fill", .pink),
        l("judges card|white card|yellow card|red card", "rectangle.portrait.fill", .ice),
        l("placing", "medal.fill", .marigold),
        l("exercise", "figure.flexibility", .lime),
        l("planned session|planned", "calendar.badge.checkmark", .amber),
        l("penalty|penalties", "exclamationmark.triangle.fill", .orange),
        // ▲ lane free ▲
        l("food|eaten|meal", "fork.knife", .orange),
        l("how i feel|what i felt|feeling|felt|mood", "face.smiling.inverse", .marigold),
        l("mind|stress|calm", "brain.head.profile", .violet),
        l("body", "figure.arms.open", .coral),
        l("sleep", "bed.double.fill", .periwinkle),
        l("readiness", "bolt.heart.fill", .lime),
        l("breath|lungs|breathe", "lungs.fill", .pink),
        l("oxygen in the blood|oxygen before|oxygen after|pulse and oxygen", "waveform.path.ecg", .rose),
        l("pulse|heart", "heart.fill", .red),
        l("contraction", "waveform.path", .magenta),
        l("equalis", "ear.fill", .coral),
        l("unwell|symptom", "bandage.fill", .red),
        l("near miss|something happened|what happened|hazard|penalt|not clean", "exclamationmark.triangle.fill", .amber),
        l("allerg", "allergens", .amber),
        l("medicine", "pills.fill", .pink),
        l("blood group", "drop.fill", .red),
        l("doctor", "stethoscope", .sky),
        l("insurance|policy", "shield.lefthalf.filled", .green),
        l("emergency|who to call", "staroflife.fill", .red),
        l("medical|health|conditions a helper", "cross.case.fill", .red),

        // — the water and the day —
        // ▼ lane logbook adds its lines here ▼
        l("to check|hard to read", "questionmark.circle.fill", .amber),
        l("stop at", "pause.circle.fill", .orange),
        l("shown", "list.number", .sky),
        // ▲ lane logbook ▲
        l("temperature", "thermometer.medium", .red),
        l("wave", "water.waves", .sky),
        l("height of the water|tide", "water.waves.and.arrow.up", .sky),
        l("current", "wind", .ice),
        l("visibility", "eye.fill", .lime),
        l("weather", "cloud.sun.fill", .marigold),
        l("ice notes|ice thickness|ice", "snowflake", .ice),
        l("altitude", "mountain.2.fill", .paper),
        l("conditions", "cloud.sun.rain.fill", .periwinkle),
        l("by water|colours|which look", "paintpalette.fill", .pink),
        l("water", "drop.fill", .royal),

        // — depth and time —
        l("narcotic depth|deepest for", "arrow.down.to.line.circle.fill", .violet),
        l("average depth", "arrow.down.forward", .sky),
        l("stop depth|stops", "pause.circle.fill", .amber),
        l("depth curve|profile", "chart.xyaxis.line", .royal),
        l("depth|deepest|reach", "arrow.down.to.line", .royal),
        l("distance", "ruler.fill", .lime),
        l("turn at|turn pressure", "arrow.uturn.backward.circle.fill", .orange),
        l("penetration", "arrow.right.to.line", .violet),
        l("hours in the water|in the water|under water", "figure.open.water.swim", .sky),
        l("dive time|bottom time|run time|runtime|total time|started after", "timer", .violet),
        l("time of day|time", "clock.fill", .violet),
        l("valid until|schedule|repeats|every", "calendar.badge.clock", .coral),
        l("remind", "bell.fill", .amber),
        l("week|monday|day|date|when|bought|given|started|starts|start|end|next days|last|first", "calendar", .coral),

        // — gas and kit —
        // ▼ lane kit adds its lines here ▼
        l("way up|ascent", "arrow.up.to.line", .sky),
        l("item", "checkmark.circle.fill", .amber),
        l("health conditions|conditions to know", "heart.text.square.fill", .red),
        // ▲ lane kit ▲
        l("oxygen units|oxygen pressure", "gauge.with.dots.needle.67percent", .green),
        l("oxygen", "o.circle.fill", .green),
        l("helium", "h.circle.fill", .magenta),
        l("air use|gas needed|gas plan", "gauge.with.dots.needle.33percent", .lime),
        l("pressure|filled to", "gauge.with.dots.needle.67percent", .orange),
        l("gas", "bubbles.and.sparkles.fill", .lime),
        l("cylinder|tank", "cylinder.fill", .amber),
        l("air", "wind", .ice),
        l("suit", "tshirt.fill", .orange),
        l("weight", "scalemass.fill", .silver),
        l("line", "point.topleft.down.to.point.bottomright.curvepath.fill", .paper),
        l("dive computer", "applewatch", .periwinkle),
        l("service|test every|visual test|what was done", "wrench.and.screwdriver.fill", .orange),
        l("serial", "barcode", .silver),
        l("maker|company", "building.2.fill", .periwinkle),
        l("model", "shippingbox.fill", .paper),
        l("cost|price", "banknote.fill", .green),
        l("kept in", "archivebox.fill", .paper),
        l("charging", "battery.100percent.bolt", .lime),
        l("equipment|used as|used", "wrench.and.screwdriver.fill", .orange),

        // — places —
        // ▼ lane story adds its lines here ▼
        l("clubs|club", "flag.2.crossed.fill", .orange),
        l("dives of the project|project dives", "water.waves", .royal),
        // ▲ lane story ▲
        l("coordinates|latitude|longitude|where on the map", "location.fill", .green),
        l("map", "map.fill", .green),
        l("country|countries", "globe.europe.africa.fill", .sky),
        l("region", "map.fill", .lime),
        l("wreck", "ferry.fill", .paper),
        l("cave or mine|cave", "mountain.2.fill", .violet),
        l("boat", "sailboat.fill", .sky),
        l("entry|getting in", "figure.walk", .lime),
        l("dive centre|worked at", "building.2.fill", .periwinkle),
        l("dive sites|place|site", "mappin.and.ellipse", .green),
        l("trips together|trip", "airplane", .sky),

        // — people —
        l("safety diver|buddies and safety", "lifepreserver.fill", .red),
        l("student", "person.3.fill", .magenta),
        l("teacher|instructor|teaching|course|taught", "graduationcap.fill", .magenta),
        l("signed|signature", "signature", .paper),
        l("buddies|buddy|people|team|group|divers|together|others", "person.2.fill", .violet),
        l("guide", "figure.wave", .lime),
        l("role", "person.text.rectangle.fill", .periwinkle),
        l("phone", "phone.fill", .green),
        l("email", "envelope.fill", .sky),
        l("web|link", "link", .sky),
        l("whose|who|diver|your name|partner|mine", "person.fill", .violet),

        // — papers and records —
        // ▼ lane papers adds its lines here ▼
        l("instructor ratings|rating", "graduationcap.fill", .magenta),
        l("other papers|papers", "doc.text.fill", .periwinkle),
        l("led to", "arrow.right.circle.fill", .lime),
        // ▲ lane papers ▲
        l("agency", "building.columns.fill", .lime),
        l("certificat|card|kind of paper", "person.text.rectangle.fill", .lime),
        l("level", "stairs", .lime),
        l("rules|version of the rules", "list.bullet.clipboard.fill", .periwinkle),
        l("announced", "megaphone.fill", .orange),
        l("reached|done by|finished", "checkmark.seal.fill", .green),
        l("points", "rosette", .marigold),
        l("goal of the week|goal", "target", .red),
        l("discipline", "figure.pool.swim", .pink),
        l("personal best|records|top |deepest i logged", "trophy.fill", .marigold),
        l("star", "star.fill", .marigold),
        l("highlight", "star.fill", .marigold),
        l("per year|numbers|by kind|sessions", "chart.bar.fill", .ice),
        l("dive number|number|value", "number", .periwinkle),

        // — words and pictures —
        // ▼ lane books adds its lines here ▼
        l("pages done|pages|page", "doc.on.doc.fill", .paper),
        l("dives typed|typed", "keyboard.fill", .coral),
        l("to check", "questionmark.circle.fill", .amber),
        // ▲ lane books ▲
        l("cover photo|photo|sketch", "photo.fill", .magenta),
        l("video", "video.fill", .magenta),
        l("logbook page|scan", "doc.text.image.fill", .paper),
        l("book to read", "book.fill", .paper),
        l("journal", "book.closed.fill", .paper),
        l("logbook|book", "books.vertical.fill", .paper),
        l("learned", "lightbulb.fill", .marigold),
        l("look back", "arrow.counterclockwise.circle.fill", .periwinkle),
        l("follow up|to-do|checklist|lists|templates", "checklist", .amber),
        l("plan and what happened|plan in words|plan", "list.clipboard.fill", .amber),
        l("sea life|latin name|kind seen", "fish.fill", .coral),
        l("story|words|about this|notes|note|what it says|own notes|facts|details|detail", "note.text", .paper),
        l("search", "magnifyingglass", .silver),
        l("title|name|under the title", "textformat", .silver),
        l("kind|what|state|mark|for", "square.grid.2x2.fill", .periwinkle),

        // — the app itself —
        // ▼ lane rest adds its lines here ▼
        l("owner", "person.crop.circle.fill", .pink),
        // ▲ lane rest ▲
        l("last synced|sync|storage|icloud", "icloud.fill", .sky),
        l("safety cop|proof that a copy", "externaldrive.fill", .green),
        l("change log|earlier imports", "clock.arrow.circlepath", .periwinkle),
        l("import|bring in|files", "square.and.arrow.down.fill", .lime),
        l("how it works", "questionmark.circle.fill", .sky),
        l("what's new", "sparkles", .marigold),
        l("signs in this app", "signpost.right.fill", .orange),
        l("board", "square.grid.2x2.fill", .royal),
        l("buttons and handles", "hand.tap.fill", .pink),
        l("version|app", "info.circle.fill", .silver),
        l("scuba|dives|dive", "water.waves", .royal),
        l("freediving|apnea", "lungs.fill", .pink),
        l("joined", "arrow.triangle.merge", .lime),
        l("not given to a diver", "person.fill.questionmark", .silver),
    ]
    // swiftlint:enable line_length

    /// Every symbol the table uses (the check script asks the system whether each one exists).
    static var allSymbols: [String] { Array(Set(table.map(\.symbol) + ["thermometer.sun.fill", "thermometer.medium", "tag.fill"])).sorted() }
}

/// The filled twin of an outline symbol ("map" → "map.fill"), when Apple has one: in a full-colour square the filled one reads better.
enum FilledSymbol {
    static func of(_ symbol: String) -> String {
        if symbol.hasPrefix("ams.") || symbol.hasSuffix(".fill") || symbol.contains(".fill.") { return symbol }
        let filled = symbol + ".fill"
        #if os(macOS)
        return NSImage(systemSymbolName: filled, accessibilityDescription: nil) != nil ? filled : symbol
        #else
        return UIImage(systemName: filled) != nil ? filled : symbol
        #endif
    }
}
