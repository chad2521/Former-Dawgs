import SwiftUI

extension Color {
    static let msMaroon = Color(red: 0.44, green: 0.04, blue: 0.12)
    // Interactive foregrounds: preserve brand maroon in light mode and use rose in dark mode.
    // Solid fills remain Color.msMaroon so white text on them stays readable.
    static let msMaroonAccent = Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 1.0, green: 179.0 / 255.0, blue: 196.0 / 255.0, alpha: 1)
                : UIColor(red: 0.44, green: 0.04, blue: 0.12, alpha: 1)
        }
    )
    static let msMaroonText = Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? .white : UIColor(red: 0.44, green: 0.04, blue: 0.12, alpha: 1)
        }
    )
    static let appText = Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? .white : .label
        }
    )
    static let appSecondaryText = Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? .white : .secondaryLabel
        }
    )
    static let appCorrectText = Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? .white : .systemGreen
        }
    )
    static let appErrorText = Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? .white : .systemRed
        }
    )
}

/// Link content renders hierarchical .secondary as a faded tint, which is too dim in dark mode.
struct AccentSecondaryText: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    @ViewBuilder
    func body(content: Content) -> some View {
        if colorScheme == .dark {
            content.foregroundStyle(Color(red: 0.90, green: 0.80, blue: 0.83))
        } else {
            content.foregroundStyle(.secondary)
        }
    }
}

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var iconName: String {
        switch self {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max.fill"
        case .dark: "moon.fill"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
