import XCTest
import SwiftUI
import WidgetKit

private struct Failure: DataProvider {
    func load(_ zone:Zone,days:Int,now:Date) async throws -> Report { throw GridError.offline }
}
private actor Counter:DataProvider {
    var count = 0
    func load(_ zone:Zone,days:Int,now:Date) async throws -> Report {
        count += 1
        try await Task.sleep(nanoseconds:5_000_000)
        return Report(zoneID:zone.id,points:[Sample(time:now,duration:1800,values:[.demand:100])])
    }
}
final class GridWaveTests:XCTestCase {
    let gb = Catalog.zone("GB")
    let now = Date()
    func fixture(_ name:String) throws -> Data {
        let url = try XCTUnwrap(Bundle(for:Self.self).url(forResource:name,withExtension:nil,subdirectory:"Fixtures"))
        return try Data(contentsOf:url)
    }
    func dict(_ file:String) throws -> [String:Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with:fixture(file)) as? [String:Any])
    }
    func country(_ id:String) throws -> [Sample] {
        let d = try XCTUnwrap(dict("europe.json")[id])
        return try EuropeanData.parse(JSONSerialization.data(withJSONObject:d),kind:"public_power")
    }
    func testCatalog() throws {
        XCTAssertEqual(Catalog.all.count,372)
        XCTAssertEqual(Catalog.index.count,Catalog.all.count)
        XCTAssertTrue(Catalog.all.allSatisfy{TimeZone(identifier:$0.tz) != nil})
        XCTAssertTrue(Catalog.zone("CN-Y").matches("中国"))
        XCTAssertTrue(Catalog.zone("GB").matches("Great Britain"))
        XCTAssertFalse(Catalog.zone("GB").archived)
        XCTAssertEqual(Catalog.zone("DE").market,"DE-LU")
        XCTAssertNil(Catalog.index["DK"])
    }
    func testAllArchives() throws {
        let archives = Catalog.all.filter(\.archived)
        XCTAssertEqual(archives.count,297)
        for z in archives {
            let points = try Sources.archive(z)
            XCTAssertFalse(points.isEmpty,z.id)
            XCTAssertEqual(points.last.map { z.stamp($0.time) },z.period,z.id)
            XCTAssertTrue(points.allSatisfy { $0.freshness(z) == .historical })
        }
        XCTAssertEqual(try Sources.archive(Catalog.zone("CN-M")).last?.value(.generation),860346000)
    }
    func testAllEuropeanSources() throws {
        let data = try dict("europe.json")
        XCTAssertEqual(data.count,34)
        for k in data.keys {
            let points = try country(k)
            XCTAssertTrue(points.contains { $0.value(.demand) != nil },k)
            XCTAssertTrue(points.contains { $0.total != nil },k)
        }
    }
    func testPowerAndTimeAgainstOfficialEndpoints() throws {
        let match = try dict("match.json")
        let gbRows = try BritishData.parse(fixture("gb.json"),kind:"INDO")
        let reference = try XCTUnwrap(match["GB"] as? [String:Any])
        let p = try XCTUnwrap(gbRows.max(by:{$0.time < $1.time}))
        XCTAssertEqual(p.time.isoMinute,"2026-12-15T20:00Z")
        XCTAssertEqual(reference["initialDemandOutturn"] as? Double,p.value(.demand))
        XCTAssertEqual(p.published?.timeIntervalSince(p.time),1800)
        for k in ["DE","FR"] {
            let p = try XCTUnwrap(country(k).last)
            let ref = try XCTUnwrap(match[k] as? [String:Any])
            let values = try XCTUnwrap(ref["values"] as? [String:Double])
            XCTAssertEqual(ISO8601DateFormatter().date(from:ref["timestamp"] as! String),p.time)
            XCTAssertEqual(values["load"],p.value(.demand))
            XCTAssertEqual(values["wind_onshore"],p.mix[.onshore])
            XCTAssertEqual(p.duration,900)
        }
    }
    func testGBGenerationFlowsAndStorage() throws {
        let p = try XCTUnwrap(BritishData.parse(fixture("fuel.json"),kind:"FUELHH").max(by:{$0.time < $1.time}))
        XCTAssertEqual(p.mix[.wind],14378)
        XCTAssertEqual(p.value(.generation),31158)
        XCTAssertEqual(p.value(.net),4216)
        XCTAssertEqual(p.value(.pumping),166)
        XCTAssertNil(p.value(.solar))
        XCTAssertEqual(p.value(.net)!,p.value(.imports)!-p.value(.exports)!)
    }
    func testGermanAndFrenchMix() throws {
        let de = try XCTUnwrap(country("DE").last),fr = try XCTUnwrap(country("FR").last)
        XCTAssertEqual(de.total!,67402.7,accuracy:0.01)
        XCTAssertEqual(de.value(.renewables)!,56.0,accuracy:0.01)
        XCTAssertEqual(fr.value(.clean)!,89.608,accuracy:0.01)
        XCTAssertEqual(fr.value(.charge),5.8)
        XCTAssertEqual(fr.value(.discharge),84.4)
        XCTAssertEqual(fr.value(.pumped),2205.2)
        XCTAssertEqual(fr.value(.pumping),0.8)
        XCTAssertEqual(de.slices().reduce(0){$0+$1.end-$1.start},1,accuracy:0.0001)
        XCTAssertEqual(de.value(.solar),0)
        XCTAssertEqual(de.grouped[.wind]!,31728.2,accuracy:0.01)
    }
    func testUnclassifiedAndPartial() {
        var p = Sample(time:now,duration:900,mix:[.wind:1,.gas:1,.unknown:1,.nuclear:1,.pumped:20,.battery:15,.imports:80,.exports:90])
        XCTAssertEqual(p.total,4);XCTAssertEqual(p.value(.clean),50)
        XCTAssertEqual(p.value(.fossil),25);XCTAssertEqual(p.value(.renewables),25)
        p.partial = true
        XCTAssertNil(p.total);XCTAssertNil(p.value(.clean))
        p.partial = false;p.mix = [.solar:0]
        XCTAssertNil(p.value(.renewables));XCTAssertTrue(p.slices().isEmpty)
        p.mix = [:];XCTAssertNil(p.value(.generation))
    }
    func testPrices() throws {
        let all = try dict("prices.json")
        XCTAssertEqual(all.count,15)
        for (k,row) in all { XCTAssertFalse(try EuropeanData.parse(JSONSerialization.data(withJSONObject:row),kind:"price").isEmpty,k) }
        let d = Data(#"{"unix_seconds":[3,903,1803],"unit":"EUR / MWh","price":[-10,0,null],"license_info":"CC BY 4.0 SMARD"}"#.utf8)
        let p = try EuropeanData.parse(d,kind:"price")
        XCTAssertEqual(p.count,2);XCTAssertEqual(p.first?.value(.price),-10)
        XCTAssertTrue(Metric.price.format(-10,gb).contains("£"))
        XCTAssertNotEqual(Report(zoneID:"GB",points:p).comparable(.price),Report(zoneID:"DE",points:p).comparable(.price))
        XCTAssertThrowsError(try EuropeanData.parse(Data(String(decoding:d,as:UTF8.self).replacingOccurrences(of:"CC BY 4.0",with:"Restricted").utf8),kind:"price"))
    }
    func testConventions() throws {
        let flows = try EuropeanData.parse(fixture("flow.json"),kind:"cbpf")
        XCTAssertFalse(flows.isEmpty)
        XCTAssertEqual(try XCTUnwrap(flows.last?.value(.net)),-2602,accuracy:4)
        let rows = try EuropeanData.france(fixture("rte.json"))
        XCTAssertEqual(rows.first?.value(.carbon),53)
        XCTAssertEqual(rows.first?.value(.net),-10441)
        XCTAssertEqual(rows.first?.value(.pumping),416)
        let amer = try Sources.parseEIA(fixture("eia.json"),code:"PJM")
        XCTAssertEqual(amer.first?.time.isoMinute,"2026-12-15T19:00Z")
        XCTAssertEqual(amer.first?.value(.demand),102219)
        XCTAssertEqual(Sources.brazil(try fixture("ons.csv"),code:"SIN",days:1).first?.value(.demand),90598.87)
    }
    func testPredictionsAreSeparate() throws {
        let points = try BritishData.parse(fixture("carbon.json"),kind:"carbon")
        let report = Report(zoneID:"GB",points:points)
        let date = ISO8601DateFormatter().date(from:"2026-12-15T21:00:00Z")!
        XCTAssertEqual(report.current(.carbon,now:date)?.value(.carbon),113)
        XCTAssertEqual(report.current(.carbon,now:date)?.nature,.estimated)
        XCTAssertTrue(try BritishData.parse(fixture("regional.json"),kind:"regional").allSatisfy{$0.nature == .forecast})
        XCTAssertTrue(try EuropeanData.parse(fixture("forecast.json"),kind:"public_power_forecast").allSatisfy{$0.nature == .forecast})
        XCTAssertEqual(try BritishData.parse(fixture("neso.json"),kind:"NESO").first?.value(.embeddedWind),2345)
        XCTAssertEqual(try BritishData.parse(fixture("freq.json"),kind:"FREQ").last?.value(.frequency),49.94)
    }
    func testDST() {
        let f = ISO8601DateFormatter()
        for z in [gb,Catalog.zone("DE"),Catalog.zone("FR")] {
            let spring = f.date(from:"2026-03-29T00:30:00Z")!,fall = f.date(from:"2026-10-25T00:30:00Z")!
            XCTAssertEqual(z.timeZone.secondsFromGMT(for:spring.addingTimeInterval(3600))-z.timeZone.secondsFromGMT(for:spring),3600)
            XCTAssertEqual(z.timeZone.secondsFromGMT(for:fall.addingTimeInterval(3600))-z.timeZone.secondsFromGMT(for:fall),-3600)
        }
    }
    func testUnits() {
        XCTAssertEqual(energyMWh(8000,seconds:900),2000);XCTAssertNil(energyMWh(10,seconds:0))
        XCTAssertEqual(Metric.demand.format(22500,gb),"22.5 GW")
        XCTAssertEqual(Metric.demand.format(22500,Catalog.zone("CN-Y")),"22.5 GWh")
        XCTAssertEqual(Metric.generation.format(nil,gb),"—")
    }
    func testExpiry() {
        let p = Sample(time:now,duration:1800)
        XCTAssertEqual(p.freshness(gb,now:now),.live)
        XCTAssertEqual(p.freshness(gb,now:now.addingTimeInterval(4000)),.delayed)
    }
    func testOfflineAndConcurrentReaders() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:dir) }
        let disk = DiskStore(root:dir)
        let provider = Counter()
        let a = GridService(disk:disk,provider:provider)
        let b = GridService(disk:DiskStore(root:dir),provider:provider)
        async let one = a.load(gb)
        async let two = a.load(gb)
        async let three = b.load(gb)
        let reports = await [one,two,three]
        let count = await provider.count
        XCTAssertEqual(count,1)
        XCTAssertTrue(reports.allSatisfy { $0.current(.demand)?.value(.demand) == 100 })
        let offline = GridService(disk:disk,provider:Failure())
        let r = await offline.load(gb,force:true)
        XCTAssertEqual(r.current(.demand)?.value(.demand),100)
        XCTAssertFalse(r.issues.isEmpty)
        await offline.clear()
        let unavailable = await offline.load(gb,force:true)
        XCTAssertTrue(unavailable.points.isEmpty)
    }
    func testCorrectGridsAndTimesForWidgets() throws {
        let c = GridConfiguration()
        c.grid = GridEntity(id:"GB")
        c.kind = .compare
        c.others = [GridEntity(id:"DE"),GridEntity(id:"FR"),GridEntity(id:"DE")]
        XCTAssertEqual(c.regions.map(\.id),["GB","DE","FR"])
        let r = Report(zoneID:"DE",points:try country("DE"))
        XCTAssertEqual(r.widgetData(.renewables).current(.renewables)?.value(.renewables),r.current(.renewables)?.value(.renewables))
    }
    func testMergeOnDisk() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:dir) }
        let disk = DiskStore(root:dir)
        try await disk.permit("price")
        try await disk.permit("price")
        do { try await disk.permit("price");XCTFail("price budget exceeded") } catch GridError.saturated {}
        try await disk.permit("public_power")
        try await disk.permit("public_power",blockUntil:Date().timeIntervalSince1970+60)
        do { try await disk.permit("public_power");XCTFail("ignored Retry-After") } catch GridError.saturated {}
    }
    @MainActor func testWidgetConfigurationAndLayouts() throws {
        let a = GridConfiguration(),b = GridConfiguration()
        a.grid = GridEntity(id:"DE");b.grid = GridEntity(id:"FR")
        a.kind = .green;b.kind = .mix
        XCTAssertEqual(a.zone.id,"DE");XCTAssertEqual(b.zone.id,"FR")
        XCTAssertNotEqual(a.metric,b.metric)
        let r = Report(zoneID:"FR",points:try country("FR")).widgetData(.generation)
        let entry = GridEntry(date:now,configuration:b,reports:[r])
        for (family,w,h) in [(WidgetFamily.systemSmall,134,134),(.systemMedium,304,134),(.systemLarge,304,304),(.systemExtraLarge,640,304)] {
            let view = WidgetPanel(entry:entry,previewFamily:family).frame(width:CGFloat(w),height:CGFloat(h)).padding(14).background(.background)
            let renderer = ImageRenderer(content:view)
            renderer.scale = 2
            let bitmap = try XCTUnwrap(renderer.cgImage)
            XCTAssertEqual(bitmap.width,(w+28)*2)
            let png = NSBitmapImageRep(cgImage:bitmap).representation(using:.png,properties:[:])
            let dir = URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(".build")
            try? png?.write(to:dir.appendingPathComponent("widget-\(w)-\(h).png"))
        }
    }
}

