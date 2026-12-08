import SwiftUI
import DiveCore

/// Asks Open-Meteo (free, no key) for the weather and the sea temperature of a dive's day and place.
/// Only the position and the day are sent. URLSession only.
enum Imports010Weather {
    struct Failure: Error { let words: String }

    /// Answers kept for the same place and day, so the batch asks once for several dives.
    actor Cache {
        var archive: [String: Data] = [:]
        var sea: [String: Data?] = [:]
        func archive(_ k: String) -> Data? { archive[k] }
        func setArchive(_ k: String, _ d: Data) { archive[k] = d }
        func hasSea(_ k: String) -> Bool { sea[k] != nil }
        func sea(_ k: String) -> Data? { sea[k] ?? nil }
        func setSea(_ k: String, _ d: Data?) { sea[k] = .some(d) }
    }

    /// One request, with plain words when it fails. `pause` keeps to about one request a second.
    private static func get(_ url: URL?, pause: Bool) async throws -> Data {
        guard let url else { throw Failure(words: "The address for the weather service could not be made.") }
        if pause { try? await Task.sleep(nanoseconds: 1_050_000_000) }
        var req = URLRequest(url: url); req.timeoutInterval = 25
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            if let http = resp as? HTTPURLResponse {
                if http.statusCode == 429 { throw Failure(words: "Open-Meteo says too many questions were asked. Try again in a few minutes.") }
                if http.statusCode >= 500 { throw Failure(words: "Open-Meteo is not answering right now. Try again later.") }
                if http.statusCode >= 400 { return Data() }   // no data for this place or day
            }
            return data
        } catch let f as Failure { throw f
        } catch {
            throw Failure(words: "Could not reach Open-Meteo. Check the internet connection and try again.")
        }
    }

    /// The facts for a dive. `sea` false for lakes. Throws only for network trouble; "no data" is an empty result.
    static func facts(for dive: Dive, site: Site, sea wantSea: Bool, cache: Cache, pause: Bool) async throws -> WeatherFacts {
        guard let la = site.latitude, let lo = site.longitude else { return WeatherFacts() }
        let key = String(format: "%.3f,%.3f,%@", la, lo, dive.day)
        var wait = pause
        var out = WeatherFacts()
        var data: Data? = await cache.archive(key)
        if data == nil {
            data = try await get(WeatherRules.archiveURL(latitude: la, longitude: lo, day: dive.day), pause: wait); wait = true
            await cache.setArchive(key, data ?? Data())
        }
        if let data, let f = WeatherRules.parseArchive(data, timeIn: dive.timeIn) { out = f }
        if wantSea {
            if await !cache.hasSea(key) {
                var found: Data? = try await get(WeatherRules.marineURL(latitude: la, longitude: lo, day: dive.day, era5: false), pause: wait)
                wait = true
                if WeatherRules.parseSea(found ?? Data(), timeIn: dive.timeIn) == nil {
                    // The default models may start late; the ocean record goes back to 1940.
                    found = try await get(WeatherRules.marineURL(latitude: la, longitude: lo, day: dive.day, era5: true), pause: wait)
                }
                await cache.setSea(key, found)
            }
            if let s = await cache.sea(key) { out.seaTemp = WeatherRules.parseSea(s, timeIn: dive.timeIn) }
        }
        return out
    }
}

// MARK: - On the dive page

/// "Fill in weather and water from Open-Meteo": fills only empty fields and marks them as from Open-Meteo.
struct Imports010WeatherFill: View {
    let dive: Dive
    @EnvironmentObject var store: Store
    @State private var busy = false
    @State private var message: String?

    var body: some View {
        let site = store.data.site(dive.siteID)
        VStack(alignment: .leading, spacing: 4) {
            if !dive.fetched.isEmpty {
                let names = dive.fetched.compactMap { ["waterTemp": "water", "airTemp": "air", "weather": "weather"][$0] }
                HStack(spacing: 6) { CalculatedMark(); Text("\(names.joined(separator: ", ")) from Open-Meteo").font(.footnote).foregroundStyle(Look.quiet) }
            }
            if WeatherRules.canAsk(dive, site: site), let site {
                Button { Task { await run(site) } } label: {
                    Label(busy ? "Asking Open-Meteo …" : "Fill in weather and water from Open-Meteo", systemImage: "cloud.sun")
                }
                .buttonStyle(SmallButtonStyle()).disabled(busy).accessibilityIdentifier("dive.weatherFill")
                Text(message ?? "Sends this dive's place and day to Open-Meteo. Only empty fields are filled.")
                    .font(.footnote).foregroundStyle(Look.quiet)
            }
        }
    }

