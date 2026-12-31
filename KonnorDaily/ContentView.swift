import SwiftUI
import UIKit

struct ContentView: View {
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("appearanceMode", store: SharedAppGroup.defaults) private var appearanceMode = AppearanceMode.system.rawValue
    @AppStorage("selectedPlayerID", store: SharedAppGroup.defaults) private var selectedPlayerID = PlayerCatalog.fallback.id
    @State private var viewModel = DashboardViewModel()
    @State private var homeViewModel = HomeViewModel()
    @State private var selectedTab = AppTab.home
    @State private var isShowingPlayerDetail = false
    @State private var router = IntentRouter.shared

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeScreen(
                viewModel: homeViewModel,
                onSelectPlayer: navigateToPlayer,
                onOpenTrivia: { selectTab(.trivia) },
                onOpenTonightMap: {
                    IntentRouter.shared.requestTonightMap()
                }
            )
            .tint(Color.msMaroonAccent)
            .toolbar(.hidden, for: .tabBar)
            .tag(AppTab.home)

            TonightScreen(
                viewModel: homeViewModel,
                onSelectPlayer: navigateToPlayer
            )
            .tint(Color.msMaroonAccent)
            .toolbar(.hidden, for: .tabBar)
            .tag(AppTab.tonight)

            Group {
                if isShowingPlayerDetail {
                    PlayerScreen(viewModel: viewModel) {
                        isShowingPlayerDetail = false
                    }
                } else {
                    BrowseScreen(
                        dashboards: homeViewModel.summary?.comparisonOptions ?? [],
                        onSelectPlayer: navigateToPlayer
                    )
                }
            }
            .tint(Color.msMaroonAccent)
            .toolbar(.hidden, for: .tabBar)
            .tag(AppTab.browse)

            CowbellScreen()
                .tint(Color.msMaroonAccent)
                .toolbar(.hidden, for: .tabBar)
                .tag(AppTab.cowbell)

            TriviaScreen()
                .tint(Color.msMaroonAccent)
                .toolbar(.hidden, for: .tabBar)
                .tag(AppTab.trivia)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            SleekTabBar(
                selectedTab: $selectedTab,
                isDark: tabDarkMode,
                onReselect: { tab in
                    if tab == .browse {
                        isShowingPlayerDetail = false
                    }
                }
            )
        }
        .tint(Color.appSelectedTab)
        .preferredColorScheme(AppearanceMode(rawValue: appearanceMode)?.colorScheme)
        .onChange(of: router.pendingTab) { _, _ in applyIntentRequest() }
        .onChange(of: router.pendingPlayerID) { _, _ in applyIntentRequest() }
        .task { applyIntentRequest() }
    }

    private var tabDarkMode: Bool {
        switch AppearanceMode(rawValue: appearanceMode) ?? .system {
        case .dark: true
        case .light: false
        case .system: colorScheme == .dark
        }
    }

    private func selectTab(_ tab: AppTab) {
        selectedTab = tab
    }

    private func navigateToPlayer(_ player: PlayerCatalogEntry) {
        selectedPlayerID = player.id
        selectedTab = .browse
        isShowingPlayerDetail = true
    }

    private func applyIntentRequest() {
        let request = router.consume()
        if let playerID = request.playerID {
            selectedPlayerID = playerID
            selectedTab = .browse
            isShowingPlayerDetail = true
        }
        if let tab = request.tab {
            if tab == .player {
                selectedTab = .browse
                isShowingPlayerDetail = true
            } else {
                selectedTab = tab
            }
        }
        // Tonight map flag is consumed by TonightScreen; re-set if we consumed it here
        // only when routing from Siri/deep link through the same path.
        if request.openTonightMap {
            IntentRouter.shared.pendingTonightMap = true
        }
    }
}

private struct SleekTabBarItem: Identifiable {
    let tab: AppTab
    let title: String
    let filledIcon: String
    let outlinedIcon: String

    var id: AppTab { tab }

    static let all: [SleekTabBarItem] = [
        .init(tab: .home, title: "Home", filledIcon: "house.fill", outlinedIcon: "house"),
        .init(tab: .tonight, title: "Tonight", filledIcon: "sportscourt.fill", outlinedIcon: "sportscourt"),
        .init(tab: .browse, title: "Players", filledIcon: "person.3.fill", outlinedIcon: "person.3"),
        .init(tab: .cowbell, title: "Cowbell", filledIcon: "bell.fill", outlinedIcon: "bell"),
        .init(tab: .trivia, title: "Trivia", filledIcon: "questionmark.bubble.fill", outlinedIcon: "questionmark.bubble")
    ]
}

private struct SleekTabBar: View {
    @Binding var selectedTab: AppTab
    let isDark: Bool
    var onReselect: (AppTab) -> Void = { _ in }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var highlightNamespace

    private var unselectedColor: Color {
        isDark ? Color(uiColor: DarkAccentPalette.color(0xA1A1A6)) : Color(.secondaryLabel)
    }

    var body: some View {
        HStack(spacing: 4) {
            ForEach(SleekTabBarItem.all) { item in
                let isSelected = selectedTab == item.tab
                Button {
                    if selectedTab == item.tab {
                        onReselect(item.tab)
                        return
                    }
                    UISelectionFeedbackGenerator().selectionChanged()
                    if reduceMotion {
                        selectedTab = item.tab
                    } else {
                        withAnimation(.spring(response: 0.36, dampingFraction: 0.76)) {
                            selectedTab = item.tab
                        }
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: isSelected ? item.filledIcon : item.outlinedIcon)
                            .font(.system(size: 17, weight: isSelected ? .semibold : .regular))
                            .symbolRenderingMode(.monochrome)
                        Text(item.title)
                            .font(.system(size: 10, weight: isSelected ? .bold : .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .foregroundStyle(isSelected ? Color.white : unselectedColor)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 4)
                    .background {
                        if isSelected {
                            Capsule(style: .continuous)
                                .fill(Color.msMaroon)
                                .shadow(
                                    color: Color.msMaroon.opacity(isDark ? 0.45 : 0.28),
                                    radius: 8,
                                    x: 0,
                                    y: 3
                                )
                                .matchedGeometryEffect(id: "selectedTabCapsule", in: highlightNamespace)
                        }
                    }
                    .contentShape(Capsule(style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
        .padding(6)
        .background {
            Capsule(style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    Capsule(style: .continuous)
                        .fill(isDark ? Color(white: 0.11).opacity(0.72) : Color.white.opacity(0.78))
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(
                            isDark ? Color.white.opacity(0.12) : Color.black.opacity(0.06),
                            lineWidth: isDark ? 0.75 : 0.5
                        )
                )
                .shadow(
                    color: isDark ? Color.black.opacity(0.45) : Color.black.opacity(0.10),
                    radius: isDark ? 16 : 18,
                    x: 0,
                    y: 6
                )
        }
        .frame(maxWidth: 500)
        .padding(.horizontal, 14)
        .padding(.top, 6)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
    }
}

enum AppTab: Hashable {
    case home, tonight, browse, player, cowbell, trivia
}

#Preview {
    ContentView()
}
