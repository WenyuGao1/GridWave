import SwiftUI
import ServiceManagement

struct Preferences:View {
    @ObservedObject var model:Monitor
    @AppStorage("language",store:prefs) var lang = "system"
    @AppStorage("appearance",store:prefs) var theme = "system"
    @AppStorage("defaultGrid",store:prefs) var home = Catalog.initial[0]
    @AppStorage("showMenu",store:prefs) var showMenu = true
    @AppStorage("showDock",store:prefs) var dock = true
    @AppStorage("time",store:prefs) var time = "grid"
    @AppStorage("interval",store:prefs) var minutes = 5
    @AppStorage("auto",store:prefs) var auto = true
    @AppStorage("flags",store:prefs) var flags = true
    @AppStorage("precision",store:prefs) var digits = 1
    @AppStorage("MW",store:prefs) var power = "Auto"
    @AppStorage("MWh",store:prefs) var energy = "Auto"
    @AppStorage("attribution",store:prefs) var attribution = true
    @AppStorage("quality",store:prefs) var quality = true
    @AppStorage("menuFormat",store:prefs) var format = "Region + value"
    @State var login = SMAppService.mainApp.status == .enabled
    @State var message = ""
    @State var cleared = false
    var body:some View {
        Form {
            Section(L("General")) {
                Picker(L("Language"),selection:$lang) {
                    Text(L("System")).tag("system"); Text("English").tag("en"); Text("简体中文").tag("zh-Hans")
                }.onChange(of:lang) { model.changed() }
                Picker(L("Appearance"),selection:$theme) {
                    Text(L("System")).tag("system");Text(L("Light")).tag("light");Text(L("Dark")).tag("dark")
                }
                LabeledContent(L("Default grid")) { RegionChooser(id:$home) }
                Toggle(L("Launch at login"),isOn:Binding(get:{login},set:{ enabled in
                    do {
                        if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                        login = SMAppService.mainApp.status == .enabled
                        message = SMAppService.mainApp.status == .requiresApproval ? L("Approve in Login Items") : ""
                    } catch { message = error.localizedDescription }
                }))
                if !message.isEmpty { Text(message).foregroundStyle(.secondary) }
                Toggle(L("Show menu bar"),isOn:$showMenu).onChange(of:showMenu) {
                    if !showMenu { dock = true }
                    else { Task { await model.fetch(model.menuID) } }
                    StatusBar.active?.update()
                }
                Toggle(L("Show Dock icon"),isOn:$dock).disabled(!showMenu)
                    .onChange(of:dock) { NSApp.setActivationPolicy(dock ? .regular : .accessory) }
            }
            WidgetSettingsView()
            Section(L("Data")) {
                Toggle(L("Automatic refresh"),isOn:$auto)
                Picker(L("Check interval"),selection:$minutes) {
                    ForEach([5,10,15,30,60],id:\.self) { n in Text("\(n) min").tag(n) }
                }.disabled(!auto)
                Text(L("Refresh note")).font(.caption).foregroundStyle(.secondary)
                Picker(L("Default range"),selection:$model.defaultSpan) {
                    ForEach([1,7,30],id:\.self) { n in Text(L(spanLabel(n))).tag(n) }
                }.onChange(of:model.defaultSpan) { prefs.set(model.defaultSpan,forKey:"span") }
                LabeledContent(L("Preferred source"),value:Catalog.zone(home).provider.title)
                Text(L("Source note")).font(.caption).foregroundStyle(.secondary)
                Toggle(L("Show data quality"),isOn:$quality)
                HStack {
                    Button(L("Clear cache")) {
                        Task {
                            await GridService.shared.clear()
                            model.results = [:]; cleared = true
                            if model.showMenu { await model.fetch(model.menuID) }
                        }
                    }
                    Text(L(cleared ? "Cache cleared" : "Cache limit")).font(.caption).foregroundStyle(.secondary)
                }
            }
            Section(L("Display")) {
                Picker(L("Time zone"),selection:$time) {
                    Text(L("Grid local")).tag("grid");Text(L("Mac local")).tag("local");Text("UTC").tag("utc")
                }
                Picker(L("Power"),selection:$power) { ForEach(["Auto","MW","GW","TW"],id:\.self) { Text(L($0)).tag($0) } }
                Picker(L("Energy"),selection:$energy) { ForEach(["Auto","MWh","GWh","TWh"],id:\.self) { Text(L($0)).tag($0) } }
                Picker(L("Decimal places"),selection:$digits) {
                    ForEach(0...3,id:\.self) { n in Text(String(n)).tag(n) }
                }
                Toggle(L("Show flags"),isOn:$flags)
                Toggle(L("Show attribution"),isOn:$attribution)
            }
            Section(L("Menu bar")) {
                LabeledContent(L("Grid region")) { RegionChooser(id:$model.menuID) }
                Picker(L("Primary metric"),selection:$model.metric) {
                    ForEach(Metric.menu) { m in Text(L(m.id)).tag(m) }
                }
                Picker(L("Format"),selection:$format) {
                    ForEach(["Region + value","Value"],id:\.self) { Text(L($0)).tag($0) }
                }
                Text(L("Menu note")).font(.caption).foregroundStyle(.secondary)
                Button(L("Menu bar")+"   ⇧⌘M") { StatusBar.active?.toggle() }.disabled(!showMenu)
            }
            Section(L("API credentials")) {
                Text(L("Key note")).font(.callout)
                Credentials(name:"EIA")
                Credentials(name:"ENTSO-E")
            }
            Section(L("About")) {
                HStack {
                    Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:68,height:68)
                    VStack(alignment:.leading,spacing:4) {
                        Text("GridWave · Global Electricity Monitor").font(.headline)
                        let info = Bundle.main.infoDictionary
                        Text("v"+(info?["CFBundleShortVersionString"] as? String ?? "")+" ("+(info?["CFBundleVersion"] as? String ?? "")+")")
                        Text(L("The world's electricity, on your desktop.")).foregroundStyle(.secondary)
                    }
                }
                Button(L("Data Sources & Attribution")) { model.page = .sources }
                Text(L("Privacy note")).font(.caption)
            }
        }.formStyle(.grouped).onDisappear { model.changed() }
    }
}
struct Credentials:View {
    var name:String
    @State var token = ""
    @State var status = ""
    @State var busy = false
    var body:some View {
        VStack(alignment:.leading) {
            HStack {
                SecureField(name,text:$token,prompt:Text(L("Token")))
                Button(L("Save")) {
                    let value = token.trimmingCharacters(in:.whitespacesAndNewlines)
                    if !value.isEmpty && Vault.save(value,name) { status = "Saved";token = "" } else { status = "Keychain error" }
                }.disabled(token.isEmpty)
                Button(L("Test")) {
                    let value = token.isEmpty ? Vault.read(name) ?? "" : token
                    guard !value.isEmpty else { status = "API key required";return }
                    busy = true
                    Task {
                        defer { busy = false }
                        status = (try? await Sources.test(name,token:value)) == true ? "Connected" : "Connection failed"
                    }
                }.disabled(busy)
                Button(L("Delete"),role:.destructive) {
                    status = Vault.save("",name) ? "Deleted" : "Keychain error";token = ""
                }
            }
            if !status.isEmpty { Text(L(status)).font(.caption) }
        }
    }
}
struct SourcesView:View {
    let sources = [
        ("Energy-Charts.info · Fraunhofer ISE","https://api.energy-charts.info/","Energy-Charts.info · CC BY 4.0","Energy note"),
        ("Bundesnetzagentur | SMARD.de","https://www.smard.de/","Energy-Charts.info · CC BY 4.0","Market note"),
        ("Elexon Insights","https://www.elexon.co.uk/bsc/data/balancing-mechanism-reporting-agent/copyright-licence-bmrs-data/","Contains BMRS data © Elexon Limited copyright and database right 2026.","GB context"),
        ("NESO · Carbon Intensity","https://carbonintensity.org.uk/","NESO · CC BY 4.0","Carbon note"),
        ("NESO Data Portal","https://www.neso.energy/data-portal/neso-open-licence","Supported by National Energy SO Open Data","Embedded note"),
        ("RTE · éCO₂mix","https://odre.opendatasoft.com/explore/dataset/eco2mix-national-tr/","RTE · ODRÉ · Licence Ouverte 2.0","RTE context"),
        ("Ember","https://ember-energy.org/data/electricity-data-explorer/","Monthly and yearly electricity data, Ember · CC BY 4.0 · 2026-12-15","Ember context"),
        ("ONS Brasil","https://dados.ons.org.br/dataset/balanco-energia-subsistema","ONS · CC BY","ONS scope"),
        ("U.S. EIA-930","https://www.eia.gov/electricity/930-content/about.html","U.S. Energy Information Administration","EIA note")]
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                Text(L("Data Sources & Attribution")).font(.title.bold())
                Surface {
                    Label(L("Methodology"),systemImage:"function").font(.headline)
                    Text(L("Calculation note"))
                    Text(L("Time note"))
                    Link("Creative Commons Attribution 4.0",destination:URL(string:"https://creativecommons.org/licenses/by/4.0/")!)
                }
                ForEach(sources.indices,id:\.self) { i in
                    let source = sources[i]
                    Surface {
                        Link(source.0,destination:URL(string:source.1)!).font(.headline)
                        Text(L(source.3))
                        Text(source.2).foregroundStyle(.secondary).font(.caption).textSelection(.enabled)
                    }
                }
            }.padding(22)
        }
    }
}
