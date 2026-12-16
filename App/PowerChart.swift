import SwiftUI
import Charts

struct PlotPoint:Identifiable {
    let time:Date
    let value:Double
    let fuel:Fuel?
    let forecast:Bool
    let series:String
    var id:String { series+String(time.epoch) }
    var color:Color { fuel?.color ?? .accentColor }
}
struct PowerChart:View {
    let report:Report
    let metric:Metric
    let stack:Bool
    @State private var hidden:Set<Fuel> = []
    @State private var hover:Date?
    var zone:Zone { report.zone }
    var rows:[PlotPoint] {
        let raw = report.points.filter { p in
            if stack { return p.total != nil && !p.mix.isEmpty }
            return p.value(metric) != nil && (p.nature != .forecast || p.time >= Date() || zone.provider == .carbon)
        }
        let step = max(1,Int(ceil(Double(raw.count)/360)))
        var output:[PlotPoint] = []
        var block = 0
        var previous:Date?
        for (index,p) in raw.enumerated() where index % step == 0 || index == raw.count-1 {
            if let previous,p.time.timeIntervalSince(previous) > p.duration * Double(step)*1.7 { block += 1 }
            previous = p.time
            if stack {
                for (fuel,v) in p.grouped.sorted(by:{$0.key.id < $1.key.id}) {
                    output.append(PlotPoint(time:p.time,value:v,fuel:fuel,forecast:false,series:fuel.id))
                }
            } else if let value = p.value(metric) {
                let forecast = p.nature == .forecast || (p.nature == .market && p.time > Date())
                output.append(PlotPoint(time:p.time,value:value,fuel:nil,forecast:forecast,series:"\(block)-\(forecast)"))
            }
        }
        return output
    }
    var body:some View {
        let data = rows
        let items = data.filter { $0.fuel.map{ !hidden.contains($0) } ?? true }
        let fuels = Set(data.compactMap(\.fuel)).sorted { $0.id < $1.id }
        let unit = (stack ? Metric.generation : metric).unit(zone)
        VStack(alignment:.leading,spacing:10) {
            HStack {
                Text(unit+" · "+(zone.archived ? zone.subtitle : zone.displayZone.identifier)).foregroundStyle(.secondary)
                Spacer()
                if data.contains(where:\.forecast) { Text("┄  "+L(metric == .price ? "Day-ahead" : "Forecast")).foregroundStyle(.secondary) }
            }.font(.caption)
            if items.count < 2 { Text(L("No trend")).frame(maxWidth:.infinity,minHeight:90) }
            else {
                let closest = hover.flatMap { date in items.min { abs($0.time.timeIntervalSince(date)) < abs($1.time.timeIntervalSince(date)) } }
                if let closest {
                    let values = items.filter { $0.time == closest.time }
                    Text(zone.stamp(closest.time)+"   "+values.map { p in
                        (p.fuel.map { L($0.id)+" " } ?? "") + (stack ? Metric.generation : metric).format(p.value,zone)
                    }.joined(separator:"   ")).font(.caption).lineLimit(2).frame(height:30,alignment:.leading)
                } else {
                    HStack {
                        if let first = items.first,let last = items.last {
                            Text(zone.stamp(first.time)+"  –  "+zone.stamp(last.time)).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if !stack {
                            Text("↓ "+metric.format(items.map(\.value).min(),zone))
                            Text("↑ "+metric.format(items.map(\.value).max(),zone))
                        }
                    }.font(.caption).frame(height:30)
                }
                Chart {
                    ForEach(items) { row in
                        if stack {
                            AreaMark(x:.value("Time",row.time),y:.value(unit,row.value),series:.value("Source",row.series),stacking:.standard).foregroundStyle(row.color.opacity(0.85))
                        } else {
                            if metric == .price && row.value < 0 {
                                BarMark(x:.value("Time",row.time),y:.value(unit,row.value)).foregroundStyle(.orange.opacity(0.5))
                            }
                            LineMark(x:.value("Time",row.time),y:.value(unit,row.value),series:.value("Series",row.series))
                                .foregroundStyle(metric.color.opacity(row.forecast ? 0.68 : 1))
                                .lineStyle(StrokeStyle(lineWidth:2,dash:row.forecast ? [5,4] : []))
                        }
                    }
                    if let closest {
                        RuleMark(x:.value("Time",closest.time)).foregroundStyle(.secondary)
                        if !stack { PointMark(x:.value("Time",closest.time),y:.value(unit,closest.value)).foregroundStyle(metric.color) }
                    }
                }.frame(height:195).chartLegend(.hidden).environment(\.timeZone,zone.displayZone)
                    .chartOverlay { proxy in
                        GeometryReader { geo in
                            Rectangle().fill(.clear).contentShape(Rectangle()).onContinuousHover { phase in
                                guard case .active(let pos) = phase,let plot = proxy.plotFrame else { hover = nil;return }
                                hover = proxy.value(atX:pos.x - geo[plot].minX,as:Date.self)
                            }
                        }
                    }
                if stack {
                    LazyVGrid(columns:[GridItem(.adaptive(minimum:110),alignment:.leading)]) {
                        ForEach(fuels) { fuel in
                            Button {
                                if hidden.contains(fuel) { hidden.remove(fuel) }
                                else if hidden.count < fuels.count - 1 { hidden.insert(fuel) }
                            } label: {
                                Label(L(fuel.id),systemImage: hidden.contains(fuel) ? "circle" : "circle.fill")
                                    .foregroundStyle(fuel.color).font(.caption)
                            }.buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }
}
