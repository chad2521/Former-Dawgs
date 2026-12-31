import SwiftUI
import UIKit

/// Dark mode accent choices. Change `current` below to switch options.
/// A — light neutral gray: #D1D1D6, secondary #B4B4B8
/// B — bright cool silver: #E5E5EA, secondary #BAC2CE
/// C — warm gray:         #D8CFC2, secondary #BDB4A8
enum DarkAccentPalette {
    case lightGray
    case coolSilver
    case warmGray

    static let current: DarkAccentPalette = .coolSilver

    var accent: UInt32 {
        switch self {
        case .lightGray: 0xD1D1D6
        case .coolSilver: 0xE5E5EA
        case .warmGray: 0xD8CFC2
        }
    }

    var secondary: UInt32 {
        switch self {
        case .lightGray: 0xB4B4B8
        case .coolSilver: 0xBAC2CE
        case .warmGray: 0xBDB4A8
        }
    }

    static func color(_ hex: UInt32) -> UIColor {
        UIColor(
            red: CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(hex & 0xFF) / 255.0,
            alpha: 1
        )
    }
}

extension Color {
    static let msMaroon = Color(red: 0.44, green: 0.04, blue: 0.12)
    // Interactive foregrounds: preserve brand maroon in light mode and use gray in dark mode.
    // Solid fills remain Color.msMaroon so white text on them stays readable.
    static let msMaroonAccent = Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? DarkAccentPalette.color(DarkAccentPalette.current.accent)
                : UIColor(red: 0.44, green: 0.04, blue: 0.12, alpha: 1)
        }
    )
    static let appSelectedTab = Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? .white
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
            content.foregroundStyle(Color(uiColor: DarkAccentPalette.color(DarkAccentPalette.current.secondary)))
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
