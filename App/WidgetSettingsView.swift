import SwiftUI
import WidgetKit

struct WidgetSettingsView: View {
    @State private var configured: [WidgetInfo] = []
    @State private var loading = false
    @State private var failure = false

    var body: some View {
        Section(L("Widgets")) {
            HStack {
                Label(L("Configured by macOS"), systemImage: "rectangle.3.group")
                Spacer()
                if loading {
                    ProgressView().controlSize(.small)
                } else if failure {
                    Text(L("Unavailable")).foregroundStyle(.secondary)
                } else {
                    Text(String(configured.count)).monospacedDigit().foregroundStyle(.secondary)
                }
                Button(L("Check widgets")) { readConfigurations() }.disabled(loading)
            }
            ForEach(Array(configured.enumerated()), id: \.offset) { _, widget in
                LabeledContent(sizeName(widget.family)) {
                    if let intent = widget.widgetConfigurationIntent(of: GridConfiguration.self) {
                        Text(intent.regions.map(\.id).joined(separator: " · ") + "  " + intent.kind.label + " · " + intent.theme.label)
                            .multilineTextAlignment(.trailing)
                    } else {
                        Text(L("Configuration unavailable"))
                    }
                }
            }
            Text(L("Widget setup")).font(.callout).foregroundStyle(.secondary)
            Link(L("Apple widget guide"), destination: URL(string: "https://support.apple.com/guide/mac-help/mchl52be5da5/mac")!)
        }.onAppear { readConfigurations() }
    }

    private func sizeName(_ family: WidgetFamily) -> String {
        switch family {
        case .systemSmall: return L("Small")
        case .systemMedium: return L("Medium")
        case .systemLarge: return L("Large")
        case .systemExtraLarge: return L("Extra Large")
        default: return "GridWave"
        }
    }

    private func readConfigurations() {
        guard !loading else { return }
        loading = true
        WidgetCenter.shared.getCurrentConfigurations { result in
            Task { @MainActor in
                loading = false
                switch result {
                case .success(let widgets):
                    configured = widgets.filter { $0.kind == "GridPulse.Monitor" }
                    failure = false
                case .failure:
                    configured = []
                    failure = true
                }
            }
        }
    }
}
