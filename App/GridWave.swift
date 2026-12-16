import SwiftUI
import WidgetKit
import Network
import Combine

enum Page:String,CaseIterable,Identifiable {
    case home = "Overview",map = "World Map",browse = "Countries & Regions",stars = "Favourites",compare = "Compare",sources = "Data Sources",settings = "Settings"
    var id:String { rawValue }
    var symbol:String {
        switch self {
        case .home:return "square.grid.2x2"
        case .map:return "globe.europe.africa"
        case .browse:return "list.bullet"
        case .stars:return "star"
        case .compare:return "chart.bar.xaxis"
        case .sources:return "externaldrive.connected.to.line.below"
        case .settings:return "gearshape"
        }
    }
}
@MainActor final class Monitor:ObservableObject {
    static let shared = Monitor()
    @Published var page:Page? = .home
    @Published var selected = prefs.string(forKey:"defaultGrid") ?? Catalog.initial[0]
    @Published var menuID = prefs.string(forKey:"menuRegion") ?? Catalog.initial[0] {
        didSet { prefs.set(menuID,forKey:"menuRegion"); Task { await fetch(menuID) } }
    }
    @Published var metric = Metric(rawValue:prefs.string(forKey:"menuMetric") ?? "") ?? .demand {
        didSet { prefs.set(metric.rawValue,forKey:"menuMetric") }
    }
    @Published var favourites = prefs.stringArray(forKey:"favs") ?? Catalog.initial {
        didSet { prefs.set(favourites,forKey:"favs") }
    }
    @Published var comparison = Catalog.initial
    @Published var search = ""
    @Published var focus = 0
    @Published var results:[String:Report] = [:]
    @Published var busy:Set<String> = []
    @Published var visible = false
    @Published var version = 0
    @Published var mapSelection:String?
    @Published var defaultSpan = prefs.integer(forKey:"span") == 0 ? 1 : prefs.integer(forKey:"span")
    @Published var online = true
    private let network = NWPathMonitor()
    private var menuTick:Date = .distantPast
    private var lastRequest:[String:Date] = [:]
    var menuZone:Zone { Catalog.zone(menuID) }
    var menu:Report? { results[menuID] }
    var showMenu:Bool { prefs.object(forKey:"showMenu") as? Bool != false }
    var auto:Bool { prefs.object(forKey:"auto") as? Bool != false }
    var menuText:String {
        let format = prefs.string(forKey:"menuFormat") ?? "Region + value"
        let val = menu?.text(metric,compact:true) ?? "—"
        let stale = menu?.current(metric)?.freshness(menuZone) == .delayed
        let forecast = menu?.current(metric)?.nature == .forecast
        let qualified = (stale ? "◷ " : forecast ? "~ " : "") + (menuZone.archived ? (menuZone.period ?? "")+" " : "") + val
        return format == "Value" ? qualified : "\(menuID) \(qualified)"
    }
    init() {
        network.pathUpdateHandler = { [weak self] path in
            Task { @MainActor in
                guard let self else { return }
                let wasOnline = self.online
                self.online = path.status == .satisfied
                if !wasOnline && self.online && self.auto { await self.refresh(force:true) }
            }
        }
        network.start(queue:DispatchQueue(label:"GridWave.Network",qos:.utility))
        Task { if showMenu { await fetch(menuID) } }
    }
    func fetch(_ id:String,force:Bool = false) async {
        guard let z = Catalog.index[id],!busy.contains(id) else { return }
        if !force, let last = lastRequest[id], Date().timeIntervalSince(last) < 60,results[id] != nil { return }
        busy.insert(id); lastRequest[id] = Date()
        defer { busy.remove(id) }
        if results[id] == nil {
            let cached = await Task.detached(priority:.utility) { DiskStore.shared.read("\(id)-\(z.spans[0])") }.value
            if let cached { results[id] = cached }
        }
        let result = await GridService.shared.load(z,force:force)
        results[id] = result
        if results.count > 18 {
            let pinned = Set([menuID,selected]+comparison+Array(favourites.prefix(6)))
            if let oldest = results.filter({!pinned.contains($0.key)}).min(by:{$0.value.fetched < $1.value.fetched}) { results.removeValue(forKey:oldest.key) }
        }
        if force { WidgetCenter.shared.reloadTimelines(ofKind:"GridPulse.Monitor") }
    }
    func refresh(force:Bool = false) async {
        let ids = page == .compare ? comparison : page == .map ? [mapSelection ?? selected] : [selected]
        for id in ids { await fetch(id,force:force) }
        if showMenu && !ids.contains(menuID) { await fetch(menuID,force:force) }
    }
    func tick() async {
        guard auto && online else { return }
        let minutes = max(5,prefs.integer(forKey:"interval"))
        if Date().timeIntervalSince(menuTick) >= Double(minutes*60-5) {
            menuTick = Date()
            if visible { await refresh(); for id in favourites.prefix(5) where id != selected && id != menuID { await fetch(id) } }
            else if showMenu { await fetch(menuID) }
            if showMenu && metric == .frequency && menuZone.provider == .gb { await refreshFrequency() }
        }
    }
    private func refreshFrequency() async {
        let id = menuID
        guard let recent = results[id]?.current(.frequency), Date().timeIntervalSince(recent.time) > 300 else { return }
        let end = Date()
        let args = ["from":end.addingTimeInterval(-900).isoMinute,"to":end.isoMinute]
        guard let data = try? await HTTP.get("https://data.elexon.co.uk/bmrs/api/v1/system/frequency",args),
              let series = try? BritishData.parse(data,kind:"FREQ"),let newest = series.last,newest.time > recent.time,
              var r = results[id] else { return }
        r.points.removeAll { $0.value(.frequency) != nil }
        r.points += series
        r.points.sort { $0.time < $1.time }
        results[id] = r
    }
    func choose(_ id:String) {
        guard Catalog.index[id] != nil else { return }
        selected = id;page = .home
        Task { await fetch(id) }
    }
    func toggle(_ id:String) {
        if favourites.contains(id) { favourites.removeAll { $0 == id } }
        else { favourites.append(id) }
    }
    func openURL(_ url:URL) {
        guard (url.scheme == "gridwave" || url.scheme == "gridpulse"),url.host == "grid",Catalog.index[url.lastPathComponent] != nil else { return }
        choose(url.lastPathComponent)
        NSApp.activate(ignoringOtherApps:true)
    }
    func changed() {
        version += 1
        WidgetCenter.shared.reloadAllTimelines()
    }
}
@main struct GridWaveApp:App {
    @NSApplicationDelegateAdaptor(StatusBar.self) var status
    @StateObject var model = Monitor.shared
    @AppStorage("showMenu",store:prefs) var showMenu = true
    @AppStorage("appearance",store:prefs) var appearance = "system"
    @AppStorage("language",store:prefs) var locale = "system"