    private func run(_ site: Site) async {
        busy = true; defer { busy = false }
        let fresh = WeatherRules.isFreshWater(site)
        do {
            let f = try await Imports010Weather.facts(for: dive, site: site, sea: !fresh, cache: .init(), pause: false)
            guard var d = store.data.dive(dive.id) else { return }
            let done = WeatherRules.fill(f, into: &d, freshWater: fresh)
            if !done.isEmpty { store.put(d, in: \.dives, action: "weather filled in") }
            var words: [String] = []
            if done.isEmpty { words.append(f.isEmpty && f.seaTemp == nil ? "Open-Meteo has no data for this day and place." : "Nothing was empty, or nothing new was found.") }
            else { words.append("Filled in: " + done.compactMap { ["waterTemp": "water", "airTemp": "air", "weather": "weather"][$0] }.joined(separator: ", ") + ".") }
            if fresh { words.append("No water temperature for lakes.") }
            else if f.seaTemp == nil, d.waterTemp == nil { words.append("Open-Meteo has no sea temperature for this day and place.") }
            message = words.joined(separator: " ")
        } catch let e as Imports010Weather.Failure { message = e.words
        } catch { message = "Something went wrong. Nothing was changed." }
    }
}

// MARK: - In Settings

/// "Fill in weather for older dives": runs through dives with an empty water or air temperature and a place with a position.
struct Imports010WeatherBatchCard: View {
    @EnvironmentObject var store: Store
    @State private var running = false
    @State private var stop = false
    @State private var done = 0
    @State private var total = 0
    @State private var report: String?

    var body: some View {
        Card {
            Heading("Weather for older dives", symbol: "cloud.sun.fill")
            Text("Asks Open-Meteo for the air and sea temperature and the weather of dives that have a full day and a place with a position. Typed values are never replaced. The place and day of each dive are sent to Open-Meteo, one question a second.")
                .font(.footnote).foregroundStyle(Look.quiet)
            if running { Text("\(Num.grouped(done)) of \(Num.grouped(total))").font(.subheadline.weight(.semibold)).accessibilityIdentifier("settings.weatherBatch.progress") }
            if let report { Text(report).font(.subheadline) }
            if running {
                Button { stop = true } label: { Label("Stop", systemImage: "stop.circle") }.buttonStyle(SmallButtonStyle())
            } else {
                Button { Task { await run() } } label: { Label("Fill in weather for older dives", systemImage: "cloud.sun") }
                    .buttonStyle(MainButtonStyle()).accessibilityIdentifier("settings.weatherBatch")
            }
        }
    }

    private func run() async {
        report = nil; stop = false; running = true; done = 0
        defer { running = false }
        let list = store.data.live(store.data.dives).filter { WeatherRules.needsFill($0, site: store.data.site($0.siteID)) }
            .sorted { ($0.siteID, $0.day) < ($1.siteID, $1.day) }
        total = list.count
        if list.isEmpty { report = "No dives need it: every dive with a place and a full day already has its temperatures."; return }
        let cache = Imports010Weather.Cache()
        var filled = 0, noData = 0, pending: [Dive] = []
        // What was fetched, kept per dive; filled into the dive as it is AT SAVE TIME, so an edit made meanwhile stays.
        var found: [(id: String, facts: WeatherFacts, fresh: Bool)] = []
        func flush() {
            let ready = found.compactMap { x -> Dive? in
                guard var now = store.data.dive(x.id) else { return nil }
                return WeatherRules.fill(x.facts, into: &now, freshWater: x.fresh).isEmpty ? nil : now
            }
            if !ready.isEmpty { store.putAll(ready, in: \.dives, action: "weather filled in") }
            found = []
        }
        var failure: String?
        for d in list {
            if stop { break }
            guard let site = store.data.site(d.siteID) else { done += 1; continue }
            let fresh = WeatherRules.isFreshWater(site)
            do {
                let f = try await Imports010Weather.facts(for: d, site: site, sea: !fresh && d.waterTemp == nil, cache: cache, pause: true)
                var mine = store.data.dive(d.id) ?? d
                if !WeatherRules.fill(f, into: &mine, freshWater: fresh).isEmpty { found.append((d.id, f, fresh)); filled += 1 } else { noData += 1 }
            } catch let e as Imports010Weather.Failure { failure = e.words; break
            } catch { failure = "Something went wrong."; break }
            done += 1
            if found.count >= 25 { flush() }
        }
        flush()
        _ = pending
        var words = "Filled in \(Num.grouped(filled)) \(filled == 1 ? "dive" : "dives"), \(Num.grouped(noData)) had no data."
        if stop { words = "Stopped. " + words }
        if let failure { words = failure + " " + words }
        report = words
    }
}
