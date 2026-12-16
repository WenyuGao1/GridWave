import WidgetKit
import AppIntents
import SwiftUI

struct GridEntity: AppEntity {
    static var typeDisplayRepresentation:TypeDisplayRepresentation = "Grid region"
    static var defaultQuery = GridQuery()
    let id:String
    var displayRepresentation:DisplayRepresentation {
        let zone = Catalog.zone(id)
        return DisplayRepresentation(title:"\(zone.title)",subtitle:"\(id) · \(zone.subtitle)")
    }
}
struct GridQuery: EntityStringQuery {
    func entities(for identifiers:[String]) async throws -> [GridEntity] {
        identifiers.compactMap { Catalog.index[$0] == nil ? nil : GridEntity(id:$0) }
    }
    func entities(matching string:String) async throws -> [GridEntity] {
        Catalog.all.filter { $0.matches(string) }.map { GridEntity(id:$0.id) }
    }
    func suggestedEntities() async throws -> [GridEntity] {
        Catalog.all.map { GridEntity(id:$0.id) }
    }
    func defaultResult() async -> GridEntity? { GridEntity(id:Catalog.initial[0]) }
}
enum DisplayKind: String, AppEnum {
    case mix,demand,green,clean,carbon,price,compare,overview
    static var typeDisplayRepresentation:TypeDisplayRepresentation = "Widget type"
    static var caseDisplayRepresentations:[Self:DisplayRepresentation] = [
        .mix:"Energy Mix",.demand:"Grid Demand",.green:"Renewable Energy",.clean:"Low Carbon Energy",
        .carbon:"Carbon Intensity",.price:"Electricity Price",.compare:"Grid Comparison",.overview:"Grid Overview"]
}
enum Indicator:String,AppEnum {
    case demand,generation,green,clean,carbon,price
    static var typeDisplayRepresentation:TypeDisplayRepresentation = "Primary metric"
    static var caseDisplayRepresentations:[Self:DisplayRepresentation] = [
        .demand:"Demand",.generation:"Generation",.green:"Renewable share",.clean:"Low-carbon share",.carbon:"Carbon intensity",.price:"Wholesale price"]
    var metric:Metric {
        switch self { case .demand:return .demand;case .generation:return .generation;case .green:return .renewables;case .clean:return .clean;case .carbon:return .carbon;case .price:return .price }
    }
}
enum StyleChoice:String,AppEnum {
    case automatic,ring,line
    static var typeDisplayRepresentation:TypeDisplayRepresentation = "Chart"
    static var caseDisplayRepresentations:[Self:DisplayRepresentation] = [.automatic:"Automatic",.ring:"Donut",.line:"Trend"]
}
enum WidgetTheme: String, AppEnum {
    case system, light, dark, deepOcean

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Theme"
    static var caseDisplayRepresentations: [Self: DisplayRepresentation] = [
        .system: "Follow System", .light: "Light", .dark: "Dark", .deepOcean: "Deep Ocean Blue"
    ]

    var label: String {
        switch self {
        case .system: return L("Follow System")
        case .light: return L("Light")
        case .dark: return L("Dark")
        case .deepOcean: return L("Deep Ocean Blue")
        }
    }
}
enum TimeChoice:String,AppEnum {
    case day,week,month
    static var typeDisplayRepresentation:TypeDisplayRepresentation = "Range"
    static var caseDisplayRepresentations:[Self:DisplayRepresentation] = [.day:"24 Hours",.week:"7 Days",.month:"30 Days"]
    var days:Int { self == .day ? 1 : self == .week ? 7 : 30 }
}
struct GridConfiguration:WidgetConfigurationIntent {
    static var title:LocalizedStringResource = "GridWave"
    static var description = IntentDescription("Choose a region and an electricity metric.")
    @Parameter(title:"Grid region") var grid:GridEntity?
    @Parameter(title:"Widget type",default:.mix) var kind:DisplayKind
    @Parameter(title:"Theme",default:.system) var theme:WidgetTheme
    @Parameter(title:"Primary metric",default:.demand) var indicator:Indicator
    @Parameter(title:"Compare with") var others:[GridEntity]?
    @Parameter(title:"Show power",default:false) var power:Bool
    @Parameter(title:"Chart",default:.automatic) var chart:StyleChoice
    @Parameter(title:"Range",default:.day) var range:TimeChoice
    @Parameter(title:"Show carbon",default:true) var showCarbon:Bool
    @Parameter(title:"Show price",default:true) var showPrice:Bool
    @Parameter(title:"Show time",default:true) var showTime:Bool
    var zone:Zone { Catalog.zone(grid?.id ?? Catalog.initial[0]) }
    var metric:Metric {
        switch kind {
        case .mix:return .generation
        case .demand:return .demand
        case .green:return power ? .greenMW : .renewables
        case .clean:return power ? .cleanMW : .clean
        case .carbon:return .carbon
        case .price:return .price
        default:return indicator.metric
        }
    }
    var regions:[Zone] {
        guard kind == .compare else { return [zone] }
        let extra = others?.map(\.id) ?? Catalog.initial
        return extra.reduce(into:[zone]) { a,id in
            if a.count < 6,let z = Catalog.index[id],!a.contains(z) { a.append(z) }
        }
    }
}

extension DisplayKind {
    var label: String {
        switch self {
        case .mix: return L("Energy Mix")
        case .demand: return L("Grid Demand")
        case .green: return L("Renewable Energy")
        case .clean: return L("Low Carbon Energy")
        case .carbon: return L("Carbon Intensity")
        case .price: return L("Electricity Price")
        case .compare: return L("Grid Comparison")
        case .overview: return L("Grid Overview")
        }
    }
}
