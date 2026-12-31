import SwiftUI
import UIKit

/// Shared width breakpoints so every tab adapts the same way on wide iPhone
/// displays (unfolded / dual-screen iPhones, landscape Pro Max) and iPad.
enum AdaptiveLayout {
    /// Width at which card stacks switch to two side-by-side columns.
    /// Unfolded and dual-screen iPhones land at or above this.
    static let multiColumnMinWidth: CGFloat = 640
    /// Width at which content stops stretching and centers.
    static let wideMinWidth: CGFloat = 900
    /// Max width for scrolling card content.
    static let maxContentWidth: CGFloat = 980
    /// Max width for list-style screens, which read poorly when very wide.
    static let maxListWidth: CGFloat = 760
    /// Minimum width for a row when rows flow into an adaptive grid.
    static let rowMinWidth: CGFloat = 300

    /// Horizontal inset that centers a list of `maxWidth` inside `containerWidth`.
    static func centeringInset(for containerWidth: CGFloat, maxWidth: CGFloat = maxListWidth) -> CGFloat {
        max(0, (containerWidth - maxWidth) / 2)
    }
}

extension View {
    /// Caps content to a readable width and centers it on wide displays.
    func readableContentWidth(_ maxWidth: CGFloat = AdaptiveLayout.maxContentWidth) -> some View {
        frame(maxWidth: maxWidth)
            .frame(maxWidth: .infinity)
    }

    /// Centers List / scroll content on wide displays by insetting its margins.
    /// On narrow screens it passes `nil` so the system default margins stay intact.
    func readableListMargins(_ maxWidth: CGFloat = AdaptiveLayout.maxListWidth) -> some View {
        GeometryReader { geometry in
            let inset = AdaptiveLayout.centeringInset(for: geometry.size.width, maxWidth: maxWidth)
            contentMargins(.horizontal, inset > 0 ? inset : nil, for: .scrollContent)
        }
    }
}

struct SectionHeader: View {
    let title: String
    let systemImage: String

    var body: some View {
        Label {
            Text(title)
                .foregroundStyle(.primary)
        } icon: {
            Image(systemName: systemImage)
                .foregroundStyle(Color.msMaroonText)
        }
        .font(.headline)
    }
}

struct RollingStatText: View {
    let value: String
    var font: Font = .title3.weight(.bold)
    var color: Color = .primary

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var displayedValue: String = ""
    @State private var hasAppeared = false

    private static func zeroPlaceholder(for text: String) -> String {
        guard text.contains(where: { $0.isNumber }) else { return text }
        return String(text.map { $0.isNumber ? "0" : $0 })
    }

    var body: some View {
        Text(hasAppeared || reduceMotion ? (displayedValue.isEmpty ? value : displayedValue) : Self.zeroPlaceholder(for: value))
            .font(font)
            .foregroundStyle(color)
            .monospacedDigit()
            .contentTransition(reduceMotion ? .identity : .numericText())
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .task(id: value) {
                if reduceMotion {
                    displayedValue = value
                    hasAppeared = true
                    return
                }
                if !hasAppeared {
                    displayedValue = Self.zeroPlaceholder(for: value)
                    try? await Task.sleep(nanoseconds: 90_000_000)
                    guard !Task.isCancelled else { return }
                    withAnimation(.spring(response: 0.62, dampingFraction: 0.84)) {
                        hasAppeared = true
                        displayedValue = value
                    }
                } else if displayedValue != value {
                    withAnimation(.spring(response: 0.44, dampingFraction: 0.84)) {
                        displayedValue = value
                    }
                }
            }
    }
}

struct PulsingLiveDot: View {
    var size: CGFloat = 8
    var color: Color = .red

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPulsing = false

    var body: some View {
        ZStack {
            if !reduceMotion {
                Circle()
                    .fill(color.opacity(0.45))
                    .frame(width: size, height: size)
                    .scaleEffect(isPulsing ? 2.25 : 1.0)
                    .opacity(isPulsing ? 0.0 : 0.72)
            }
            Circle()
                .fill(color)
                .frame(width: size, height: size)
        }
        .frame(width: size * 2.2, height: size * 2.2)
        .onAppear {
            guard !reduceMotion else { return }
            isPulsing = false
            withAnimation(.easeOut(duration: 1.45).repeatForever(autoreverses: false)) {
                isPulsing = true
            }
        }
        .accessibilityHidden(true)
    }
}

struct FavoriteStarButton: View {
    let isFavorite: Bool
    let accessibilityLabel: String
    var size: CGFloat = 18
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scale: CGFloat = 1.0
    @State private var burstProgress: CGFloat = 0
    @State private var showBurst = false

    private let dotCount = 8

