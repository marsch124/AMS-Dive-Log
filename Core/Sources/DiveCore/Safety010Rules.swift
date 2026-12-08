import Foundation

// 0.10 safety lane: maximum depth of a gas, a worked-out dive plan (no-stop time and stops), breath-hold tables,
// the emergency card of a trip, the pre-dive checklist and the monthly safety copy reminder.
// Everything here is CALCULATED and says so on screen; the app never calls a plan safe.

// MARK: - Gas: maximum operating depth

public enum GasMath {
    /// Metres at which the gas reaches `ppO2` bar of oxygen (sea water, 10 m per bar). `o2` in percent.
    public static func mod(o2: Int, ppO2: Double = 1.4) -> Double {
        guard o2 > 0 else { return 0 }
        return max(0, (ppO2 / (Double(o2) / 100) - 1) * 10)
    }
    /// The same, rounded DOWN to whole metres, as divers write it on the cylinder.
    public static func modShown(o2: Int, ppO2: Double = 1.4) -> Int { Int(mod(o2: o2, ppO2: ppO2).rounded(.down)) }
    /// "EAN32", "Air", "Trimix 18/45", "Oxygen".
    public static func name(o2: Int, he: Int) -> String {
        if he > 0 { return "Trimix \(o2)/\(he)" }
        if o2 == 21 { return "Air" }
        if o2 >= 99 { return "Oxygen" }
        return "EAN\(o2)"
    }
}

// MARK: - Worked-out plan: Bühlmann ZH-L16C with gradient factors

/// A square dive worked out with the Bühlmann ZH-L16C model and gradient factors: the no-stop time at a depth,
/// or the stops for a bottom time beyond it. One gas for the whole dive. Calculated — never a promise.
public struct DecoPlan: Equatable {
    public var depth: Double
    public var bottomMinutes: Double
    public var o2: Int
    public var he: Int
    public var gfLow: Double
    public var gfHigh: Double
    /// Minutes at depth before a stop is needed (999 = more than the model looks at).
    public var noStopMinutes: Int
    public var stops: [Stop]
    /// Minutes from leaving the bottom to the surface, stops included.
    public var ascentMinutes: Double
    public var needsStops: Bool { !stops.isEmpty }
}

public enum Buhlmann {
    static let surface = 1.01325
    static let vapour = 0.0627
    static let descentRate = 18.0
    static let ascentRate = 9.0

    // ZH-L16C (compartment 1b): half-times in minutes, a and b, for nitrogen and helium.
    static let n2T: [Double] = [5.0, 8.0, 12.5, 18.5, 27.0, 38.3, 54.3, 77.0, 109.0, 146.0, 187.0, 239.0, 305.0, 390.0, 498.0, 635.0]
    static let n2A: [Double] = [1.1696, 1.0, 0.8618, 0.7562, 0.62, 0.5043, 0.441, 0.4, 0.375, 0.35, 0.3295, 0.3065, 0.2835, 0.261, 0.248, 0.2327]
    static let n2B: [Double] = [0.5578, 0.6514, 0.7222, 0.7825, 0.8126, 0.8434, 0.8693, 0.891, 0.9092, 0.9222, 0.9319, 0.9403, 0.9477, 0.9544, 0.9602, 0.9653]
    static let heT: [Double] = [1.88, 3.02, 4.72, 6.99, 10.21, 14.48, 20.53, 29.11, 41.2, 55.19, 70.69, 90.34, 115.29, 147.42, 188.24, 240.03]
    static let heA: [Double] = [1.6189, 1.383, 1.1919, 1.0458, 0.922, 0.8205, 0.7305, 0.6502, 0.595, 0.5545, 0.5333, 0.5189, 0.5181, 0.5176, 0.5172, 0.5119]
    static let heB: [Double] = [0.477, 0.5747, 0.6527, 0.7223, 0.7582, 0.7957, 0.8279, 0.8553, 0.8757, 0.8903, 0.8997, 0.9073, 0.9122, 0.9171, 0.9217, 0.9267]

    struct Tissues { var n2: [Double]; var he: [Double] }

    static func ambient(_ depth: Double) -> Double { surface + max(0, depth) / 10 }

    static func start() -> Tissues {
        Tissues(n2: Array(repeating: (surface - vapour) * 0.7902, count: 16), he: Array(repeating: 0, count: 16))
    }

