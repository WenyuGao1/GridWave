import Foundation

enum EuropeanData {
    static let fuels: [String:Fuel] = [
        "Nuclear":.nuclear,"Wind offshore":.offshore,"Wind onshore":.onshore,"Wind":.wind,
        "Hydro Run-of-River":.river,"Hydro water reservoir":.reservoir,"Solar":.solar,
        "Other renewables":.renewable,"Marine":.marine,"Geothermal":.geothermal,"Biomass":.biomass,
        "Fossil gas":.gas,"Fossil hard coal":.hard,"Fossil brown coal / lignite":.lignite,
        "Fossil oil":.oil,"Fossil peat":.fossil,"Fossil oil shale":.fossil,"Fossil coal-derived gas":.fossil,
        "Waste":.waste,"Others":.other,"Other":.other
    ]
    struct Column: Decodable { let name:String; let data:[Double?] }
    struct Table: Decodable {
        let unix_seconds:[Int]
        var production_types:[Column]?
        var countries:[Column]?
        var price:[Double?]?
        var license_info:String?
        var unit:String?
        var forecast_values:[Double?]?
        var production_type:String?
        var forecast_type:String?
        var interval:Double {
            guard unix_seconds.count > 1 else { return 900 }
            return Double(unix_seconds[1]-unix_seconds[0])
        }
    }
    static func parse(_ data:Data, kind:String) throws -> [Sample] {
        let t = try JSONDecoder().decode(Table.self,from:data)
        let interval = t.interval
        guard interval > 0 else { throw GridError.invalid }
        let columns = t.production_types ?? t.countries ?? []
        if kind == "price" {
            guard t.license_info?.contains("CC BY 4.0") == true,t.license_info?.contains("SMARD") == true,
                  t.unit?.replacingOccurrences(of:" ",with:"") == "EUR/MWh" else { throw GridError.invalid }
        }
        if kind == "public_power_forecast",t.production_type != "load" { throw GridError.invalid }
        let active = columns.filter { $0.data.contains { $0 != nil } }
        let metrics = ["Load":Metric.demand,"Battery":.discharge,"Battery Consumption":.charge,
                       "Hydro pumped storage":.pumped,"Hydro pumped storage consumption":.pumping]
        let ignore = Set(["Cross border electricity trading","Residual load","Renewable share of load","Renewable share of generation"])
        return t.unix_seconds.enumerated().compactMap { i,time in
            var p = Sample(time:Date(timeIntervalSince1970:Double(time)),duration:interval)
            switch kind {
            case "public_power":
                for c in active where !ignore.contains(c.name) {
                    guard c.data.indices.contains(i),let v = c.data[i] else {
                        if fuels[c.name] != nil { p.partial = true }
                        continue
                    }
                    if let m = metrics[c.name] {
                        if m == .pumping || m == .charge { p.values[m] = abs(v) }
                        else if v >= 0 { p.values[m] = v }
                    } else if let f = fuels[c.name] {
                        if v < 0 { p.partial = true } else { p.mix[f,default:0] += v }
                    } else { p.partial = true }
                }
            case "price":
                guard let a = t.price,a.indices.contains(i),let v = a[i] else { return nil }
                p.nature = .market
                p.values[.price] = v
            case "cbpf":
                let neighbors = columns.filter { $0.name.lowercased() != "sum" }
                let flows = neighbors.compactMap { $0.data.indices.contains(i) ? $0.data[i] : nil }.map { $0*1000 }
                if !flows.isEmpty && flows.count == neighbors.count {
                    p.values[.imports] = flows.filter { $0 > 0 }.reduce(0,+)
                    p.values[.exports] = -flows.filter { $0 < 0 }.reduce(0,+)
                    p.values[.net] = flows.reduce(0,+)
                } else if let sum = columns.first(where:{$0.name == "sum"}),sum.data.indices.contains(i),let v = sum.data[i] {
                    p.values[.net] = v*1000
                }
            case "public_power_forecast":
                guard let a = t.forecast_values,a.indices.contains(i),let v = a[i],v >= 0 else { return nil }
                p.nature = .forecast
                p.values[.demand] = v
            default: return nil
            }
            return p.values.isEmpty && p.mix.isEmpty ? nil : p
        }
    }

    static func france(_ data:Data) throws -> [Sample] {
        guard let rows = (try JSONSerialization.jsonObject(with:data) as? [String:Any])?["results"] as? [[String:Any]] else { throw GridError.invalid }
        let iso = ISO8601DateFormatter()
        return rows.compactMap { r in
            func value(_ key:String) -> Double? { (r[key] as? Double) ?? Double(r[key] as? String ?? "") }
            guard let s = r["date_heure"] as? String,let time = iso.date(from:s),let demand = value("consommation"),demand >= 0 else { return nil }
            var p = Sample(time:time,duration:900,values:[.demand:demand])
            for (field,fuel) in ["fioul":Fuel.oil,"charbon":.coal,"gaz":.gas,"nucleaire":.nuclear,"eolien":.wind,"solaire":.solar,"hydraulique_fil_eau_eclusee":.river,"hydraulique_lacs":.reservoir,"bioenergies_dechets":.waste,"bioenergies_biomasse":.biomass,"bioenergies_biogaz":.biomass] {
                if let v = value(field),v >= 0 { p.mix[fuel,default:0] += v } else { p.partial = true }
            }
            p.values[.carbon] = value("taux_co2")
            p.values[.net] = value("ech_physiques")
            p.values[.charge] = value("stockage_batterie").map(abs)
            p.values[.discharge] = value("destockage_batterie")
            p.values[.pumping] = value("pompage").map(abs)
            p.values[.pumped] = value("hydraulique_step_turbinage")
            return p
        }
    }
}

