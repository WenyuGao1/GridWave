import SwiftUI
import WidgetKit
import XCTest

extension GridWaveTests {
    // Use the test process's argument domain only. Never write to the user's app group.
    @MainActor private func withLegendLanguages(_ body: (String) throws -> Void) rethrows {
        let domain = UserDefaults.argumentDomain
        let original = prefs.volatileDomain(forName: domain)
        defer { prefs.setVolatileDomain(original, forName: domain) }
        for locale in ["en", "zh-Hans"] {
            var settings = original
            settings["language"] = locale
            settings["MW"] = "Auto"
            settings["precision"] = 1
            prefs.setVolatileDomain(settings, forName: domain)
            XCTAssertEqual(L("Natural gas"), locale == "en" ? "Natural gas" : "天然气")
            try body(locale)
        }
    }

    @MainActor private func renderLegend<V: View>(_ view: V, width: Int, save: String? = nil) throws -> CGImage {
        let renderer = ImageRenderer(content: view.environment(\.colorScheme, .light))
        renderer.proposedSize = ProposedViewSize(width: CGFloat(width), height: nil)
        renderer.scale = 2
        let image = try XCTUnwrap(renderer.cgImage)
        if let save { try writePreview(NSBitmapImageRep(cgImage: image), named: save) }
        return image
    }

    private func writePreview(_ bitmap: NSBitmapImageRep, named name: String) throws {
        let dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent(".build/legends")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let data = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        try data.write(to: dir.appendingPathComponent("\(name).png"))
    }

    @MainActor func testLegendColumnsStayCompactWhenGivenExtraWidth() throws {
        let gbPoint = try XCTUnwrap(BritishData.parse(fixture("fuel.json"), kind: "FUELHH").max { $0.time < $1.time })
        let dePoint = try XCTUnwrap(country("DE").last)
        try withLegendLanguages { locale in
            for (point, zone) in [(gbPoint, gb), (dePoint, Catalog.zone("DE"))] {
                for detail in [false, true] {
                    let legend = FuelRows(point: point, zone: zone, placement: .dashboard,
                                          limit: detail ? 30 : 7, both: true, detail: detail)
                    let normal = try renderLegend(legend, width: 320)
                    let expanded = try renderLegend(legend, width: 900)
                    XCTAssertEqual(normal.width, expanded.width)
                    XCTAssertLessThan(normal.width, 2 * 310)
                    let row = DashboardMixRow(point: point, zone: zone,
                                              generation: Metric.generation.format(point.total, zone), detail: detail)
                    for width in [510, 780, 1140] {
                        let view = row.monospacedDigit().frame(width: CGFloat(width), alignment: .leading)
                        // Native progress bars require AppKit for an accurate snapshot.
                        let host = NSHostingView(rootView: view.padding(10).background(.white)
                            .environment(\.colorScheme, .light).environment(\.displayScale, 2))
                        host.setFrameSize(host.fittingSize)
                        host.layoutSubtreeIfNeeded()
                        XCTAssertEqual(host.bounds.width, CGFloat(width + 20), accuracy: 1)
                        if !detail && width >= 780 { XCTAssertEqual(host.bounds.height, 185, accuracy: 1) }
                        if !detail && width == 510 { XCTAssertGreaterThan(host.bounds.height, 185) }
                        let rep = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
                        host.cacheDisplay(in: host.bounds, to: rep)
                        try writePreview(rep, named: "\(locale)-\(zone.id)-\(detail ? "detail" : "group")-\(width)")
                    }
                }
            }
        }
    }

    @MainActor func testWidgetLegendStaysCenteredAndCompact() throws {
        let fuels = try BritishData.parse(fixture("fuel.json"), kind: "FUELHH")
        let demand = try BritishData.parse(fixture("gb.json"), kind: "INDO")
        let points = (fuels + demand).sorted { $0.time < $1.time }
        let report = Report(zoneID: "GB", points: points).widgetData(.generation)
        let point = try XCTUnwrap(report.mix)
        try withLegendLanguages { locale in
            for (family, width, height) in [(WidgetFamily.systemMedium, 304, 134),
                                            (.systemLarge, 304, 304), (.systemExtraLarge, 640, 304)] {
                for power in [false, true] {
                    let legend = FuelRows(point: point, zone: gb, placement: .widget, limit: 7,
                                          power: power, both: family == .systemExtraLarge).font(.caption)
                    let normal = try renderLegend(legend, width: 240)
                    let expanded = try renderLegend(legend, width: 540)
                    XCTAssertEqual(normal.width, expanded.width)
                    XCTAssertLessThan(normal.width, 2 * 230)

                    let intent = GridConfiguration()
                    intent.grid = GridEntity(id: "GB")
                    intent.kind = .mix
                    intent.power = power
                    intent.theme = .deepOcean
                    let entry = GridEntry(date: point.time, configuration: intent, reports: [report])
                    let panel = WidgetPanel(entry: entry, theme: .deepOcean, previewFamily: family)
                        .frame(width: CGFloat(width), height: CGFloat(height))
                        .padding(14).background { WidgetTheme.deepOcean.backdrop }
                        .clipShape(RoundedRectangle(cornerRadius: 21, style: .continuous))
                        .environment(\.widgetRenderingMode, .fullColor)
                    let image = try renderLegend(panel, width: width + 28,
                                                 save: "\(locale)-\(power ? "power" : "share")-\(width)x\(height)")
                    // Scan the horizontal band containing only the ring and legend.
                    let pixels = NSBitmapImageRep(cgImage: image)
                    let band = 84..<(height == 134 ? 248 : 270)
                    func containsInk(_ x: Int) -> Bool {
                        band.contains { y in
                            guard let color = pixels.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { return false }
                            return max(color.redComponent, color.greenComponent, color.blueComponent) > 0.6
                        }
                    }
                    let left = try XCTUnwrap((0..<image.width).first(where: containsInk))
                    let right = try XCTUnwrap((0..<image.width).last(where: containsInk))
                    XCTAssertEqual(left, image.width - 1 - right, accuracy: 5)
                    XCTAssertGreaterThan(left, 28)
                }
            }
        }
    }
}