extension GridWaveTests {
    func testWidgetExpiryUsesObservationTime() throws {
        let readings = try BritishData.parse(fixture("gb.json"), kind:"INDO").sorted { $0.time < $1.time }
        let p = try XCTUnwrap(readings.last)
        let reference = p.time.addingTimeInterval(55 * 60)
        let r = Report(zoneID:"GB",points:readings).widgetData(.demand,now:reference)
        let c = GridConfiguration()
        c.grid = GridEntity(id:"GB")
        c.kind = .demand
        let timeline = GridTimeline().schedule(GridEntry(date:reference,configuration:c,reports:[r]))
        XCTAssertEqual(timeline.entries.map(\.date), [reference, p.time.addingTimeInterval(3601)])
        XCTAssertEqual(p.freshness(gb,now:reference), .live)
        XCTAssertEqual(p.freshness(gb,now:timeline.entries[1].date), .delayed)
        XCTAssertEqual(r.series(.demand,now:reference).filter { $0.time == p.time }.count, 1)
    }

    func testWidgetUsesGermanNegativePriceOnlyAtDelivery() throws {
        let points = try EuropeanData.parse(fixture("negative-price.json"), kind:"price")
        let start = try XCTUnwrap(points.first).time
        let r = Report(zoneID:"DE",points:points).widgetData(.price,now:start)
        let c = GridConfiguration()
        c.grid = GridEntity(id:"DE")
        c.kind = .price
        let timeline = GridTimeline().schedule(GridEntry(date:start,configuration:c,reports:[r]))
        let times = Set(timeline.entries.map(\.date))
        XCTAssertTrue(Set(points.map(\.time)).isSubset(of:times))
        XCTAssertEqual(r.current(.price,now:start.addingTimeInterval(3599))?.value(.price),0)
        XCTAssertEqual(r.current(.price,now:start.addingTimeInterval(3600))?.value(.price),-3)
        XCTAssertEqual(r.current(.price,now:start.addingTimeInterval(7200))?.value(.price),-40.1)
        XCTAssertEqual(r.current(.price,now:start)?.nature,.market)
    }