    /// Schreiner: the gas taken up while the depth changes evenly from `d1` to `d2` over `minutes`.
    static func move(_ t: inout Tissues, from d1: Double, to d2: Double, minutes: Double, fN2: Double, fHe: Double) {
        guard minutes > 0 else { return }
        let p0 = ambient(d1) - vapour, rate = (ambient(d2) - ambient(d1)) / minutes
        for i in 0..<16 {
            let kN = log(2) / n2T[i], kH = log(2) / heT[i]
            let piN = p0 * fN2, rN = rate * fN2
            t.n2[i] = piN + rN * (minutes - 1 / kN) - (piN - t.n2[i] - rN / kN) * exp(-kN * minutes)
            let piH = p0 * fHe, rH = rate * fHe
            t.he[i] = piH + rH * (minutes - 1 / kH) - (piH - t.he[i] - rH / kH) * exp(-kH * minutes)
        }
    }

    /// The shallowest ambient pressure the tissues allow at gradient factor `gf` (0…1).
    static func ceilingPressure(_ t: Tissues, gf: Double) -> Double {
        var worst = 0.0
        for i in 0..<16 {
            let p = t.n2[i] + t.he[i]
            guard p > 0 else { continue }
            let a = (n2A[i] * t.n2[i] + heA[i] * t.he[i]) / p
            let b = (n2B[i] * t.n2[i] + heB[i] * t.he[i]) / p
            worst = max(worst, (p - a * gf) / (gf / b + 1 - gf))
        }
        return worst
    }
    static func ceilingDepth(_ t: Tissues, gf: Double) -> Double { max(0, (ceilingPressure(t, gf: gf) - surface) * 10) }

    /// Works out a square dive: down at 18 m/min, `bottomMinutes` at `depth` (descent included), up at 9 m/min,
    /// stops every 3 m with the last at 3 m.
    public static func plan(depth: Double, bottomMinutes: Double, o2: Int = 21, he: Int = 0,
                            gfLow: Double = 0.4, gfHigh: Double = 0.85) -> DecoPlan {
        let fO2 = Double(o2) / 100, fHe = Double(he) / 100, fN2 = max(0, 1 - fO2 - fHe)
        let down = depth / descentRate
        // No-stop time: whole minutes at depth while a direct ascent is still allowed at gfHigh.
        var t = start()
        move(&t, from: 0, to: depth, minutes: down, fN2: fN2, fHe: fHe)
        var ndl = 0
        var probe = t
        while ndl < 999 {
            var next = probe
            move(&next, from: depth, to: depth, minutes: 1, fN2: fN2, fHe: fHe)
            if ceilingDepth(next, gf: gfHigh) > 0 { break }
            probe = next; ndl += 1
        }
        if ndl == 999 { ndl = 999 }
        let noStop = max(0, ndl + Int(down.rounded(.down)))

        // The dive as asked.
        t = start()
        move(&t, from: 0, to: depth, minutes: down, fN2: fN2, fHe: fHe)
        move(&t, from: depth, to: depth, minutes: max(0, bottomMinutes - down), fN2: fN2, fHe: fHe)
        var stops: [Stop] = []
        var here = depth
        var total = 0.0
        let firstCeiling = ceilingDepth(t, gf: gfLow)
        if firstCeiling <= 0 && ceilingDepth(t, gf: gfHigh) <= 0 {
            return DecoPlan(depth: depth, bottomMinutes: bottomMinutes, o2: o2, he: he, gfLow: gfLow, gfHigh: gfHigh,
                            noStopMinutes: noStop, stops: [], ascentMinutes: depth / ascentRate)
        }
        let firstStop = max(3, (firstCeiling / 3).rounded(.up) * 3)
        func gf(at d: Double) -> Double { gfHigh - (gfHigh - gfLow) * (d / firstStop) }
        var stopDepth = min(firstStop, (depth / 3).rounded(.down) * 3)
        while stopDepth >= 3 {
            let up = (here - stopDepth) / ascentRate
            move(&t, from: here, to: stopDepth, minutes: up, fN2: fN2, fHe: fHe)
            total += up; here = stopDepth
            let nextDepth = stopDepth - 3
            var minutes = 0.0
            while ceilingDepth(t, gf: gf(at: nextDepth)) > nextDepth + 0.001 && minutes < 600 {
                move(&t, from: here, to: here, minutes: 1, fN2: fN2, fHe: fHe)
                minutes += 1
            }
            if minutes > 0 {
                var s = Stop(); s.depth = stopDepth; s.minutes = minutes; s.gas = GasMath.name(o2: o2, he: he)
                stops.append(s)
            }
            total += minutes
            stopDepth = nextDepth
        }
        total += here / ascentRate
        return DecoPlan(depth: depth, bottomMinutes: bottomMinutes, o2: o2, he: he, gfLow: gfLow, gfHigh: gfHigh,
                        noStopMinutes: noStop, stops: stops, ascentMinutes: total)
    }
}

// MARK: - Breath-hold tables (dry training)

public struct HoldRound: Equatable {
    public var hold: Int   // seconds
    public var rest: Int   // seconds of breathing BEFORE this hold
}

