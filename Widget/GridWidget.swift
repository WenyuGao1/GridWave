import WidgetKit
import AppIntents
import SwiftUI

struct GridEntry: TimelineEntry {
    let date:Date
    let configuration:GridConfiguration
    let reports:[Report]
}
struct GridTimeline:AppIntentTimelineProvider {
    func placeholder(in context:Context) -> GridEntry { GridEntry(date:Date(),configuration:GridConfiguration(),reports:[]) }
    func snapshot(for configuration:GridConfiguration,in context:Context) async -> GridEntry {
        if context.isPreview {
            let cached = configuration.regions.compactMap { DiskStore.shared.read("\($0.id)-\($0.spans[0])") }
            return GridEntry(date:Date(),configuration:configuration,reports:cached.map { $0.widgetData(configuration.metric) })
        }
        return await entry(configuration)
    }
    func entry(_ c:GridConfiguration) async -> GridEntry {
        let zones = c.regions
        let days = c.dataRange.days
        let results = await withTaskGroup(of:Report.self,returning:[Report].self) { group in
            for z in zones {
                group.addTask {
                    let r = await GridService.shared.load(z,days:days)
                    return r.widgetData(c.metric)
                }
            }
            var result:[Report] = []
            for await r in group { result.append(r) }
            return zones.compactMap { z in result.first { $0.zoneID == z.id } }
        }
        return GridEntry(date:Date(),configuration:c,reports:results)
    }
    func timeline(for configuration:GridConfiguration,in context:Context) async -> Timeline<GridEntry> {
        schedule(await entry(configuration))
    }

    // Advance already published market periods and expire measurements without a network wake-up.
    func schedule(_ first:GridEntry) -> Timeline<GridEntry> {
        let configuration = first.configuration
        let interval = configuration.regions.map(\.ttl).min() ?? 1200
        let next = max(1200,min(86400,interval))
        let metric = configuration.metric
        var dates: Set<Date> = [first.date]
        for report in first.reports where !report.zone.archived {
            if let current = report.current(metric, now:first.date), current.freshUntil >= first.date {
                dates.insert(current.freshUntil.addingTimeInterval(1))
            }
            let future = report.points.filter {
                $0.time > first.date && $0.value(metric) != nil &&
                    ($0.nature == .market || report.zone.provider == .carbon)
            }
            for point in future.prefix(8) { dates.insert(point.time) }
            if let last = future.prefix(8).last { dates.insert(last.freshUntil.addingTimeInterval(1)) }
        }
        let entries = dates.sorted().map { GridEntry(date:$0,configuration:configuration,reports:first.reports) }
        return Timeline(entries:entries,policy:.after(first.date.addingTimeInterval(next)))
    }
}

extension Report {
    func widgetData(_ metric: Metric, now: Date = Date()) -> Report {
        let list = series(metric, now:now)
        let step = max(1, Int(ceil(Double(list.count) / 100)))
        // Keep the last reading at its original interval. A thinned chart must not extend freshness.
        var slim = list.dropLast().enumerated().compactMap { index, point -> Sample? in
            guard index % step == 0, let value = point.value(metric) else { return nil }
            return Sample(time:point.time, duration:point.duration * Double(step),
                          nature:point.nature, values:[metric:value])
        }
        let latestMix = points.last { $0.time <= now && $0.nature != .forecast && !$0.mix.isEmpty && $0.total != nil }
        if let latestMix { slim.append(latestMix) }
        for m in Set([metric,.generation,.demand,.price,.carbon,.renewables,.clean,.wind,.solar,.nuclear]) {
            guard let p = current(m, now:now), let v = p.value(m) else { continue }
            if let latestMix, latestMix.time == p.time, latestMix.value(m) != nil { continue }
            slim.append(Sample(time:p.time, duration:p.duration, nature:p.nature, published:p.published, values:[m:v]))
        }
        slim += series(metric, forecast:true).filter { $0.time > now }.prefix(48)
        if metric == .price {
            slim += points.filter { $0.nature == .market && $0.time > now && $0.value(.price) != nil }.prefix(8)
        }
        var r = self
        r.points = slim.sorted { $0.time < $1.time }
        return r
    }
}
#if !WIDGET_TESTS
@main struct GridWidget:Widget {
    var body:some WidgetConfiguration {
        AppIntentConfiguration(kind:"GridPulse.Monitor",intent:GridConfiguration.self,provider:GridTimeline()) { entry in
            WidgetSurface(entry:entry)
        }
        .configurationDisplayName("GridWave")
        .description("Energy mix, demand, carbon and markets.")
        .supportedFamilies([.systemSmall,.systemMedium,.systemLarge,.systemExtraLarge])
    }
}


#endif
