import SwiftUI

extension Fuel {
    var color: Color {
        switch self {
        case .onshore,.wind: return Color(red:0.04,green:0.69,blue:0.61)
        case .offshore: return Color(red:0.03,green:0.54,blue:0.57)
        case .solar: return Color(red:0.98,green:0.73,blue:0.14)
        case .river,.hydro: return .blue
        case .reservoir: return .cyan
        case .nuclear: return Color(red:0.55,green:0.40,blue:0.91)
        case .gas: return .orange
        case .hard,.coal: return Color(red:0.36,green:0.40,blue:0.46)
        case .lignite: return .brown
        case .oil,.geothermal: return .red
        case .biomass,.renewable: return .green
        case .marine: return .teal
        case .battery,.pumped: return .indigo
        case .waste: return Color(red:0.70,green:0.55,blue:0.34)
        case .fossil: return .pink
        default: return .gray
        }
    }
    var symbol: String {
        switch group {
        case .wind: return "wind"
        case .solar: return "sun.max.fill"
        case .hydro: return "drop.fill"
        case .nuclear: return "atom"
        case .biomass,.renewable: return "leaf.fill"
        case .gas: return "flame.fill"
        case .coal: return "mountain.2.fill"
        default: return "circle.fill"
        }
    }
}
extension Metric {
    var symbol: String {
        switch self {
        case .demand: return "bolt.fill"
        case .generation: return "powerplug.fill"
        case .renewables,.greenMW: return "leaf.fill"
        case .clean,.cleanMW: return "sparkles"
        case .carbon: return "cloud.fill"
        case .price: return "chart.line.uptrend.xyaxis"
        case .frequency: return "waveform.path.ecg"
        case .wind,.windShare: return "wind"
        case .solar,.solarShare: return "sun.max.fill"
        case .nuclear,.nuclearShare: return "atom"
        default: return "arrow.left.arrow.right"
        }
    }
    var color:Color {
        switch self {
        case .renewables,.greenMW,.wind,.windShare: return Fuel.wind.color
        case .clean,.cleanMW,.nuclear,.nuclearShare: return Fuel.nuclear.color
        case .solar,.solarShare,.price: return .orange
        case .carbon: return .teal
        case .generation: return .indigo
        default: return .blue
        }
    }
}
struct Slice: Identifiable {
    let fuel:Fuel
    let value:Double
    let start,end:Double
    var id:Fuel { fuel }
}
extension Sample {
    func slices(detail:Bool = false) -> [Slice] {
        guard let total,total > 0 else { return [] }
        var sum = 0.0
        return (detail ? mix : grouped).filter { $0.value > 0 && $0.key.domestic }.sorted { a,b in
            a.value == b.value ? a.key.id < b.key.id : a.value > b.value
        }.map { fuel,value in
            let start = sum
            sum += value/total
            return Slice(fuel:fuel,value:value,start:start,end:min(1,sum))
        }
    }
}
struct Ring:View {
    var point:Sample
    var monochrome = false
    var detail = false
    var body:some View {
        let slices = point.slices(detail:detail)
        GeometryReader { g in
            let side = min(g.size.width,g.size.height)
            ZStack {
                Circle().stroke(.secondary.opacity(0.12),lineWidth:side*0.125)
                ForEach(slices) { slice in
                    let gap = min(0.003,(slice.end-slice.start)/5)
                    Circle().trim(from:slice.start+gap,to:slice.end-gap)
                        .stroke(monochrome ? Color.primary.opacity(1 - slice.start*0.63) : slice.fuel.color,style:StrokeStyle(lineWidth:side*0.125,lineCap:.butt))
                        .rotationEffect(.degrees(-90))
                }
            }.padding(side*0.065)
        }.aspectRatio(1,contentMode:.fit)
        .accessibilityElement(children:.ignore)
        .accessibilityLabel(slices.map { L($0.id.rawValue) + " " + String(format:"%.1f%%",100*($0.end-$0.start)) }.joined(separator:", "))
    }
}
struct FuelRows:View {
    enum Placement { case menu, dashboard, widget }

