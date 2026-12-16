import AppIntents
import XCTest

private actor RefreshProvider: DataProvider {
    private(set) var requests = [String]()
    let offline: Bool
    init(offline: Bool = false) { self.offline = offline }

    func load(_ zone: Zone, days: Int, now: Date) async throws -> Report {
        requests.append("\(zone.id)-\(days)")
        if offline { throw GridError.offline }
        return Report(zoneID: zone.id, points: [
            Sample(time: now, duration: 1800, values: [.demand: 200])
        ])
    }
}

extension GridWaveTests {
    func testRefreshBypassesFreshCacheAndKeepsWidgetRange() async throws {
        let disk = DiskStore(root: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        defer { try? FileManager.default.removeItem(at: disk.root) }
        let old = Report(zoneID: "GB", points: [Sample(time: now, duration: 1800, values: [.demand: 100])])
        try disk.write(old, "GB-7")
        try disk.write(old, "GB-1")
        let config = GridConfiguration()
        config.grid = GridEntity(id: "GB")
        config.range = .week
        config.theme = .deepOcean
        config.kind = .demand
        let action = RefreshWidgetIntent(configuration: config)
        XCTAssertFalse(RefreshWidgetIntent.isDiscoverable)
        if #available(macOS 26.0, *) {
            XCTAssertEqual(RefreshWidgetIntent.supportedModes, .background)
        } else {
            XCTAssertFalse(RefreshWidgetIntent.openAppWhenRun)
        }
        let provider = RefreshProvider()
        await action.refresh(using: GridService(disk: disk, provider: provider))
        XCTAssertEqual(disk.read("GB-7")?.current(.demand)?.value(.demand), 200)
        XCTAssertEqual(disk.read("GB-1")?.current(.demand)?.value(.demand), 100)
        XCTAssertEqual(config.theme, .deepOcean)
        // A separate timeline reader should see the result without a second download.
        let reader = GridService(disk: disk, provider: provider)
        let updated = await reader.load(gb, days: config.dataRange.days)
        XCTAssertEqual(updated.widgetData(.demand).current(.demand)?.value(.demand), 200)
        let requests = await provider.requests
        XCTAssertEqual(requests, ["GB-7"])
    }

    func testRefreshComparisonUsesEachConfiguredRegionOnce() async {
        let disk = DiskStore(root: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        defer { try? FileManager.default.removeItem(at: disk.root) }
        let config = GridConfiguration()
        config.grid = GridEntity(id: "FR")
        config.kind = .compare
        config.others = ["DE", "FR", "DE", "NL"].map { GridEntity(id: $0) }
        config.range = .month
        let action = RefreshWidgetIntent(configuration: config)
        XCTAssertEqual(action.grids.map(\.id), ["FR", "DE", "NL"])
        let provider = RefreshProvider()
        await action.refresh(using: GridService(disk: disk, provider: provider))
        let requests = await provider.requests
        XCTAssertEqual(requests.sorted(), ["DE-1", "FR-1", "NL-1"])
        XCTAssertEqual(config.range, .month)
    }

    func testOfflineRefreshPreservesLastObservationAndFetchTime() async throws {
        let disk = DiskStore(root: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        defer { try? FileManager.default.removeItem(at: disk.root) }
        let points = try BritishData.parse(fixture("fuel.json"), kind: "FUELHH").sorted { $0.time < $1.time }
        let old = Report(zoneID: "GB", points: points, fetched: now.addingTimeInterval(-3600))
        try disk.write(old, "GB-1")
        let config = GridConfiguration()
        config.grid = GridEntity(id: "GB")
        let provider = RefreshProvider(offline: true)
        await RefreshWidgetIntent(configuration: config).refresh(using: GridService(disk: disk, provider: provider))
        let saved = try XCTUnwrap(disk.read("GB-1"))
        XCTAssertEqual(saved.mix?.time, old.mix?.time)
        XCTAssertEqual(saved.mix?.total, old.mix?.total)
        XCTAssertEqual(saved.fetched, old.fetched)
        let requests = await provider.requests
        XCTAssertEqual(requests, ["GB-1"])
    }
}