    var body: some View {
        Button {
            let becomingFavorite = !isFavorite
            action()
            triggerFeedback(becomingFavorite: becomingFavorite)
        } label: {
            ZStack {
                if showBurst && !reduceMotion {
                    ZStack {
                        ForEach(0..<dotCount, id: \.self) { index in
                            burstDot(index: index)
                        }
                    }
                    .allowsHitTesting(false)
                }

                Image(systemName: isFavorite ? "star.fill" : "star")
                    .font(.system(size: size, weight: .semibold))
                    .foregroundStyle(isFavorite ? Color.yellow : Color.secondary)
                    .scaleEffect(scale)
            }
            .frame(width: max(32, size + 14), height: max(32, size + 14))
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(accessibilityLabel)
    }

    private func burstDot(index: Int) -> some View {
        let angle = (Double(index) / Double(dotCount)) * .pi * 2.0
        let distance = 10.0 + Double(burstProgress) * 14.0
        let dotSize: CGFloat = index.isMultiple(of: 2) ? 5.0 : 3.8
        let dotColor: Color = index.isMultiple(of: 2) ? Color.msMaroon : Color.msMaroonAccent
        let dotScale = max(0.15, 1.0 - burstProgress * 0.75)
        let dotOpacity = Double(max(0, 1.0 - burstProgress))
        return Circle()
            .fill(dotColor)
            .frame(width: dotSize, height: dotSize)
            .offset(x: CGFloat(cos(angle) * distance), y: CGFloat(sin(angle) * distance))
            .scaleEffect(dotScale)
            .opacity(dotOpacity)
    }

    private func triggerFeedback(becomingFavorite: Bool) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        guard !reduceMotion else { return }

        if becomingFavorite {
            burstProgress = 0
            showBurst = true
            withAnimation(.easeOut(duration: 0.09)) {
                scale = 0.72
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.44)) {
                    scale = 1.28
                }
                withAnimation(.easeOut(duration: 0.46)) {
                    burstProgress = 1.0
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                    scale = 1.0
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.52) {
                showBurst = false
                burstProgress = 0
            }
        } else {
            withAnimation(.spring(response: 0.24, dampingFraction: 0.68)) {
                scale = 0.85
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                withAnimation(.spring(response: 0.26, dampingFraction: 0.72)) {
                    scale = 1.0
                }
            }
        }
    }
}

struct StatTile: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)
            RollingStatText(value: value, font: .title3.weight(.bold), color: .primary)
        }
        .frame(maxWidth: .infinity, minHeight: 74, alignment: .leading)
        .padding(14)
        .sleekCard(cornerRadius: 18)
    }
}

struct RowLink: View {
    let title: String
    let subtitle: String
    let systemImage: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.title3)
                .frame(width: 28)
                .foregroundStyle(Color.appText)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(Color.appText)
                    .multilineTextAlignment(.leading)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(Color.appSecondaryText)
            }

            Spacer()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sleekCard(cornerRadius: 18)
    }
}

struct LoadingView: View {
    var body: some View {
        HStack {
            ProgressView()
            Text("Loading today's update...")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
    }
}

struct EmptyStateView: View {
    let playerName: String

    var body: some View {
        Text("Tap refresh to load \(playerName)'s latest dashboard.")
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .padding()
    }
}

struct HeaderLogoView: View {
    let url: URL?
    let height: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isAnimating = false

    var body: some View {
        ZStack {
            logoContent
                .frame(maxWidth: 320)
                .frame(height: height)
        }
        .frame(maxWidth: 320)
        .frame(height: height)
        .rotation3DEffect(
            .degrees(reduceMotion ? 0 : (isAnimating ? 16 : -16)),
            axis: (x: 0, y: 1, z: 0),
            perspective: 0.45
        )
        .compositingGroup()
        .shadow(color: Color.msMaroon.opacity(isAnimating && !reduceMotion ? 0.24 : 0.12), radius: 12, x: 0, y: 6)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                isAnimating = true
            }
        }
        .accessibilityLabel("Mississippi State script logo")
    }

    @ViewBuilder
    private var logoContent: some View {
        AsyncImage(url: url, transaction: Transaction(animation: .easeInOut)) { phase in
            switch phase {
            case .success(let image):
                image.resizable().scaledToFit()
            case .failure:
                Text("State")
                    .font(.system(size: 64, weight: .bold, design: .serif))
                    .italic()
                    .foregroundStyle(Color.msMaroonText)
                    .minimumScaleFactor(0.7)
            case .empty:
                ProgressView().controlSize(.large)
            @unknown default:
                EmptyView()
            }
        }
    }

}

struct RemoteLogoImage: View {
    let url: URL?
    let accessibilityLabel: String
    let height: CGFloat

    var body: some View {
        AsyncImage(url: url) { phase in
            switch phase {
            case .success(let image):
                image.resizable().scaledToFit()
            case .failure:
                Image(systemName: "photo")
                    .resizable()
                    .scaledToFit()
                    .padding(12)
                    .foregroundStyle(.secondary)
            case .empty:
                ProgressView().tint(.white.opacity(0.8))
            @unknown default:
                EmptyView()
            }
        }
        .frame(width: height, height: height)
        .accessibilityLabel(accessibilityLabel)
    }
}

struct PlayerHeadshotImage: View {
    let url: URL?
    let initials: String
    let accessibilityLabel: String
    let size: CGFloat