public enum BreathTables {
    /// CO2 table: the hold stays at half the best static, the rest shrinks from 2:00 by 15 s each round.
    public static func co2(best: Int, rounds: Int = 8) -> [HoldRound] {
        let hold = roundTo5(Double(best) * 0.5)
        return (0..<rounds).map { HoldRound(hold: hold, rest: max(15, 120 - 15 * $0)) }
    }
    /// O2 table: the rest stays at 2:00, the hold grows from 40 % of the best static by equal steps to 80 %.
    public static func o2(best: Int, rounds: Int = 8) -> [HoldRound] {
        let lo = Double(best) * 0.4, hi = Double(best) * 0.8
        return (0..<rounds).map { i in
            let f = rounds > 1 ? Double(i) / Double(rounds - 1) : 0
            return HoldRound(hold: roundTo5(lo + (hi - lo) * f), rest: 120)
        }
    }
    public static func total(_ t: [HoldRound]) -> Int { t.reduce(0) { $0 + $1.hold + $1.rest } }
    static func roundTo5(_ s: Double) -> Int { max(5, Int((s / 5).rounded()) * 5) }
    /// "2:05".
    public static func clock(_ seconds: Int) -> String { String(format: "%d:%02d", max(0, seconds) / 60, max(0, seconds) % 60) }
    /// The diver's best static hold in seconds from the logged sessions, or nil.
    public static func bestStatic(_ data: AppData, diverID: String) -> Int? {
        let s = data.live(data.sessions).filter { $0.diverID == diverID }
            .flatMap(\.dives).filter { $0.discipline.uppercased() == "STA" && !$0.unclean && $0.event.isEmpty }
            .map(\.seconds).max()
        return s.map { Int($0) }.flatMap { $0 > 0 ? $0 : nil }
    }
}

// MARK: - Emergency card of a trip

public enum EmergencyRules {
    /// The trip under way today with an emergency card filled in (the latest started, if several).
    public static func current(_ trips: [Trip], today: String = Day.today) -> Trip? {
        trips.filter { !$0.emergency.isEmpty && inTrip($0, today) }.max { $0.startDay < $1.startDay }
    }
    /// Today lies within the trip's days. A trip without an end day lasts its start day only.
    public static func inTrip(_ t: Trip, _ today: String) -> Bool {
        guard t.startDay.count == 10 else { return false }
        let end = t.endDay.count == 10 ? t.endDay : t.startDay
        return t.startDay <= today && today <= end
    }
    /// The lines for the card, in the order to call: local emergency, chamber, DAN, hospital.
    public static func lines(_ e: TripEmergency) -> [(what: String, value: String)] {
        var out: [(String, String)] = []
        if !e.localEmergency.isEmpty { out.append(("Emergency number", e.localEmergency)) }
        if !e.chamber.isEmpty || !e.chamberPhone.isEmpty { out.append(("Nearest chamber", [e.chamber, e.chamberPhone].filter { !$0.isEmpty }.joined(separator: " · "))) }
        if !e.danPhone.isEmpty { out.append(("DAN", e.danPhone)) }
        if !e.hospital.isEmpty { out.append(("Hospital", e.hospital)) }
        return out
    }
}

// MARK: - Pre-dive checklist

public enum PreDiveRules {
    /// The usual buddy check before getting in: the diver's own list "On site before" from the first scuba
    /// template, else these five.
    public static func items(from templates: [ChecklistTemplate]) -> [ChecklistItem] {
        let t = templates.filter { $0.section != "freediving" }.sorted { $0.order < $1.order }.first
        if let list = t?.checklists.first(where: { $0.title.lowercased().contains("on site before") }), !list.items.isEmpty {
            return list.items.map { var i = ChecklistItem($0.text); i.done = false; return i }
        }
        return ["BCD inflates and dumps", "Weights in place", "Releases closed and known", "Air on, both regulators breathe",
                "Final OK: mask, fins, computer"].map { ChecklistItem($0) }
    }
    public static func progress(_ items: [ChecklistItem]) -> String { "\(items.filter(\.done).count) of \(items.count) ticked" }
}

// MARK: - Monthly safety copy reminder

public enum CopyReminder {
    /// True when the last safety copy is older than `days` days, or there is none.
    public static func due(last: Date?, now: Date = Date(), days: Int = 30) -> Bool {
        guard let last else { return true }
        return now.timeIntervalSince(last) > Double(days) * 86_400
    }
    /// "today", "yesterday", "5 days ago".
    public static func ago(_ last: Date, now: Date = Date()) -> String {
        let cal = Calendar.current
        let n = cal.dateComponents([.day], from: cal.startOfDay(for: last), to: cal.startOfDay(for: now)).day ?? 0
        switch n { case ..<1: return "today"; case 1: return "yesterday"; default: return "\(n) days ago" }
    }
}
