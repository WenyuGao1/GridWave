import SwiftUI
import Charts

struct RootView:View {
    @Environment(\.openWindow) var openWindow
    @ObservedObject var model:Monitor
    var body:some View {
        NavigationSplitView {
            List(selection:$model.page) {
                Section {
                    ForEach(Page.allCases.prefix(5)) { p in Label(L(p.id),systemImage:p.symbol).tag(p) }
                }
                Section(L("Pinned grids")) {
                    ForEach(model.favourites,id:\.self) { id in
                        let z = Catalog.zone(id)
                        Button { model.choose(id) } label: {
                            VStack(alignment:.leading,spacing:3) {
                                HStack {
                                    Text(z.flag+z.title).lineLimit(1)
                                    Spacer()
                                    if model.selected == id { Image(systemName:"checkmark").font(.caption2).foregroundStyle(.tint) }
                                }
                                if let r = model.results[id] {
                                    HStack(spacing:4) {
                                        Text(r.text(z.defaultMetric,compact:true)).monospacedDigit()
                                        if let p = r.latest { Text(z.stamp(p.time,short:true)) }
                                    }.lineLimit(1).font(.caption).foregroundStyle(.secondary)
                                } else { Text(z.id).font(.caption).foregroundStyle(.secondary) }
                            }.padding(.vertical,3).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }
                Section {
                    ForEach(Page.allCases.suffix(2)) { p in Label(L(p.id),systemImage:p.symbol).tag(p) }
                }
            }.listStyle(.sidebar).navigationSplitViewColumnWidth(min:185,ideal:215,max:280)
                .safeAreaInset(edge:.bottom) {
                    HStack {
                        Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:36,height:36)
                        VStack(alignment:.leading) {
                            Text("GridWave").fontWeight(.semibold)
                            Text(L("Global Electricity Monitor")).font(.caption2).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }.padding(12)
                }
        } detail: {
            Group {
                switch model.page ?? .home {
                case .home: Dashboard(model:model,zone:Catalog.zone(model.selected)).id(model.selected)
                case .browse,.stars: BrowserView(model:model,stars:model.page == .stars)
                case .map: WorldMap(model:model)
                case .compare: Comparison(model:model)
                case .sources: SourcesView()
                case .settings: Preferences(model:model)
                }
            }.navigationTitle(L((model.page ?? .home).id))
            .toolbar {
                ToolbarItemGroup(placement:.primaryAction) {
                    if model.page == .home {
                        RegionChooser(id:Binding(get:{model.selected},set:{model.choose($0)}))
                        Star(model:model,id:model.selected)
                    }
                    if [.home,.compare,.map,.stars].contains(model.page) {
                        if !model.busy.isEmpty { ProgressView().controlSize(.small) }
                        Button { Task { await model.refresh(force:true) } } label: { Label(L("Refresh"),systemImage:"arrow.clockwise") }
                    }
                }
            }
        }
        .onAppear { StatusBar.active?.openWindow = openWindow; model.visible = true; if model.showMenu && prefs.object(forKey:"showDock") as? Bool == false { NSApp.setActivationPolicy(.accessory) } }
        .onDisappear { model.visible = false }
        .task {
            await model.fetch(model.selected)
            for id in model.favourites.prefix(5) where id != model.selected { await model.fetch(id) }
        }
    }
}
struct Star:View {
    @ObservedObject var model:Monitor
    let id:String
    var body:some View {
        Button { model.toggle(id) } label: {
            Image(systemName:model.favourites.contains(id) ? "star.fill" : "star")
                .foregroundStyle(model.favourites.contains(id) ? Color.orange : .secondary)
        }.help(L("Toggle favourite"))
    }
}
struct Surface<Content:View>:View {
    @ViewBuilder var content:Content
    var body:some View {
        VStack(alignment:.leading,spacing:14) { content }
            .padding(17).frame(maxWidth:.infinity,alignment:.leading)
            .background(Color(nsColor:.controlBackgroundColor).opacity(0.65),in:RoundedRectangle(cornerRadius:15,style:.continuous))
            .overlay(RoundedRectangle(cornerRadius:15,style:.continuous).stroke(.primary.opacity(0.06)))
    }
}
struct Dashboard:View {
    @ObservedObject var model:Monitor
    let zone:Zone
    @State var metric:Metric = .demand
    @State var days = 1
    @State var history:Report?
    @State var detail = false
    @State var stack = false
    @AppStorage("attribution",store:prefs) var attribution = true
    @AppStorage("quality",store:prefs) var quality = true
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:17) {
                HStack(alignment:.firstTextBaseline) {
                    Text(zone.flag+zone.title).font(.largeTitle.bold()).lineLimit(1).minimumScaleFactor(0.6)
                    Text(zone.id).foregroundStyle(.secondary)
                    Spacer()
                    if let r = model.results[zone.id] { StatusText(zone:zone,point:r.latest) }
                }
                if let r = model.results[zone.id] {
                    if !model.online || !r.issues.isEmpty {
                        Label((model.online ? "" : L("Offline")+" · ")+r.issues.map(L).joined(separator:" · "),systemImage:"exclamationmark.triangle").font(.callout).foregroundStyle(.orange)
                    }
                    if r.points.isEmpty { ContentUnavailableView(L("Unavailable"),systemImage:"antenna.radiowaves.left.and.right.slash",description:Text(zone.subtitle)) }
                    else { content(r) }
                } else { ProgressView().frame(maxWidth:.infinity,minHeight:300) }
            }.padding(22).frame(maxWidth:1280)
        }.monospacedDigit()
        .task(id:zone.id) {
            metric = zone.defaultMetric
            days = zone.spans.contains(model.defaultSpan) ? model.defaultSpan : zone.spans[0]
            await model.fetch(zone.id)
        }
        .task(id:"\(days)-\(model.results[zone.id]?.fetched.epoch ?? 0)") {
            history = nil
            if days != zone.spans[0] {
                let report = await GridService.shared.load(zone,days:days)
                if !Task.isCancelled { history = report }
            }
        }
    }
    @ViewBuilder func content(_ r:Report) -> some View {
        let top = [Metric.demand,.generation,.renewables,.clean,.carbon,.price,.net,.frequency].filter { r.current($0) != nil }
        let active = days == zone.spans[0] ? r : history
        HStack {
            Text(zone.subtitle)
            if attribution { Text("·  "+zone.provider.title) }
            Spacer()
            if quality,let p = r.latest { Text(L(p.nature.rawValue)) }
        }.font(.subheadline).foregroundStyle(.secondary).padding(.top,-12)
        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:10),count:min(4,max(1,top.count))),spacing:10) {
            ForEach(top,id:\.self) { m in
                Button { metric = m;stack = false } label: {
                    VStack(alignment:.leading,spacing:6) {
                        Label(L(m.id),systemImage:m.symbol).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                        Text(r.text(m)).font(.system(size:23,weight:.semibold,design:.rounded)).foregroundStyle(m == .price && (r.current(m)?.value(m) ?? 0)<0 ? Color.orange : .primary).lineLimit(1).minimumScaleFactor(0.52)
                        if let p = r.current(m) {
                            HStack(spacing:3) {
                                if p.freshness(zone) == .delayed { Image(systemName:"clock.badge.exclamationmark").foregroundStyle(.orange) }
                                Text(zone.stamp(p.time,short:Calendar.current.isDateInToday(p.time)))
                                if m == .carbon && zone.provider == .rte { Text(L("Estimated")) } else if p.nature != .reported { Text(L(p.nature.rawValue)) }
                            }.font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
                        }
                    }.padding(12).frame(maxWidth:.infinity,alignment:.leading)
                    .background(m == metric && !stack ? m.color.opacity(0.12) : Color(nsColor:.controlBackgroundColor).opacity(0.64),in:RoundedRectangle(cornerRadius:12))
                    .overlay(RoundedRectangle(cornerRadius:12).stroke(m == metric && !stack ? m.color.opacity(0.5) : Color.primary.opacity(0.05)))
                }.buttonStyle(.plain)
            }
        }
        if let point = r.mix {
            Surface {
                HStack {
                    Text(L("Energy Mix")).font(.headline)
                    StatusText(zone:zone,point:point)
                    Spacer()
                    Button(L(detail ? "Group fuels" : "All fuels")) { detail.toggle() }.controlSize(.small)
                }
                DashboardMixRow(point:point,zone:zone,generation:r.text(.generation),detail:detail)
                if zone.provider == .gb || zone.provider == .europe || zone.provider == .ons {
                    Text(L(zone.provider == .gb ? "GB scope" : zone.provider == .ons ? "ONS scope" : "European scope")).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        Surface {
            HStack {
                Picker("",selection:$metric) {
                    ForEach(Metric.allCases.filter { r.current($0) != nil }) { m in Text(L(m.id)).tag(m) }
                }.labelsHidden().frame(maxWidth:176).onChange(of:metric) { stack = false }
                if r.mix != nil { Toggle(L("By fuel"),isOn:$stack).toggleStyle(.button) }
                Spacer()
                Picker("",selection:$days) {
                    ForEach(zone.archived ? zone.spans : [1,7,30,365],id:\.self) { n in Text(L(spanLabel(n))).tag(n) }
                }.labelsHidden().pickerStyle(.segmented).fixedSize()
            }
            if !zone.spans.contains(days) {
                Text(L("Range unavailable")).foregroundStyle(.secondary)
            } else if let active {
                if active.points.isEmpty { Text(L("Range unavailable")) }
                else { PowerChart(report:active,metric:metric,stack:stack).id("\(metric.id)\(stack)\(days)") }
                if !active.issues.isEmpty && days != zone.spans[0] { Text(active.issues.map(L).joined(separator:" · ")).foregroundStyle(.orange) }
            } else { ProgressView().frame(maxWidth:.infinity,minHeight:180) }
        }
        Surface {
            Text(L("Grid details")).font(.headline)
            LazyVGrid(columns:[GridItem(.adaptive(minimum:260),spacing:28)],spacing:12) {
                ForEach(Metric.allCases.filter { !top.contains($0) && r.current($0) != nil }) { m in
                    Button { metric = m; stack = false } label: {
                        HStack {
                            Text(L(m.id)).foregroundStyle(.secondary)
                            Spacer()
                            if let p = r.current(m) { Text(zone.stamp(p.time,short:Calendar.current.isDateInToday(p.time))).font(.caption2).foregroundStyle(.secondary) }
                            Text(r.text(m)).fontWeight(.medium)
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
            if let market = zone.market { Text(L("Day-ahead market")+" · "+market+" · Bundesnetzagentur | SMARD.de").font(.caption) }
            if zone.provider == .gb { Text(L("GB context")).font(.caption) }
            if zone.provider == .rte { Text(L("RTE context")).font(.caption) }
            if zone.archived { Text(L("Ember context")).font(.caption) }
            HStack {
                Button(L("Data Sources & Attribution")) { model.page = .sources }.buttonStyle(.link)
                Spacer()
                Text(zone.archived ? L("Bundled archive") : L("Fetched")+" · "+r.fetched.formatted(date:.abbreviated,time:.shortened))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
func spanLabel(_ n:Int) -> String { [1:"24 Hours",7:"7 Days",30:"30 Days",365:"1 Year",3650:"10 Years"][n] ?? "—" }

