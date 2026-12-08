import Foundation

// 0.10: weather and sea temperature for a dive from its day and place (Open-Meteo, no key).
// The rules here never touch the network; the app's Imports010Weather does the asking. Tests use a saved JSON sample.

/// What Open-Meteo told us about one dive's day.
public struct WeatherFacts: Equatable {
    public var airTemp: Double?
    public var weatherCode: Int?
    /// Wind in m/s.
    public var wind: Double?
    public var seaTemp: Double?
    public init(airTemp: Double? = nil, weatherCode: Int? = nil, wind: Double? = nil, seaTemp: Double? = nil) {
        self.airTemp = airTemp; self.weatherCode = weatherCode; self.wind = wind; self.seaTemp = seaTemp
    }
    public var isEmpty: Bool { airTemp == nil && weatherCode == nil && wind == nil && seaTemp == nil }
}

public enum WeatherRules {
    // MARK: Words

    /// WMO weather interpretation code → plain words.
    public static func words(code: Int) -> String {
        switch code {
        case 0: return "Clear sky"
        case 1: return "Mostly clear"
        case 2: return "Partly cloudy"
        case 3: return "Overcast"
        case 45, 48: return "Fog"
        case 51, 53, 55: return "Drizzle"
        case 56, 57: return "Freezing drizzle"
        case 61: return "Light rain"
        case 63: return "Rain"
        case 65: return "Heavy rain"
        case 66, 67: return "Freezing rain"
        case 71: return "Light snow"
        case 73: return "Snow"
        case 75: return "Heavy snow"
        case 77: return "Snow grains"
        case 80, 81, 82: return "Rain showers"
        case 85, 86: return "Snow showers"
        case 95: return "Thunderstorm"
        case 96, 99: return "Thunderstorm with hail"
        default: return ""
        }
    }

    /// "Partly cloudy, wind 4 m/s"; "" when there is nothing to say.
    public static func weatherLine(code: Int?, wind: Double?) -> String {
        var parts: [String] = []
        if let code { let w = words(code: code); if !w.isEmpty { parts.append(w) } }
        if let wind, wind.isFinite { parts.append("wind \(Int(wind.rounded())) m/s") }
        return parts.joined(separator: ", ")
    }

    // MARK: Which hour

    /// The index of the hour to read: the hour of `timeIn` ("09:40" → 09:00), else midday. Times look like "2025-08-12T09:00".
    public static func hourIndex(times: [String], timeIn: String) -> Int? {
        guard !times.isEmpty else { return nil }
        var hour = 12
        if let c = DiveJoin.clock(timeIn) { hour = min(23, max(0, Int(c) / 60)) }
        let tail = String(format: "T%02d:", hour)
        return times.firstIndex { $0.contains(tail) } ?? (times.count > hour ? hour : nil)
    }

    // MARK: Parsing

    private static func hourly(_ json: Data) -> [String: Any]? {
        guard let o = try? JSONSerialization.jsonObject(with: json) as? [String: Any], o["error"] == nil else { return nil }
        return o["hourly"] as? [String: Any]
    }
    private static func number(_ h: [String: Any], _ key: String, at i: Int) -> Double? {
        guard let a = h[key] as? [Any], a.indices.contains(i) else { return nil }
        if let d = a[i] as? Double, d.isFinite { return d }
        return nil
    }

    /// The archive answer (hourly temperature_2m, weather_code, wind_speed_10m in m/s) at the dive's hour.
    public static func parseArchive(_ json: Data, timeIn: String) -> WeatherFacts? {
        guard let h = hourly(json), let times = h["time"] as? [String], let i = hourIndex(times: times, timeIn: timeIn) else { return nil }
        var f = WeatherFacts()
        f.airTemp = number(h, "temperature_2m", at: i).map { ($0 * 10).rounded() / 10 }
        f.weatherCode = number(h, "weather_code", at: i).map { Int($0) }
        f.wind = number(h, "wind_speed_10m", at: i)
        return f.isEmpty ? nil : f
    }

