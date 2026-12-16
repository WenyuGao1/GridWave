import SwiftUI
import MapKit

struct BrowserView:View {
    @ObservedObject var model:Monitor
    let stars:Bool
    @State private var continent = "All"
    @FocusState private var searching:Bool
    var list:[Zone] {
        Catalog.all.filter { z in
            (!stars || model.favourites.contains(z.id)) && (continent == "All" || z.continent == continent) && z.matches(model.search)
        }
    }
    var body:some View {
        VStack(spacing:8) {
            HStack {
                TextField(L("Search countries or codes"),text:$model.search).textFieldStyle(.roundedBorder).focused($searching)
                Picker("",selection:$continent) {
                    ForEach(["All","Europe","Asia","North America","South America","Oceania","Africa"],id:\.self) { c in Text(L(c)).tag(c) }
                }.labelsHidden().frame(width:160)
            }.padding(.horizontal,18).padding(.top,12)
            List(list) { zone in
                HStack(spacing:12) {
                    Button {
                        model.choose(zone.id)
                    } label: {
                        HStack {
                            Text(zone.flag).font(.title2)
                            VStack(alignment:.leading,spacing:4) {
                                HStack {
                                    Text(zone.title).fontWeight(.medium)
                                    Text(zone.id).font(.caption).foregroundStyle(.secondary)
                                }
                                Text(zone.provider.title+" · "+zone.subtitle).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if let r = model.results[zone.id] {
                                VStack(alignment:.trailing) {
                                    Text(r.text(zone.defaultMetric))
                                    StatusText(zone:zone,point:r.latest)
                                }
                            } else {
                                Text(zone.archived ? L("Historical")+" · "+(zone.period ?? "") : L("Load on selection")).font(.caption).foregroundStyle(.secondary)
                            }
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    Star(model:model,id:zone.id).buttonStyle(.borderless)
                    Button { model.choose(zone.id) } label: { Image(systemName:"chevron.right").foregroundStyle(.secondary) }.buttonStyle(.plain)
                }.padding(.vertical,6).lineLimit(1)
            }.listStyle(.inset)
        }.onChange(of:model.focus) { searching = true }
            .onAppear { if !stars { searching = true } }
    }
}
struct Comparison:View {
    @ObservedObject var model:Monitor
    @State private var metric:Metric = .renewables
    @State private var adding = false
    var reports:[Report] { model.comparison.compactMap{model.results[$0]} }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                HStack {
                    Picker(L("Compare"),selection:$metric) {
                        ForEach(Metric.compare) { m in Text(L(m.id)).tag(m) }
                    }.frame(width:260)
                    Spacer()
                    Button { adding = true } label: { Label(L("Add region"),systemImage:"plus") }
                        .disabled(model.comparison.count >= 6).popover(isPresented:$adding) {
                            RegionSearch { id in
                                if !model.comparison.contains(id) { model.comparison.append(id) }
                                adding = false
                            }
                        }
                }
                let groups = Dictionary(grouping:reports,by:{$0.comparable(metric)})
                if groups.count > 1 { Label(L("Different scopes"),systemImage:"info.circle").foregroundStyle(.secondary) }
                ForEach(groups.keys.sorted(),id:\.self) { key in
                    if let group = groups[key] {
                        let maximum = group.compactMap{$0.current(metric)?.value(metric)}.map(abs).max() ?? 0
                        let bipolar = group.contains { ($0.current(metric)?.value(metric) ?? 0) < 0 }
                        Surface {
                            Text(group[0].zone.provider.title+" · "+L(metric.id)+" · "+metric.unit(group[0].zone)).font(.headline)
                            ForEach(group,id:\.zoneID) { r in
                                let p = r.current(metric)
                                HStack(spacing:16) {
                                    Button(r.zone.flag+r.zone.title) { model.choose(r.zoneID) }.buttonStyle(.plain).frame(width:154,alignment:.leading).lineLimit(2)
                                    if let v = p?.value(metric) {
                                        GeometryReader { g in
                                            let extent = g.size.width / (bipolar ? 2 : 1)
                                            let width = CGFloat(abs(v)/max(maximum,0.0001)) * extent
                                            Capsule().fill(v < 0 ? .orange : metric.color).frame(width:width)
                                                .offset(x:bipolar ? extent - (v < 0 ? width : 0) : 0)
                                        }.frame(height:13)
                                    } else { Spacer() }
                                    VStack(alignment:.trailing) {
                                        Text(r.text(metric)).font(.headline)
                                        StatusText(zone:r.zone,point:p)
                                    }.frame(minWidth:130,alignment:.trailing)
                                    Button { model.comparison.removeAll{$0 == r.zoneID} } label: { Image(systemName:"minus.circle") }.buttonStyle(.plain).disabled(model.comparison.count <= 2)
                                }
                            }
                        }
                    }
                }
                Text(L("Compare note")).foregroundStyle(.secondary).font(.callout)
            }.padding(22)
        }.monospacedDigit().task(id:model.comparison) {
            for id in model.comparison { await model.fetch(id) }
        }
    }
}

