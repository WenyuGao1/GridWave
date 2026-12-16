import XCTest
import SwiftUI
import WidgetKit

extension GridWaveTests {
    func testThemeIsPerInstanceAndSurvivesTimelineUpdates() throws {
        let first = GridConfiguration(), second = GridConfiguration()
        for intent in [first, second] {
            intent.grid = GridEntity(id: "GB")
            intent.kind = .mix
            XCTAssertEqual(intent.theme, .system)
        }
        let points = try BritishData.parse(fixture("fuel.json"), kind: "FUELHH").sorted { $0.time < $1.time }
        let report = Report(zoneID: "GB", points: points)
        let reference = try XCTUnwrap(report.mix).time.addingTimeInterval(1800)
        first.theme = .deepOcean
        second.theme = .light
        let entries = [first, second].map { intent in
            GridTimeline().schedule(GridEntry(date: reference, configuration: intent, reports: [report])).entries
        }
        XCTAssertGreaterThan(entries[0].count, 1)
        XCTAssertEqual(entries[0].map(\.date), entries[1].map(\.date))
        XCTAssertTrue(entries[0].allSatisfy { $0.configuration.theme == .deepOcean })
        XCTAssertTrue(entries[1].allSatisfy { $0.configuration.theme == .light })
        second.theme = .dark
        XCTAssertEqual(first.theme, .deepOcean)
        XCTAssertEqual(first.metric, second.metric)
        XCTAssertEqual(first.regions, second.regions)
        XCTAssertEqual(GridConfiguration().theme, .system)
    }

    func testThemeRespectsSystemRendering() {
        for theme in WidgetTheme.allCases {
            XCTAssertEqual(theme.resolved(mode: .fullColor, showsBackground: true), theme)
            XCTAssertEqual(theme.resolved(mode: .fullColor, showsBackground: false), .system)
            XCTAssertEqual(theme.resolved(mode: .accented, showsBackground: true), .system)
            XCTAssertEqual(theme.resolved(mode: .vibrant, showsBackground: true), .system)
        }
    }

    @MainActor func testWidgetThemesAcrossFamiliesAndKinds() throws {
        let de = try country("DE"), fr = try country("FR")
        let prices = try XCTUnwrap(dict("prices.json")["FR"])
        let market = try EuropeanData.parse(JSONSerialization.data(withJSONObject: prices), kind: "price")
        let carbon = try BritishData.parse(fixture("carbon.json"), kind: "carbon")
        let french = Report(zoneID: "FR", points: (fr + market).sorted { $0.time < $1.time })
        let german = Report(zoneID: "DE", points: de)
        let britain = Report(zoneID: "GB", points: carbon.sorted { $0.time < $1.time })
        let dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent(".build/themes")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let sizes: [(WidgetFamily, Int, Int)] = [
            (.systemSmall, 134, 134), (.systemMedium, 304, 134),
            (.systemLarge, 304, 304), (.systemExtraLarge, 640, 304)
        ]
        for kind in DisplayKind.allCases {
            let reports = kind == .compare ? [french, german] : kind == .carbon ? [britain] : [french]
            for theme in WidgetTheme.allCases {
                let intent = GridConfiguration()
                intent.kind = kind
                intent.theme = theme
                intent.grid = GridEntity(id: reports[0].zoneID)
                intent.others = [GridEntity(id: "DE")]
                let data = reports.map { $0.widgetData(intent.metric) }
                XCTAssertNotNil(data[0].current(intent.metric), kind.rawValue)
                let entry = GridEntry(date: now, configuration: intent, reports: data)
                for (family, w, h) in sizes {
                    // The system supplies margins and container masking on a real widget.
                    // Deliberately run each override against the opposite host scheme.
                    let view = WidgetPanel(entry: entry, theme: intent.theme, previewFamily: family)
                        .frame(width: CGFloat(w), height: CGFloat(h))
                        .padding(14)
                        .background { intent.theme.backdrop }
                        .clipShape(RoundedRectangle(cornerRadius: 21, style: .continuous))
                        .environment(\.colorScheme, theme == .light ? .dark : .light)
                        .environment(\.widgetRenderingMode, .fullColor)
                    let renderer = ImageRenderer(content: view)
                    renderer.scale = 2
                    let image = try XCTUnwrap(renderer.cgImage)
                    XCTAssertEqual(image.width, (w + 28) * 2)
                    XCTAssertEqual(image.height, (h + 28) * 2)
                    let bitmap = NSBitmapImageRep(cgImage: image)
                    // The upper-right action needs a visible glyph on every theme and size.
                    let center = image.width - 2 * (14 + 12)
                    var brightest: CGFloat = 0, darkest: CGFloat = 1
                    for x in stride(from: center - 10, through: center + 10, by: 2) {
                        for y in stride(from: 34, through: 54, by: 2) {
                            let pixel = try XCTUnwrap(bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB))
                            brightest = max(brightest, pixel.greenComponent)
                            darkest = min(darkest, pixel.greenComponent)
                        }
                    }
                    XCTAssertGreaterThan(brightest - darkest, 0.25, "\(kind) \(theme) \(family)")
                    let bg = try XCTUnwrap(bitmap.colorAt(x: image.width / 2, y: 8)?.usingColorSpace(.sRGB))
                    switch theme {
                    case .system: break
                    case .light: XCTAssertGreaterThan(bg.redComponent, 0.9)
                    case .dark:
                        XCTAssertLessThan(bg.blueComponent, 0.2)
                        XCTAssertLessThan(abs(bg.blueComponent - bg.redComponent), 0.05)
                    case .deepOcean: XCTAssertGreaterThan(bg.blueComponent - bg.redComponent, 0.15)
                    }
                    let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
                    try png.write(to: dir.appendingPathComponent("\(kind.rawValue)-\(theme.rawValue)-\(w)x\(h).png"))
                }
            }
        }
    }
}