    /// The marine answer (hourly sea_surface_temperature) at the dive's hour; nil when the service has no value there.
    public static func parseSea(_ json: Data, timeIn: String) -> Double? {
        guard let h = hourly(json), let times = h["time"] as? [String], let i = hourIndex(times: times, timeIn: timeIn),
              let v = number(h, "sea_surface_temperature", at: i) else { return nil }
        return (v * 10).rounded() / 10
    }

    // MARK: Which dives, which places

    /// Sites that are not the sea: no sea temperature is asked for.
    public static func isFreshWater(_ site: Site) -> Bool {
        let fresh: Set<String> = ["lake", "quarry", "pool", "mine", "river", "spring"]
        return site.kinds.contains { fresh.contains($0.lowercased()) } || site.water == "pool"
    }

    /// A full day and a place with a position.
    public static func canAsk(_ dive: Dive, site: Site?) -> Bool {
        guard Day.isExact(dive.day), let s = site, let la = s.latitude, let lo = s.longitude else { return false }
        return abs(la) <= 90 && abs(lo) <= 180
    }

    /// For the batch: something it could fill is empty (water only counts at a sea site).
    public static func needsFill(_ dive: Dive, site: Site?) -> Bool {
        guard canAsk(dive, site: site), let site else { return false }
        return dive.airTemp == nil || (dive.waterTemp == nil && !isFreshWater(site))
    }

    // MARK: Putting it in

    /// Fills ONLY what is empty. Returns the field names filled ("waterTemp", "airTemp", "weather"), also added to `dive.fetched`.
    @discardableResult
    public static func fill(_ f: WeatherFacts, into dive: inout Dive, freshWater: Bool) -> [String] {
        var done: [String] = []
        if dive.waterTemp == nil, !freshWater, let t = f.seaTemp { dive.waterTemp = t; done.append("waterTemp") }
        if dive.airTemp == nil, let t = f.airTemp { dive.airTemp = t; done.append("airTemp") }
        let line = weatherLine(code: f.weatherCode, wind: f.wind)
        if dive.weather.isEmpty, !line.isEmpty { dive.weather = line; done.append("weather") }
        for n in done where !dive.fetched.contains(n) { dive.fetched.append(n) }
        return done
    }

    /// At save: a field the diver changed (or emptied) is no longer "from Open-Meteo". `old` is the dive as stored before the edit.
    public static func stillFetched(_ fetched: [String], old: Dive?, new: Dive) -> [String] {
        guard let old else { return fetched }
        return fetched.filter { name in
            switch name {
            case "waterTemp": return old.waterTemp == new.waterTemp && new.waterTemp != nil
            case "airTemp": return old.airTemp == new.airTemp && new.airTemp != nil
            case "weather": return old.weather == new.weather && !new.weather.isEmpty
            default: return true
            }
        }
    }

    // MARK: Addresses

    private static func url(_ base: String, _ q: [(String, String)]) -> URL? {
        var c = URLComponents(string: base)
        c?.queryItems = q.map { URLQueryItem(name: $0.0, value: $0.1) }
        return c?.url
    }
    private static func pos(_ v: Double) -> String { String(format: "%.3f", v) }

    public static func archiveURL(latitude: Double, longitude: Double, day: String) -> URL? {
        url("https://archive-api.open-meteo.com/v1/archive", [
            ("latitude", pos(latitude)), ("longitude", pos(longitude)), ("start_date", day), ("end_date", day),
            ("hourly", "temperature_2m,weather_code,wind_speed_10m"), ("wind_speed_unit", "ms"), ("timezone", "auto")])
    }
    /// The marine service; `era5` asks for the long ocean record (1940 on) when the default has nothing for an old day.
    public static func marineURL(latitude: Double, longitude: Double, day: String, era5: Bool) -> URL? {
        var q: [(String, String)] = [("latitude", pos(latitude)), ("longitude", pos(longitude)), ("start_date", day), ("end_date", day),
                                     ("hourly", "sea_surface_temperature"), ("timezone", "auto")]
        if era5 { q.append(("models", "era5_ocean")) }
        return url("https://marine-api.open-meteo.com/v1/marine", q)
    }
}