    let point:Sample
    let zone:Zone
    let placement: Placement
    var limit = 5
    var power = false
    var both = false
    var detail = false
    var body:some View {
        let slices = Array(point.slices(detail:detail).prefix(limit))
        Group {
            if placement == .menu {
                VStack(spacing:4) {
                    ForEach(slices) { slice in
                        HStack(spacing:5) {
                            label(slice)
                            Spacer(minLength:2)
                            share(slice).frame(minWidth:40,alignment:.trailing)
                        }
                    }
                }
            } else {
                // Only the longest localized label and widest readings size the columns.
                Grid(alignment: .trailing, horizontalSpacing: 0, verticalSpacing: detail ? 9 : 4) {
                    ForEach(slices) { slice in
                        GridRow {
                            HStack(spacing: 5) { label(slice) }
                                .padding(.trailing, placement == .dashboard ? 16 : 12)
                                .gridColumnAlignment(.leading)
                            if both || power {
                                Text(Metric.generation.format(slice.value,zone))
                                    .foregroundStyle(both ? .secondary : .primary)
                                    .padding(.trailing, both ? 10 : 0)
                            }
                            if both || !power { share(slice) }
                        }
                    }
                }
            }
        }.monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
    }
    @ViewBuilder private func label(_ slice: Slice) -> some View {
        Image(systemName:slice.fuel.symbol).font(.caption).foregroundStyle(slice.fuel.color).frame(width:15)
        Text(L(slice.fuel.rawValue)).lineLimit(1).minimumScaleFactor(0.72)
    }
    private func share(_ slice: Slice) -> some View {
        Text(Metric.renewables.format(point.percent(slice.value),zone)).fontWeight(.medium)
    }
}
struct Trace:View {
    let points:[Sample]
    let metric:Metric
    var monochrome = false
    var body:some View {
        let samples = points.compactMap { sample -> (Double,Double,Double)? in
            guard let v = sample.value(metric) else { return nil }
            return (sample.time.timeIntervalSince1970,v,sample.duration)
        }
        let values = samples.map { $0.1 }
        let lo = values.min() ?? 0, hi = values.max() ?? 1
        let left = samples.first?.0 ?? 0, span = max(1,(samples.last?.0 ?? 0) - left)
        let color = monochrome ? Color.primary : metric.color
        GeometryReader { g in
            if samples.count > 1 {
                Path { p in
                    var last:Double?
                    for s in samples {
                        let pos = CGPoint(x:(s.0-left)/span*g.size.width,y:(hi == lo ? 0.5 : (hi-s.1)/(hi-lo)) * g.size.height)
                        if let last,s.0-last <= s.2*1.6 { p.addLine(to:pos) } else { p.move(to:pos) }
                        last = s.0
                    }
                }.stroke(color,style:StrokeStyle(lineWidth:2,lineCap:.round,lineJoin:.round))
            } else {
                Text(L("No trend")).font(.caption).foregroundStyle(.secondary).frame(maxWidth:.infinity,maxHeight:.infinity)
            }
        }.padding(.vertical,3).accessibilityLabel(L(metric.id))
    }
}
struct StatusText:View {
    let zone:Zone
    let point:Sample?
    var short = false
    var now = Date()
    var normalColor: Color = .secondary
    var delayedColor: Color = .orange
    var body:some View {
        if let point {
            let status = point.freshness(zone,now:now)
            let label = point.nature == .forecast ? L("Forecast") : L(status.rawValue)
            Text(label + " · " + zone.stamp(point.time,short:short && status == .live))
                .foregroundStyle(status == .delayed ? delayedColor : normalColor)
                .font(.caption).lineLimit(1).minimumScaleFactor(0.65)
        } else { Text(L("Unavailable")).font(.caption).foregroundStyle(.secondary) }
    }
}

