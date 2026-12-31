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

// MARK: - Sleek Card Style

struct SleekCardStyle: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var cornerRadius: CGFloat = 21
    var fill: Color = Color(.secondarySystemGroupedBackground)
    var borderColor: Color? = nil
    var borderWidth: CGFloat = 1

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background(fill, in: shape)
            .overlay(
                shape.strokeBorder(resolvedBorderColor, lineWidth: resolvedBorderWidth)
            )
            .shadow(
                color: colorScheme == .dark ? Color.black.opacity(0.28) : Color.black.opacity(0.065),
                radius: colorScheme == .dark ? 10 : 14,
                x: 0,
                y: colorScheme == .dark ? 4 : 6
            )
            .shadow(
                color: colorScheme == .dark ? .clear : Color.black.opacity(0.03),
                radius: 3,
                x: 0,
                y: 1
            )
    }

    private var resolvedBorderColor: Color {
        if let borderColor { return borderColor }
        return colorScheme == .dark ? Color.white.opacity(0.09) : Color.black.opacity(0.04)
    }

    private var resolvedBorderWidth: CGFloat {
        if borderColor != nil { return borderWidth }
        return colorScheme == .dark ? 0.75 : 0.5
    }
}

extension View {
    func sleekCard(
        cornerRadius: CGFloat = 21,
        fill: Color = Color(.secondarySystemGroupedBackground),
        borderColor: Color? = nil,
        borderWidth: CGFloat = 1
    ) -> some View {
        modifier(
            SleekCardStyle(
                cornerRadius: cornerRadius,
                fill: fill,
                borderColor: borderColor,
                borderWidth: borderWidth
            )
        )
    }
}

// MARK: - Subtle Header Shimmer

struct SubtleShimmerModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var active: Bool = true
    var period: TimeInterval = 4.6
    var sweepDuration: TimeInterval = 1.15

    func body(content: Content) -> some View {
        if !active || reduceMotion {
            content
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
                let elapsed = timeline.date.timeIntervalSinceReferenceDate
                    .truncatingRemainder(dividingBy: period)
                let progress = elapsed < sweepDuration ? elapsed / sweepDuration : -1.0

                content
                    .overlay {
                        if progress >= 0 {
                            GeometryReader { proxy in
                                let width = max(proxy.size.width, 1)
                                let bandWidth = max(width * 0.42, 72)
                                let xOffset = -bandWidth + (width + bandWidth * 2) * progress

                                LinearGradient(
                                    colors: [
                                        .clear,
                                        Color(uiColor: DarkAccentPalette.color(0xE5E5EA)).opacity(0.45),
                                        Color.white.opacity(0.72),
                                        Color(uiColor: DarkAccentPalette.color(0xE5E5EA)).opacity(0.45),
                                        .clear
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                                .frame(width: bandWidth)
                                .offset(x: xOffset)
                            }
                            .mask(content)
                            .allowsHitTesting(false)
                        }
                    }
            }
        }
    }
}

extension View {
    func subtleShimmer(active: Bool = true, period: TimeInterval = 4.6) -> some View {
        modifier(SubtleShimmerModifier(active: active, period: period))
    }
}