enum BritishData {
    struct Rows<T:Decodable>: Decodable { let data:[T] }
    struct Demand:Decodable { let startTime,publishTime:Date; let demand:Double? }
    struct Output:Decodable { let startTime,publishTime:Date;let fuelType:String;let generation:Double? }
    struct Frequency:Decodable { let measurementTime:Date;let frequency:Double }
    struct Carbon:Decodable {
        struct Intensity:Decodable { let forecast,actual:Double? }
        let from,to:String
        let intensity:Intensity
    }
    struct Region:Decodable { let data:Rows<Carbon> }
    struct Embedded:Decodable {
        struct Record:Decodable {
            let SETTLEMENT_DATE,FORECAST_ACTUAL_INDICATOR:String
            let SETTLEMENT_PERIOD:Int
            let EMBEDDED_SOLAR_GENERATION,EMBEDDED_WIND_GENERATION:Double?
        }
        struct Content:Decodable { let records:[Record] }
        let result:Content
    }
    static func parse(_ data:Data,kind:String) throws -> [Sample] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        switch kind {
        case "MID":
            struct Price:Decodable { let startTime:Date;let dataProvider:String;let price,volume:Double? }
            return try decoder.decode(Rows<Price>.self,from:data).data.compactMap { r in
                guard r.dataProvider == "APXMIDP", (r.volume ?? 0) > 0,let price = r.price else { return nil }
                return Sample(time:r.startTime,duration:1800,values:[.price:price])
            }
        case "INDO":
            let rows = try decoder.decode(Rows<Demand>.self,from:data).data
            return Dictionary(grouping:rows,by:\.startTime).compactMap { time,rows in
                guard let r = rows.max(by:{$0.publishTime < $1.publishTime}),let v = r.demand,v >= 0 else { return nil }
                return Sample(time:time,duration:1800,published:r.publishTime,values:[.demand:v])
            }
        case "FUELHH":
            let rows = try decoder.decode([Output].self,from:data)
            let fuels:[String:Fuel] = ["CCGT":.gas,"OCGT":.gas,"COAL":.coal,"NPSHYD":.hydro,"NUCLEAR":.nuclear,"WIND":.wind,"OIL":.oil,"OTHER":.other,"BIOMASS":.biomass]
            return Dictionary(grouping:rows,by:\.startTime).map { time,rows in
                var p = Sample(time:time,duration:1800,published:rows.map(\.publishTime).max())
                var connections:[Double] = []
                let channels = Dictionary(grouping:rows,by:\.fuelType)
                for (kind,parts) in channels {
                    guard let v = parts.max(by:{$0.publishTime < $1.publishTime})?.generation else { p.partial = true;continue }
                    if kind.hasPrefix("INT") { connections.append(v) }
                    else if kind == "PS" { p.values[.pumped] = max(0,v);p.values[.pumping] = max(0,-v) }
                    else if v >= 0 { p.mix[fuels[kind] ?? .unknown,default:0] += v }
                    else { p.partial = true }
                }
                if !Set(fuels.keys).isSubset(of:channels.keys) { p.partial = true }
                if !connections.isEmpty {
                    p.values[.imports] = connections.filter{$0>0}.reduce(0,+)
                    p.values[.exports] = -connections.filter{$0<0}.reduce(0,+)
                    p.values[.net] = connections.reduce(0,+)
                }
                return p
            }
        case "FREQ":
            let rows = try decoder.decode(Rows<Frequency>.self,from:data).data
            return rows.filter { (40...60).contains($0.frequency) }.map { Sample(time:$0.measurementTime,duration:15,values:[.frequency:$0.frequency]) }
        case "NESO":
            let date = DateFormatter()
            date.locale = Locale(identifier:"en_US_POSIX")
            date.dateFormat = "yyyy-MM-dd"
            date.timeZone = TimeZone(identifier:"Europe/London")
            return try decoder.decode(Embedded.self,from:data).result.records.compactMap { row in
                guard row.FORECAST_ACTUAL_INDICATOR == "A",let start = date.date(from:row.SETTLEMENT_DATE) else { return nil }
                var p = Sample(time:start.addingTimeInterval(Double(row.SETTLEMENT_PERIOD-1)*1800),duration:1800,nature:.estimated)
                p.values[.embeddedWind] = row.EMBEDDED_WIND_GENERATION
                p.values[.embeddedSolar] = row.EMBEDDED_SOLAR_GENERATION
                return p
            }
        default:
            let rows = try kind == "regional" ? decoder.decode(Region.self,from:data).data.data : decoder.decode(Rows<Carbon>.self,from:data).data
            let f = ISO8601DateFormatter()
            func date(_ s:String) -> Date? { f.date(from:s.count == 17 ? String(s.dropLast()) + ":00Z" : s) }
            return rows.compactMap { row in
                guard let from = date(row.from),let to = date(row.to),to > from, let v = row.intensity.actual ?? row.intensity.forecast else { return nil }
                return Sample(time:from,duration:to.timeIntervalSince(from),nature:row.intensity.actual == nil ? .forecast : .estimated,values:[.carbon:v])
            }
        }
    }
}

