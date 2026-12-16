import Foundation

#if GRIDWAVE_PREVIEW
// Ad-hoc builds have no signing team and cannot use its shared container.
let prefs = UserDefaults.standard
#else
let groupID = "MFT37D6L3R.com.wenyugao.GridPulse"
let prefs = UserDefaults(suiteName: groupID) ?? .standard
#endif
final class ResourceMarker {}
let resources = Bundle(for: ResourceMarker.self)
var language: String {
    let preferred = prefs.string(forKey: "language") ?? "system"
    return preferred == "system" ? (Locale.preferredLanguages.first?.hasPrefix("zh") == true ? "zh-Hans" : "en") : preferred
}
func L(_ key: String) -> String {
    guard let path = resources.path(forResource: language, ofType: "lproj") else { return key }
    return Bundle(path: path)?.localizedString(forKey: key, value: key, table: nil) ?? key
}
enum Provider: String, Codable {
    case gb, europe, rte, carbon, market, monthly, annual, eia, ons
    var title: String {
        switch self {
        case .gb: return "Elexon · NESO"
        case .europe: return "Energy-Charts.info"
        case .rte: return "RTE · éCO₂mix"
        case .market: return "SMARD.de · Energy-Charts.info"
        case .carbon: return "NESO · Carbon Intensity"
        case .monthly,.annual: return "Ember"
        case .eia: return "U.S. EIA-930"
        case .ons: return "ONS Brasil"
        }
    }
}
struct Zone: Identifiable, Hashable, Codable {
    let id, country, continent, tz: String
    let lat, lon: Double
    let provider: Provider
    var label: String?
    var market: String?
    var period: String?
    var archived: Bool { provider == .monthly || provider == .annual }
    var interval: TimeInterval {
        switch provider {
        case .gb,.carbon: return 1800
        case .eia,.ons: return 3600
        default: return 900
        }
    }
    var ttl: TimeInterval {
        switch provider {
        case .annual,.monthly: return 86400 * 7
        case .ons: return 43200
        case .gb,.carbon: return 1200
        case .market: return 900
        case .eia: return 2700
        default: return 900
        }
    }
    var timeZone: TimeZone { TimeZone(identifier: tz) ?? .gmt }
    var displayZone: TimeZone {
        if archived { return .gmt }
        switch prefs.string(forKey: "time") {
        case "utc": return .gmt
        case "local": return .autoupdatingCurrent
        default: return timeZone
        }
    }
    func name(_ locale: String) -> String {
        let nation = Locale(identifier:locale).localizedString(forRegionCode:country) ?? country
        if let label {
            let path = resources.path(forResource:locale,ofType:"lproj")
            return path.flatMap(Bundle.init(path:))?.localizedString(forKey:label,value:label,table:nil) ?? label
        }
        return nation
    }
    var title: String { name(language) }
    var subtitle: String {
        switch provider {
        case .monthly: return L("Monthly") + " · " + (period ?? "")
        case .annual: return L("Annual") + " · " + (period ?? "")
        case .carbon: return L("Regional forecast")
        case .market: return L("Day-ahead market")
        case .eia: return L("Hourly demand · API key")
        case .ons: return L("Delayed") + " · ONS"
        case .gb: return L("GB transmission system")
        case .rte: return L("Mainland France")
        case .europe: return L("Public grid")
        }
    }
    var flag: String {
        guard prefs.object(forKey:"flags") as? Bool != false, country.count == 2 else { return "" }
        return String(String.UnicodeScalarView(country.unicodeScalars.compactMap { UnicodeScalar($0.value + 127397) })) + " "
    }
    func matches(_ s: String) -> Bool {
        s.isEmpty || [id,country,name("en"),name("zh-Hans"),subtitle,market ?? "",provider.title,
                      Locale(identifier:"zh-Hans").localizedString(forRegionCode:country) ?? "",
                      Locale(identifier:"en").localizedString(forRegionCode:country) ?? ""].contains { $0.localizedCaseInsensitiveContains(s) }
    }
    func stamp(_ date: Date, short: Bool = false) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.timeZone = displayZone
        f.dateFormat = archived ? (provider == .monthly ? "yyyy-MM" : "yyyy") : (short ? "HH:mm" : "MM-dd HH:mm z")
        return f.string(from:date)
    }
    var defaultMetric: Metric {
        switch provider {
        case .carbon: return .carbon
        case .market: return .price
        case .annual,.monthly: return .generation
        default: return .demand
        }
    }
    var spans: [Int] {
        switch provider {
        case .gb,.europe,.market,.eia,.ons: return [1,7,30]
        case .annual: return [3650]
        case .monthly: return [365]
        default: return [1]
        }
    }
}
enum Catalog {
    static let all: [Zone] = {
        guard let url = resources.url(forResource:"Catalog", withExtension:"json"),
              let data = try? Data(contentsOf:url),
              let zones = try? JSONDecoder().decode([Zone].self,from:data) else { return [] }
        return zones
    }()
    static let index = Dictionary(uniqueKeysWithValues:all.map{ ($0.id,$0) })
    static func zone(_ id: String) -> Zone {
        index[id] ?? index["GB"] ?? Zone(id:"GB",country:"GB",continent:"Europe",tz:"Europe/London",lat:54,lon:-2,provider:.gb,label:"Great Britain")
    }
    static let initial = ["GB","DE","FR"]
}
enum Fuel: String, Codable, CaseIterable, Identifiable {
    case onshore = "Onshore wind", offshore = "Offshore wind", wind = "Wind", solar = "Solar", river = "Run of river", reservoir = "Reservoir", hydro = "Hydro", nuclear = "Nuclear", gas = "Natural gas", hard = "Hard coal", coal = "Coal", lignite = "Lignite", oil = "Oil", biomass = "Biomass", geothermal = "Geothermal", marine = "Marine", waste = "Waste", fossil = "Other fossil", renewable = "Other renewables", other = "Other", unknown = "Unknown", battery = "Battery", pumped = "Pumped storage", imports = "Imports", exports = "Exports"
    var id: String { rawValue }
    var group: Fuel {
        switch self {
        case .offshore,.onshore: return .wind
        case .river,.reservoir: return .hydro
        case .hard,.lignite: return .coal
        default: return self
        }
    }
    var green: Bool { [.wind,.solar,.hydro,.geothermal,.marine,.biomass,.renewable].contains(group) }
    var fossilFuel: Bool { [.gas,.coal,.oil,.fossil].contains(group) }
    var domestic: Bool { ![.imports,.exports,.battery,.pumped].contains(self) }
}
enum Metric: String, Codable, CaseIterable, Identifiable {
    case demand = "Demand", generation = "Generation", renewables = "Renewable share", clean = "Low-carbon share", carbon = "Carbon intensity", price = "Wholesale price", wind = "Wind", solar = "Solar", nuclear = "Nuclear", frequency = "Frequency", windShare = "Wind share", solarShare = "Solar share", nuclearShare = "Nuclear share", fossil = "Fossil share", greenMW = "Renewables", cleanMW = "Low carbon", net = "Net imports", imports = "Gross imports", exports = "Gross exports", charge = "Battery charging", discharge = "Battery discharging", pumping = "Pumping", pumped = "Pumped generation", capacity = "Installed capacity", embeddedWind = "Embedded wind", embeddedSolar = "Embedded solar"
    var id: String { rawValue }
    var share: Bool { [.renewables,.clean,.fossil,.windShare,.solarShare,.nuclearShare].contains(self) }
    static let menu = Array(allCases.prefix(10))
    static let compare: [Metric] = [.demand,.generation,.renewables,.clean,.carbon,.windShare,.solarShare,.nuclearShare,.fossil,.price]
    func unit(_ zone: Zone) -> String {
        if share { return "%" }
        switch self {
        case .carbon: return zone.archived ? "gCO₂e/kWh" : "gCO₂/kWh"
        case .price: return zone.provider == .gb ? "£/MWh" : "€/MWh"
        case .frequency: return "Hz"
        default: return zone.archived && self != .capacity ? "MWh" : "MW"
        }
    }
    func format(_ value: Double?, _ zone: Zone, compact: Bool = false) -> String {
        guard let value, value.isFinite else { return "—" }
        var suffix = unit(zone)
        var number = value
        if suffix == "MW" || suffix == "MWh" {
            let choice = prefs.string(forKey:suffix) ?? "Auto"
            let level = choice == "Auto" ? (abs(value) >= 1e6 ? 2 : abs(value) >= 1e3 ? 1 : 0) : (choice.hasPrefix("T") ? 2 : choice.hasPrefix("G") ? 1 : 0)
            suffix = ["M","G","T"][level] + suffix.dropFirst()
            number /= [1.0,1000,1e6][level]
        }
        if compact && self == .carbon { suffix = zone.archived ? "gCO₂e" : "gCO₂" }
        if number == 0 { number = 0 }
        let d = self == .frequency || self == .price ? 2 : self == .carbon ? 0 : prefs.object(forKey:"precision") as? Int ?? 1
        return String(format:"%.*f",max(0,min(3,d)),number) + (share ? "" : " ") + suffix
    }
}
enum Nature: String,Codable { case reported = "Reported", estimated = "Estimated", forecast = "Forecast", market = "Day-ahead" }
enum Freshness: String,Codable {
    case live = "Near Live", delayed = "Delayed", historical = "Historical", missing = "Unavailable"
}
struct Sample: Codable, Identifiable {
    var time: Date
    var duration: TimeInterval
    var nature: Nature = .reported
    var published: Date?
    var mix: [Fuel:Double] = [:]
    var values: [Metric:Double] = [:]
    var partial = false
    var id: Date { time }
    var grouped: [Fuel:Double] {
        mix.reduce(into:[:]) { if $1.key.domestic { $0[$1.key.group,default:0] += $1.value } }
    }
    var total: Double? {
        if let official = values[.generation] { return official }
        let valid = mix.filter { $0.key.domestic }
        return valid.isEmpty || partial ? nil : valid.values.reduce(0,+)
    }
    func percent(_ part: Double?) -> Double? {
        guard let t = total, t > 0, let part else { return nil }
        return part * 100 / t
    }
    func value(_ m: Metric) -> Double? {
        if let v = values[m] { return v }
        if m == .generation { return total }
        if partial || mix.isEmpty { return nil }
        switch m {
        case .wind: return grouped[.wind]
        case .solar: return mix[.solar]
        case .nuclear: return mix[.nuclear]
        case .windShare: return percent(value(.wind))
        case .solarShare: return percent(value(.solar))
        case .nuclearShare: return percent(value(.nuclear))
        case .greenMW,.cleanMW,.fossil:
            let parts = mix.filter { m == .fossil ? $0.key.fossilFuel : $0.key.green || (m == .cleanMW && $0.key == .nuclear) }
            guard !parts.isEmpty else { return nil }
            let sum = parts.values.reduce(0,+)
            return m == .fossil ? percent(sum) : sum
        case .renewables: return percent(value(.greenMW))
        case .clean: return percent(value(.cleanMW))
        default: return nil
        }
    }
    var freshUntil: Date {
        time.addingTimeInterval(duration + max(duration, duration < 60 ? 300 : 1200))
    }
    func freshness(_ zone: Zone, now: Date = Date()) -> Freshness {
        if zone.archived { return .historical }
        if time > now && nature != .forecast && nature != .market { return .missing }
        return now > freshUntil ? .delayed : .live
    }
}
struct Report: Codable {
    var zoneID: String
    var points: [Sample]
    var fetched = Date()
    var issues: [String] = []
    var zone: Zone { Catalog.zone(zoneID) }
    func series(_ metric: Metric, forecast: Bool = false, now:Date = Date()) -> [Sample] {
        points.filter { ($0.nature == .forecast) == forecast && (forecast || $0.time <= now) && $0.value(metric) != nil }
    }
    func current(_ metric: Metric, now:Date = Date()) -> Sample? {
        points.last { $0.nature != .forecast && $0.time <= now && $0.value(metric) != nil }
            ?? (zone.provider == .carbon ? points.last { $0.time <= now && $0.value(metric) != nil } : nil)
    }
    var mix: Sample? { points.last { $0.time <= Date() && $0.nature != .forecast && !$0.mix.isEmpty && $0.total != nil } }
    func text(_ metric: Metric, compact: Bool = false, now:Date = Date()) -> String {
        metric.format(current(metric,now:now)?.value(metric),zone,compact:compact)
    }
    var latest: Sample? { current(zone.defaultMetric) ?? mix ?? points.last(where: { $0.time <= Date() }) }
    func comparable(_ metric: Metric) -> String {
        if zone.archived { return zone.provider.rawValue + (current(metric).map { zone.stamp($0.time) } ?? "-") }
        if metric == .price { return zone.provider == .gb ? "GBP-MID" : "EUR-DA" }
        return zone.provider.rawValue
    }
}

func energyMWh(_ mw: Double, seconds: TimeInterval) -> Double? {
    mw.isFinite && seconds > 0 && seconds.isFinite ? mw * seconds / 3600 : nil
}
extension Date {
    var epoch: Int { Int(timeIntervalSince1970) }
    var isoMinute: String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withFullDate,.withTime,.withTimeZone,.withColonSeparatorInTime,.withDashSeparatorInDate]
        return f.string(from:self).replacingOccurrences(of: #":[0-9]{2}Z$"#,with:"Z",options:.regularExpression)
    }
}