    var theme:ColorScheme? { appearance == "light" ? .light : appearance == "dark" ? .dark : nil }
    var body:some Scene {
        Window("GridWave",id:"monitor") {
            RootView(model:model)
                .environment(\.locale,Locale(identifier:language))
                .preferredColorScheme(theme).id(locale)
                .onOpenURL { model.openURL($0) }
                .frame(minWidth:875,minHeight:570)
        }.defaultSize(width:1110,height:755)
        .handlesExternalEvents(matching:["grid"])
        .commands {
            CommandGroup(replacing:.appSettings) { OpenMonitor(model:model,page:.settings).keyboardShortcut(",") }
            CommandGroup(after:.toolbar) {
                if showMenu { Button(L("Menu bar")) { status.toggle() }.keyboardShortcut("m",modifiers:[.command,.shift]) }
                Button(L("Refresh")) { Task { await model.refresh(force:true) } }.keyboardShortcut("r")
                OpenMonitor(model:model,page:.browse).keyboardShortcut("f")
            }
        }
    }
}
struct OpenMonitor:View {
    @ObservedObject var model:Monitor
    let page:Page
    @Environment(\.openWindow) var openWindow
    var body:some View {
        Button {
            if page == .browse { model.focus += 1 }
            if page == .home { model.choose(model.menuID) }
            model.page = page
            openWindow(id:"monitor")
            NSApp.activate(ignoringOtherApps:true)
        } label: {
            Label(L(page == .home ? "Open GridWave" : page.rawValue),systemImage:page == .home ? "macwindow" : page.symbol)
        }
    }
}
struct RegionChooser:View {
    @Binding var id:String
    var title:String = "Grid region"
    @State private var showing = false
    var body:some View {
        let zone = Catalog.zone(id)
        Button { showing.toggle() } label: {
            HStack(spacing:4) {
                Text(zone.flag+zone.title).lineLimit(1)
                Text(id).foregroundStyle(.secondary).font(.caption)
                Image(systemName:"chevron.up.chevron.down").font(.caption2)
            }
        }.help(L(title)).popover(isPresented:$showing) {
            RegionSearch { value in id = value;showing = false }
        }
    }
}
struct RegionSearch:View {
    var pick:(String)->Void
    @State private var filter = ""
    var body:some View {
        VStack {
            TextField(L("Search countries or codes"),text:$filter).textFieldStyle(.roundedBorder)
                .onSubmit {
                    let query = filter.trimmingCharacters(in:.whitespacesAndNewlines)
                    guard !query.isEmpty else { return }
                    let hits = Catalog.all.filter { $0.matches(query) }
                    if let match = Catalog.index[query.uppercased()] ?? (hits.count == 1 ? hits.first : nil) { pick(match.id) }
                }
            List(Catalog.all.filter { $0.matches(filter) }) { z in
                Button {
                    pick(z.id)
                } label: {
                    HStack {
                        VStack(alignment:.leading) {
                            Text(z.flag+z.title).lineLimit(1)
                            Text(z.subtitle).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(z.id).foregroundStyle(.secondary)
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain)
            }.listStyle(.plain)
        }.padding().frame(width:340,height:380)
    }
}
struct MenuPanel:View {
    @ObservedObject var model:Monitor
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                RegionChooser(id:$model.menuID).buttonStyle(.plain).font(.headline)
                Spacer()
                if model.busy.contains(model.menuID) { ProgressView().controlSize(.small) }
                Button { Task { await model.fetch(model.menuID,force:true) } } label: { Image(systemName:"arrow.clockwise") }.help(L("Refresh"))
            }
            if !model.favourites.isEmpty {
                HStack(spacing:6) {
                    ForEach(Array(model.favourites.prefix(5)),id:\.self) { id in
                        Button { model.menuID = id } label: {
                            Text(id).font(.caption.weight(.semibold)).lineLimit(1)
                                .padding(.horizontal,9).padding(.vertical,4)
                                .background(model.menuID == id ? Color.accentColor.opacity(0.2) : Color.secondary.opacity(0.09),in:Capsule())
                        }.buttonStyle(.plain).help(Catalog.zone(id).title)
                    }
                    Spacer()
                }
            }
            if let r = model.menu {
                HStack(alignment:.firstTextBaseline) {
                    Text(r.text(model.metric)).font(.title.bold())
                    Spacer()
                    StatusText(zone:r.zone,point:r.current(model.metric))
                }
                Picker("",selection:$model.metric) {
                    ForEach(Metric.menu) { m in Text(L(m.id)).tag(m) }
                }.labelsHidden()
                Trace(points:r.series(model.metric,forecast:r.zone.provider == .carbon),metric:model.metric).frame(height:44)
                if let mix = r.mix {
                    HStack(spacing:16) {
                        Ring(point:mix).frame(width:98)
                        FuelRows(point:mix,zone:r.zone,placement:.menu)
                    }
                }
                ForEach([Metric.demand,.renewables,.clean,.carbon,.price]) { m in
                    HStack {
                        Label(L(m.id),systemImage:m.symbol).foregroundStyle(.secondary)
                        Spacer()
                        if let p = r.current(m) { Text(r.zone.stamp(p.time,short:true)).font(.caption2).foregroundStyle(.tertiary) }
                        Text(r.text(m)).fontWeight(.medium)
                    }
                }
                Text(r.zone.provider.title + " · " + r.zone.subtitle).font(.caption).foregroundStyle(.secondary)
                if !r.issues.isEmpty { Text(r.issues.map(L).joined(separator:" · ")).font(.caption).foregroundStyle(.orange) }
            }
            Divider()
            HStack {
                Button(L("Open GridWave")) { StatusBar.active?.open(.home) }
                Spacer()
                Button { StatusBar.active?.open(.settings) } label: { Image(systemName:"gearshape") }.help(L("Settings"))
                Button { NSApp.terminate(nil) } label: { Label(L("Quit"),systemImage:"power").labelStyle(.iconOnly) }.help(L("Quit"))
            }
        }.monospacedDigit().padding(16).frame(width:344).task(id:model.menuID) { await model.fetch(model.menuID) }
    }
}