    @MainActor func testThreeMediumMixInstances() throws {
        let gbRows = try BritishData.parse(fixture("fuel.json"),kind:"FUELHH").sorted { $0.time < $1.time }
        let reports = [Report(zoneID:"GB",points:gbRows), Report(zoneID:"DE",points:try country("DE")),
                       Report(zoneID:"FR",points:try country("FR"))]
        let entries = reports.map { report in
            let intent = GridConfiguration()
            intent.grid = GridEntity(id:report.zoneID)
            intent.kind = .mix
            return GridEntry(date:now,configuration:intent,reports:[report.widgetData(.generation)])
        }
        XCTAssertEqual(entries.map { $0.configuration.zone.id }, ["GB","DE","FR"])
        for entry in entries {
            let report = try XCTUnwrap(entry.reports.first)
            let mix = try XCTUnwrap(report.mix)
            XCTAssertEqual(report.current(.generation)?.time,mix.time)
            XCTAssertEqual(report.series(.generation).filter { $0.time == mix.time }.count,1)
            XCTAssertEqual(entry.configuration.metric,.generation)
            let view = WidgetPanel(entry:entry,previewFamily:.systemMedium)
                .frame(width:304,height:134).padding(14).background(.background)
            let renderer = ImageRenderer(content:view)
            renderer.scale = 2
            let bitmap = try XCTUnwrap(renderer.cgImage)
            XCTAssertEqual(bitmap.width,664)
            XCTAssertEqual(bitmap.height,324)
            let png = try XCTUnwrap(NSBitmapImageRep(cgImage:bitmap).representation(using:.png,properties:[:]))
            let dir = URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(".build")
            try FileManager.default.createDirectory(at:dir, withIntermediateDirectories:true)
            try png.write(to:dir.appendingPathComponent("medium-\(report.zoneID).png"))
        }
    }
}
