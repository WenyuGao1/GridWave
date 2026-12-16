import SwiftUI
import WidgetKit

struct WidgetPanel: View {
    let entry:GridEntry
    var theme: WidgetTheme = .system
    @Environment(\.widgetFamily) var systemFamily
    var previewFamily:WidgetFamily? = nil
    var family:WidgetFamily { previewFamily ?? systemFamily }
    @Environment(\.widgetRenderingMode) var rendering
    var small:Bool { family == .systemSmall }
    var wide:Bool { family == .systemExtraLarge }
    var large:Bool { family == .systemLarge || wide }
    var mono:Bool { rendering != .fullColor }
    var c:GridConfiguration { entry.configuration }
    var m:Metric { c.metric }
    var body:some View {
        let destination = URL(string: "gridwave://grid/")!.appendingPathComponent(c.zone.id)
        // WidgetKit archives the action rectangles. Keep both links outside the
        // refresh button's bounds, including when the title needs to shrink.
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Link(destination: destination) {
                    HStack(spacing: 4) {
                        if c.kind == .compare {
                            Label(L(m.id), systemImage: "chart.bar.fill").font(.headline)
                        } else if let report = entry.reports.first {
                            Image(systemName: m.symbol).foregroundStyle(m.color).widgetAccentable()
                            Text(report.zone.title).font(.headline).layoutPriority(1)
                            Spacer(minLength: 1)
                            if !small { Text(L(m.id)).foregroundStyle(theme.secondaryText) }
                        } else {
                            Label("GridWave", systemImage: "waveform.path.ecg").foregroundStyle(theme.secondaryText)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(height: 32)
                    .contentShape(Rectangle())
                }
                Button(intent: RefreshWidgetIntent(configuration: c)) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(theme.secondaryText)
                        .frame(width: 23, height: 23)
                        .background(theme.secondaryText.opacity(0.12), in: Circle())
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(Text(L("Refresh")))
            }
            .padding(.top, -8)
            .padding(.trailing, -4)

            Link(destination: destination) {
                Group {
                    if c.kind == .compare { comparison }
                    else if let report = entry.reports.first { single(report) }
                    else { Color.clear }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .contentShape(Rectangle())
            }
            .padding(.top, large ? (c.kind == .compare ? 4 : 1) : 0)
        }
        .buttonStyle(.plain)
        .font(.caption).lineLimit(1).minimumScaleFactor(0.68).monospacedDigit()
        .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
        .modifier(WidgetForeground(theme: theme))
    }
    @ViewBuilder func single(_ r:Report) -> some View {
        let z = r.zone
        let p = r.current(m,now:entry.date)
        let mix = r.mix
        let ring = c.chart == .ring || (c.chart == .automatic && [.mix,.overview].contains(c.kind))
        let curve = r.series(m,forecast:z.provider == .carbon,now:entry.date)
        VStack(alignment:.leading,spacing:large ? 9 : 4) {
            if let p {
                if small {
                    Text(L(m.id)).foregroundStyle(theme.secondaryText)
                    Text(m.format(p.value(m),z)).font(.title2.bold())
                    if ring,let mix {
                        HStack(spacing:6) {
                            Ring(point:mix,monochrome:mono)
                            if let top = mix.slices().first {
                                VStack(alignment:.leading) {
                                    Text(L(top.id.rawValue))
                                    Text(Metric.renewables.format(mix.percent(top.value),z)).fontWeight(.semibold)
                                }
                            }
                        }.frame(maxHeight:54)
                    } else { Trace(points:curve,metric:m,monochrome:mono) }
                } else if ring,let mix {
                    HStack(spacing:16) {
                        Ring(point:mix,monochrome:mono).overlay {
                            VStack(spacing:1) {
                                Text(m.format(p.value(m),z)).font(.system(size:large ? 16 : 14,weight:.bold)).minimumScaleFactor(0.5)
                                if large { Text(L(m.id)).foregroundStyle(theme.secondaryText) }
                            }.padding(.horizontal,16)
                        }
                        FuelRows(point:mix,zone:z,placement:.widget,limit:wide ? 7 : large ? 6 : 5,power:c.power,both:wide)
                            .layoutPriority(1)
                    }.frame(maxWidth:.infinity,maxHeight:wide ? 132 : large ? 125 : 102,alignment:.center)
                } else {
                    HStack {
                        Text(m.format(p.value(m),z)).font(.title.bold())
                        if m == .price,(p.value(m) ?? 0) < 0 { Text(L("Negative")).foregroundStyle(theme.warningText) }
                    }
                    Trace(points:curve,metric:m,monochrome:mono)
                    supplements(r,curve)
                }
                if large {
                    if ring {
                        HStack {
                            Text(L(Metric.demand.rawValue))
                            Text(r.text(.demand)).bold()
                            Spacer()
                            Text(L(Metric.generation.rawValue))
                            Text(r.text(.generation)).bold()
                        }
                        Trace(points:curve,metric:m,monochrome:mono).frame(minHeight:42)
                    } else if m == .carbon, let forecast = r.series(m,forecast:true).first(where:{$0.time > entry.date}) {
                        Text(L("Forecast") + " · " + z.stamp(forecast.time) + "   " + m.format(forecast.value(m),z))
                        Trace(points:r.series(m,forecast:true),metric:m,monochrome:mono)
                    } else if let mix {
                        FuelRows(point:mix,zone:z,placement:.widget,limit:4,power:c.power,both:true)
                            .frame(maxWidth:.infinity,alignment:.center)
                    }
                    Divider()
                    HStack {
                        stat(.renewables,r)
                        stat(.clean,r)
                        if c.showCarbon && r.current(.carbon,now:entry.date) != nil { stat(.carbon,r) }
                        if c.showPrice && r.current(.price,now:entry.date) != nil { stat(.price,r) }
                    }
                }
                Spacer(minLength:0)
                HStack(spacing:4) {
                    if c.showTime || p.freshness(z,now:entry.date) != .live || p.nature == .forecast {
                        StatusText(zone:z,point:p,short:small,now:entry.date,normalColor:theme.secondaryText,delayedColor:theme.warningText)
                    }
                    if !small { Spacer(); Text(z.provider.title).foregroundStyle(theme.sourceText) }
                }
            } else {
                Spacer()
                Label(L("Unavailable"),systemImage:"chart.line.downtrend.xyaxis").font(.subheadline)
                Text(L(r.issues.first ?? "Choose another metric")).foregroundStyle(theme.secondaryText).lineLimit(2)
                Spacer()
            }
        }
    }
    @ViewBuilder func supplements(_ r:Report,_ curve:[Sample]) -> some View {
        let vals = curve.compactMap { $0.value(m) }
        HStack(spacing:7) {
            if c.kind == .green {
                Text(L("Wind")+" "+r.text(.wind))
                Text(L("Solar")+" "+r.text(.solar))
                Text(L("Hydro")+" "+Metric.generation.format(r.mix?.grouped[.hydro],r.zone))
            } else if c.kind == .clean {
                Text(L("Nuclear")+" "+r.text(.nuclearShare))
                Text(L("Renewables")+" "+r.text(.renewables))
            } else {
                Text("↓ "+m.format(vals.min(),r.zone,compact:true))
                Text("↑ "+m.format(vals.max(),r.zone,compact:true))
            }
        }.foregroundStyle(theme.secondaryText)
    }
    func stat(_ metric:Metric,_ r:Report) -> some View {
        VStack(alignment:.leading) {
            Text(L(metric.id)).foregroundStyle(theme.secondaryText)
            Text(r.text(metric,compact:true,now:entry.date)).fontWeight(.semibold)
            if let p = r.current(metric,now:entry.date),p.time != r.current(m,now:entry.date)?.time { Text(r.zone.stamp(p.time,short:true)).foregroundStyle(theme.secondaryText) }
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    var comparison:some View {
        let reports = Array(entry.reports.prefix(large ? 6 : small ? 3 : 4))
        let keys = Set(reports.filter{$0.current(m,now:entry.date) != nil}.map{$0.comparable(m)})
        let maxVal = reports.compactMap{$0.current(m,now:entry.date)?.value(m)}.max() ?? 0
        return VStack(alignment:.leading,spacing:large ? 12 : 6) {
            if keys.count > 1 { Text(L("Separate definitions")).foregroundStyle(theme.secondaryText) }
            Group {
                ForEach(reports,id:\.zoneID) { report in
                    let p = report.current(m,now:entry.date)
                    HStack {
                        Text(small ? report.zoneID : report.zone.title)
                        Spacer(minLength:2)
                        if !small { StatusText(zone:report.zone,point:p,short:true,now:entry.date,normalColor:theme.secondaryText,delayedColor:theme.warningText) }
                        Text(report.text(m,compact:true,now:entry.date)).bold()
                    }
                    if large && keys.count > 1 { Text(report.zone.subtitle+" · "+report.zone.provider.title).foregroundStyle(theme.secondaryText) }
                    if keys.count == 1 && large && maxVal > 0,let v = p?.value(m),v >= 0 {
                        ProgressView(value:v,total:maxVal).tint(m.color)
                    }
                }
                if small && keys.count == 1,let oldest = reports.compactMap({$0.current(m,now:entry.date)?.time}).min() {
                    Text(c.zone.stamp(oldest)).foregroundStyle(theme.secondaryText)
                }
            }
            Spacer(minLength:0)
        }
    }
}