    var body: some View {
        AsyncImage(url: url) { phase in
            switch phase {
            case .success(let image):
                image.resizable().scaledToFill()
            case .failure:
                initialsFallback
            case .empty:
                ProgressView().tint(.white.opacity(0.8))
            @unknown default:
                initialsFallback
            }
        }
        .frame(width: size, height: size)
        .background(Color.white.opacity(0.12))
        .clipShape(Circle())
        .overlay(
            Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
        )
        .accessibilityLabel(accessibilityLabel)
    }

    private var initialsFallback: some View {
        Text(initials)
            .font(.system(size: size * 0.36, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
    }
}

struct FavoritesStrip: View {
    let players: [PlayerCatalogEntry]
    @Binding var selectedPlayerID: Int
    var activeTodayIDs: Set<Int> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Favorites", systemImage: "star.fill")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(players) { player in
                        Button {
                            selectedPlayerID = player.id
                        } label: {
                            HStack(spacing: 6) {
                                if activeTodayIDs.contains(player.id) {
                                    Circle()
                                        .fill(Color.green)
                                        .frame(width: 8, height: 8)
                                        .accessibilityLabel("Game today")
                                }
                                Text(player.displayName)
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(player.id == selectedPlayerID ? Color.msMaroon : Color(.secondarySystemGroupedBackground))
                            .foregroundStyle(player.id == selectedPlayerID ? .white : .primary)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

struct TodayGameBanner: View {
    let game: TodayGame
    var isTracking: Bool = false
    var onTrack: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: iconName)
                .font(.title3)
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(stateColor)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(stateLabel)
                    .font(.caption)
                    .fontWeight(.bold)
                    .textCase(.uppercase)
                    .foregroundStyle(Color.msMaroonText)
                Text(game.headline)
                    .font(.headline)
                Text(game.statusText)
                    .font(.subheadline)
                    .foregroundStyle(Color.appSecondaryText)
            }
            Spacer(minLength: 0)

            if let onTrack, game.state != .final {
                Button(action: onTrack) {
                    Label(isTracking ? "Tracking" : "Track Live", systemImage: isTracking ? "dot.radiowaves.left.and.right" : "bell.badge.fill")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(isTracking ? .gray : .msMaroon)
                .disabled(isTracking)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sleekCard(
            cornerRadius: 20,
            borderColor: game.state == .live ? Color.red.opacity(0.35) : nil,
            borderWidth: 1.25
        )
    }

    private var iconName: String {
        switch game.state {
        case .scheduled: return "clock.fill"
        case .live: return "dot.radiowaves.left.and.right"
        case .final: return "flag.checkered"
        }
    }

    private var stateColor: Color {
        switch game.state {
        case .scheduled: return .blue
        case .live: return .red
        case .final: return .gray
        }
    }

    private var stateLabel: String {
        switch game.state {
        case .scheduled: return "Tonight's Game"
        case .live: return "Live Now"
        case .final: return "Today's Result"
        }
    }
}

struct BrandHeader: View {
    let isLandscape: Bool
    let isWidePortrait: Bool

    var body: some View {
        HStack {
            Spacer()
            HeaderLogoView(
                url: URL(string: "https://upload.wikimedia.org/wikipedia/commons/thumb/1/18/Mississippi_State_Bulldogs_script_logo.svg/960px-Mississippi_State_Bulldogs_script_logo.svg.png"),
                height: isWidePortrait ? 76 : (isLandscape ? 68 : 84)
            )
            Spacer()
        }
        .padding(.vertical, isWidePortrait ? 8 : (isLandscape ? 6 : 8))
        .frame(maxWidth: .infinity)
        .background(Color.clear)
    }
}

struct ErrorRetryView: View {
    let message: String
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            Text(message)
                .font(.footnote)
                .foregroundStyle(.red)
            Button("Retry", action: onRetry)
                .font(.footnote)
                .buttonStyle(.bordered)
                .tint(.red)
        }
        .padding(.top, 4)
    }
}

enum PlayerSortOption: String, CaseIterable, Identifiable {
    case name
    case level
    case stateYear

    var id: String { rawValue }

    var title: String {
        switch self {
        case .name: "A-Z"
        case .level: "Level"
        case .stateYear: "State Year"
        }
    }

    var iconName: String {
        switch self {
        case .name: "textformat.abc"
        case .level: "line.3.horizontal.decrease.circle"
        case .stateYear: "calendar"
        }
    }

    var sortComparator: (PlayerCatalogEntry, PlayerCatalogEntry) -> Bool {
        switch self {
        case .name:
            return { lhs, rhs in
                lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName) == .orderedAscending
            }
        case .level:
            return { lhs, rhs in
                if lhs.levelSortRank != rhs.levelSortRank {
                    return lhs.levelSortRank < rhs.levelSortRank
                }
                if lhs.isMinorLeaguer != rhs.isMinorLeaguer {
                    return lhs.isMinorLeaguer == false
                }
                return lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName) == .orderedAscending
            }
        case .stateYear:
            return { lhs, rhs in
                if lhs.latestStateSeason != rhs.latestStateSeason {
                    return lhs.latestStateSeason > rhs.latestStateSeason
                }
                return lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName) == .orderedAscending
            }
        }
    }
}
