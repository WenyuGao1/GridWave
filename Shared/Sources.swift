import Foundation

struct Sources: DataProvider {
    static let eiaPath = "https://api.eia.gov/v2/electricity/rto/region-data/data/"
    static func eia(_ code:String, days:Int, key:String) async throws -> [Sample] {
        let data = try await HTTP.get(eiaPath,["api_key":key,"frequency":"hourly","data[0]":"value","facets[type][]":"D","facets[respondent][]":code,"sort[0][column]":"period","sort[0][direction]":"desc","length":String(days*24)])
        return try parseEIA(data,code:code)
    }
    static func parseEIA(_ data:Data,code:String) throws -> [Sample] {
        struct Record:Decodable { let period,respondent,type:String;let value:String?;let unit:String
            enum CodingKeys:String,CodingKey { case period,respondent,type,value,unit = "value-units" }
        }
        struct Payload:Decodable { struct Body:Decodable { let data:[Record] }; let response:Body }
        let iso = ISO8601DateFormatter()
        return try JSONDecoder().decode(Payload.self,from:data).response.data.compactMap { r in
            guard r.type == "D",r.respondent == code,r.unit == "megawatthours",let v = Double(r.value ?? ""),v.isFinite,v >= 0,
                  let end = iso.date(from:r.period+":00:00Z") else { return nil }
            // EIA uses hour-ending UTC. MWh over exactly one hour gives the mean MW.
            return Sample(time:end.addingTimeInterval(-3600),duration:3600,values:[.demand:v])
        }
    }
    static func test(_ name:String,token:String) async throws -> Bool {
        if name == "EIA" { return try await !eia("PJM",days:1,key:token).isEmpty }
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX"); f.timeZone = .gmt;f.dateFormat = "yyyyMMdd'0000'"
        let data = try await HTTP.get("https://web-api.tp.entsoe.eu/api",["documentType":"A65","processType":"A16","outBiddingZone_Domain":"10Y1001A1001A83F","periodStart":f.string(from:Date().addingTimeInterval(-86400)),"periodEnd":f.string(from:Date()),"securityToken":token])
        return String(decoding:data,as:UTF8.self).contains("<TimeSeries>")
    }
    static func archive(_ zone:Zone) throws -> [Sample] {
        struct Period:Decodable { var t,seconds:Int;var mix,values:[String:Double] }
        guard let url = resources.url(forResource:zone.id,withExtension:"json",subdirectory:"Archive") else { throw GridError.empty }
        return try JSONDecoder().decode([Period].self,from:Data(contentsOf:url)).map { row in
            var p = Sample(time:Date(timeIntervalSince1970:Double(row.t)),duration:Double(row.seconds))
            for (key,v) in row.mix { if let f = Fuel(rawValue:key), v >= 0 { p.mix[f] = v } }
            for (key,v) in row.values { if let m = Metric(rawValue:key) { p.values[m] = v } }
            return p
        }
    }
    static func brazil(_ data:Data,code:String,days:Int) -> [Sample] {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX");f.timeZone = TimeZone(identifier:"America/Sao_Paulo");f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        let lines = String(decoding:data,as:UTF8.self).split(whereSeparator:\.isNewline).reversed()
        var points:[Sample] = []
        for line in lines where line.hasPrefix(code+" ") || line.hasPrefix(code+";") {
            let a = line.split(separator:";",omittingEmptySubsequences:false)
            guard a.count == 9,let t = f.date(from:String(a[2])),let demand = Double(a[7]),demand >= 0 else { continue }
            var p = Sample(time:t,duration:3600,values:[.demand:demand])
            for (i,fuel) in [Fuel.hydro,.unknown,.wind,.solar].enumerated() {
                if let v = Double(a[3+i]),v >= 0 { p.mix[fuel] = v } else { p.partial = true }
            }
            points.append(p)
            if points.count >= days*24 { break }
        }
        return points
    }
    struct Part {
        let kind:String
        let run:() async throws -> [Sample]
    }
    func load(_ zone:Zone,days:Int,now:Date) async throws -> Report {
        let start = now.addingTimeInterval(-Double(days)*86400)
        let tomorrow = now.addingTimeInterval(86400)
        var requests:[Part] = []
        var report = Report(zoneID:zone.id,points:[])
        let ec = "https://api.energy-charts.info/"
        let gb = "https://data.elexon.co.uk/bmrs/api/v1/"
        let ci = "https://api.carbonintensity.org.uk/"
        func add(_ kind:String,_ action:@escaping () async throws -> [Sample]) { requests.append(Part(kind:kind,run:action)) }
        func europe(_ kind:String,_ extra:[String:String],end:Date? = nil) {
            add(kind) {
                var args = extra
                args["start"] = String(start.epoch)
                args["end"] = String((end ?? now).epoch)
                return try EuropeanData.parse(await HTTP.get(ec+kind,args),kind:kind)
            }
        }
        switch zone.provider {
        case .monthly,.annual:
            report.points = try Self.archive(zone)
        case .eia:
            guard let key = Vault.read("EIA") else { throw GridError.keyRequired }
            report.points = try await Self.eia(String(zone.id.dropFirst(3)),days:days,key:key)
        case .ons:
            let year = Calendar(identifier:.gregorian).component(.year,from:now)
            report.points = try await BrazilFiles.shared.load(year:year,code:String(zone.id.dropFirst(3)),days:days)
        case .gb:
            let times = ["publishDateTimeFrom":start.isoMinute,"publishDateTimeTo":now.isoMinute]
            add("INDO") {
                if days > 27 {
                    let mid = now.addingTimeInterval(-15*86400).isoMinute
                    var points:[Sample] = []
                    for pair in [(start.isoMinute,mid),(mid,now.isoMinute)] {
                        points += try BritishData.parse(await HTTP.get(gb+"datasets/INDO",["publishDateTimeFrom":pair.0,"publishDateTimeTo":pair.1]),kind:"INDO")
                    }
                    return points
                }
                return try BritishData.parse(await HTTP.get(gb+"datasets/INDO",times),kind:"INDO")
            }
            add("FUELHH") { try BritishData.parse(await HTTP.get(gb+"datasets/FUELHH/stream",times),kind:"FUELHH") }
            add("MID") {
                let data = try await HTTP.get(gb+"datasets/MID",["from":max(start,now.addingTimeInterval(-86400*7)).isoMinute,"to":now.isoMinute])
                return try BritishData.parse(data,kind:"MID")
            }
            add("Carbon Intensity") {
                let until = days == 30 ? now : tomorrow
                return try BritishData.parse(await HTTP.get(ci+"intensity/"+start.isoMinute+"/"+until.isoMinute),kind:"carbon")
            }
            if days == 1 {
                add("FREQ") { try BritishData.parse(await HTTP.get(gb+"system/frequency",["from":now.addingTimeInterval(-900).isoMinute,"to":now.isoMinute]),kind:"FREQ") }
                add("NESO") {
                    let params = ["resource_id":"177f6fa4-ae49-4182-81ea-0c6b35f26ca6","sort":"_id desc","limit":"100","filters":"{\"FORECAST_ACTUAL_INDICATOR\":\"A\"}"]
                    return try BritishData.parse(await HTTP.get("https://api.neso.energy/api/3/action/datastore_search",params),kind:"NESO")
                }
            }
        case .carbon:
            add("NESO") { try BritishData.parse(await HTTP.get(ci+"regional/intensity/"+start.isoMinute+"/"+tomorrow.isoMinute+"/regionid/"+zone.id.dropFirst(3)),kind:"regional") }
        case .europe,.market:
            if zone.provider == .europe {
                let code = zone.country.lowercased()
                europe("public_power",["country":code])
                if days == 1 {
                    europe("cbpf",["country":code])
                    if ["DE","FR"].contains(zone.id) {
                        europe("public_power_forecast",["country":code,"production_type":"load","forecast_type":"day-ahead"],end:tomorrow)
                    }
                }
            }
            if let market = zone.market { europe("price",["bzn":market],end:tomorrow) }
        case .rte:
            add("RTE") {
                let uri = "https://odre.opendatasoft.com/api/explore/v2.1/catalog/datasets/eco2mix-national-tr/records"
                return try EuropeanData.france(await HTTP.get(uri,["where":"consommation is not null","order_by":"date_heure desc","limit":"100"]))
            }
        }
        await withTaskGroup(of:([Sample],String?).self) { group in
            for part in requests {
                group.addTask {
                    do {
                        let points = try await part.run()
                        return (points,points.isEmpty ? part.kind : nil)
                    } catch { return ([],part.kind + " · " + L((error as? GridError)?.message ?? "Unexpected response")) }
                }
            }
            for await (items,error) in group {
                report.points += items
                if let error { report.issues.append(error) }
            }
        }
        // One row per instant and nature. Never sum overlapping sources.
        var unique:[String:Sample] = [:]
        for p in report.points where p.time <= now || p.nature == .market || p.nature == .forecast {
            let key = "\(p.time.epoch)-\(p.nature.rawValue)-\(p.duration)"
            if var current = unique[key] {
                current.values.merge(p.values,uniquingKeysWith:{ a,_ in a })
                if current.mix.isEmpty { current.mix = p.mix; current.partial = p.partial }
                unique[key] = current
            } else { unique[key] = p }
        }
        report.points = unique.values.sorted { $0.time < $1.time }
        if report.points.isEmpty {
            #if PROBE
            print(report.issues)
            #endif
            throw GridError.empty
        }
        return report
    }
}

actor BrazilFiles {
    static let shared = BrazilFiles()
    private var pending: Task<Data,Error>?
    func load(year:Int,code:String,days:Int) async throws -> [Sample] {
        let task = pending ?? Task {
            try await HTTP.get("https://ons-aws-prod-opendata.s3.amazonaws.com/dataset/balanco_energia_subsistema_ho/BALANCO_ENERGIA_SUBSISTEMA_\(year).csv")
        }
        pending = task
        defer { pending = nil }
        return Sources.brazil(try await task.value,code:code,days:days)
    }
}
