import SwiftUI
import WidgetKit

/// The choice belongs only to this timeline entry. macOS can remove the
/// background or recolour a widget independently of the selected theme.
struct WidgetSurface: View {
    let entry: GridEntry
    @Environment(\.widgetRenderingMode) private var mode
    @Environment(\.showsWidgetContainerBackground) private var showsBackground

    var body: some View {
        let theme = entry.configuration.theme.resolved(mode: mode, showsBackground: showsBackground)
        WidgetPanel(entry: entry, theme: theme)
            .containerBackground(for: .widget) { theme.backdrop }
    }
}

extension WidgetTheme {
    func resolved(mode: WidgetRenderingMode, showsBackground: Bool) -> Self {
        mode == .fullColor && showsBackground ? self : .system
    }

    var secondaryText: Color {
        switch self {
        case .system: return .secondary
        case .light: return Color(red: 0.30, green: 0.34, blue: 0.42)
        case .dark: return Color(white: 0.78)
        case .deepOcean: return Color(red: 0.73, green: 0.86, blue: 0.97)
        }
    }

    var sourceText: AnyShapeStyle {
        self == .system ? AnyShapeStyle(.tertiary) : AnyShapeStyle(secondaryText.opacity(0.92))
    }

    var warningText: Color {
        switch self {
        case .system: return .orange
        case .light: return Color(red: 0.63, green: 0.26, blue: 0.015)
        case .dark, .deepOcean: return Color(red: 1, green: 0.72, blue: 0.31)
        }
    }

    @ViewBuilder var backdrop: some View {
        switch self {
        case .system:
            Color(nsColor: .windowBackgroundColor)
        case .light:
            Color(red: 0.985, green: 0.988, blue: 0.998)
        case .dark:
            Color(red: 0.105, green: 0.109, blue: 0.125)
        case .deepOcean:
            LinearGradient(
                colors: [
                    Color(red: 0.035, green: 0.225, blue: 0.337),
                    Color(red: 0.025, green: 0.126, blue: 0.250),
                    Color(red: 0.015, green: 0.067, blue: 0.165)
                ],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        }
    }
}

/// Apply contrast locally to text, dividers and symbols in every widget layout.
/// Explicit fuel colours and the app's own appearance stay independent.
struct WidgetForeground: ViewModifier {
    let theme: WidgetTheme

    @ViewBuilder func body(content: Content) -> some View {
        switch theme {
        case .system:
            content
        case .light:
            content
                .foregroundStyle(Color(red: 0.06, green: 0.09, blue: 0.15))
                .environment(\.colorScheme, .light)
        case .dark, .deepOcean:
            content
                .foregroundStyle(Color.white)
                .environment(\.colorScheme, .dark)
        }
    }
}