struct WorldMap:View {
    @ObservedObject var model:Monitor
    @State private var choice = "Availability"
    @State private var mode = "Grids"
    @State private var latest:[String:Sample] = [:]
    var visible:[Zone] {
        Catalog.all.filter { z in
            switch mode {
            case "Annual":return z.provider == .annual
            case "Monthly":return z.provider == .monthly
            default:return !z.archived
            }
        }
    }
    func point(_ zone:Zone) -> Sample? {
        if zone.archived { return latest[zone.id] }
        return model.results[zone.id]?.current(Metric(rawValue:choice) ?? zone.defaultMetric)
    }
    func tint(_ zone:Zone) -> Color {
        if choice == "Availability" {
            if zone.archived { return .indigo }
            if zone.provider == .carbon { return .purple }
            if zone.provider == .eia && point(zone) == nil { return .gray }
            if let p = point(zone) { return p.freshness(zone) == .delayed ? .orange : .teal }
            return .blue
        }
        guard let m = Metric(rawValue:choice),let value = point(zone)?.value(m) else { return .gray }
        return value < 0 ? .red : m.color.opacity(m.share ? 0.4+min(1,value/100)*0.6 : 1)
    }
    var body:some View {
        VStack(spacing:0) {
            HStack {
                Picker("",selection:$mode) {
                    ForEach(["Grids","Monthly","Annual"],id:\.self) { Text(L($0)).tag($0) }
                }.labelsHidden().pickerStyle(.segmented).frame(width:265)
                Spacer()
                Picker("",selection:$choice) {
                    ForEach(["Availability"]+[Metric.renewables,.clean,.carbon,.demand,.price].map(\.id),id:\.self) { m in Text(L(m)).tag(m) }
                }.labelsHidden().frame(width:185)
            }.padding()
            Map(initialPosition:.automatic) {
                ForEach(visible) { z in
                    Annotation(z.title,coordinate:CLLocationCoordinate2D(latitude:z.lat,longitude:z.lon)) {
                        Button {
                            model.mapSelection = z.id
                            Task { await model.fetch(z.id) }
                        } label: {
                            let selected = z.id == model.mapSelection
                            let m = Metric(rawValue:choice)
                            HStack(spacing:3) {
                                Circle().fill(tint(z)).frame(width:selected ? 15 : 10,height:selected ? 15 : 10)
                                    .overlay(Circle().stroke(.white,lineWidth:1.5))
                                if let m,let v = point(z)?.value(m),!z.archived || selected {
                                    Text(m.format(v,z,compact:true)).font(.caption2).padding(3).background(.regularMaterial,in:Capsule())
                                }
                            }
                        }.buttonStyle(.plain).help(z.title+" · "+z.subtitle)
                    }.annotationTitles(.hidden)
                }
            }.mapStyle(.standard(elevation:.flat,pointsOfInterest:.excludingAll))
                .mapControls { MapZoomStepper();MapCompass() }
            HStack {
                if let id = model.mapSelection {
                    let z = Catalog.zone(id),m = Metric(rawValue:choice) ?? z.defaultMetric
                    VStack(alignment:.leading,spacing:4) {
                        Text(z.flag+z.title+"  ·  "+z.subtitle).font(.headline)
                        Text(L(m.id)+"  "+m.format(point(z)?.value(m),z))
                        StatusText(zone:z,point:point(z))
                    }
                    Spacer()
                    Button(L("Grid details")) { model.choose(id) }
                } else {
                    Label(L("Map note"),systemImage:"info.circle").font(.callout).foregroundStyle(.secondary)
                    Spacer()
                }
            }.frame(minHeight:59).padding()
        }
        .task(id:mode) {
            model.mapSelection = nil
            let zones = visible.filter(\.archived)
            latest = await Task.detached(priority:.utility) {
                var found:[String:Sample] = [:]
                for zone in zones { found[zone.id] = try? Sources.archive(zone).last }
                return found
            }.value
        }
    }
}
