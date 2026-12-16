import AppIntents
import Foundation
import OSLog

extension GridConfiguration {
    // Comparisons use a single day regardless of the chart range setting.
    var dataRange: TimeChoice { kind == .compare ? .day : range }
}

struct RefreshWidgetIntent: AppIntent {
    static var title: LocalizedStringResource = "Refresh"
    static var isDiscoverable: Bool { false }
    static var openAppWhenRun: Bool { false }
    @available(macOS 26.0, *)
    static var supportedModes: IntentModes { .background }

    @Parameter(title: "Grid region") var grids: [GridEntity]
    @Parameter(title: "Range") var range: TimeChoice

    init() {}

    init(configuration: GridConfiguration) {
        grids = configuration.regions.map { GridEntity(id: $0.id) }
        range = configuration.dataRange
    }

    func perform() async throws -> some IntentResult {
        // WidgetKit reloads the tapped widget after perform returns. Finish the
        // shared-cache writes first, without reloading every widget of this kind.
        let log = Logger(subsystem: "com.wenyugao.GridPulse.Widget", category: "manualRefresh")
        log.notice("Widget refresh started")
        await refresh(using: .shared)
        log.notice("Widget refresh completed")
        return .result()
    }

    func refresh(using service: GridService) async {
        let days = range.days
        await withTaskGroup(of: Void.self) { group in
            for grid in grids {
                guard let zone = Catalog.index[grid.id] else { continue }
                group.addTask {
                    _ = await service.load(zone, days: days, force: true)
                }
            }
        }
    }
}
