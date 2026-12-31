import SwiftUI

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
                onOpenTrivia: { selectedTab = .trivia },
                onOpenTonightMap: {
                    IntentRouter.shared.requestTonightMap()
                }
            )
            .tint(Color.msMaroonAccent)
            .tabItem { AdaptiveTabLabel(title: "Home", filled: "house.fill", outlined: "house", isDark: tabDarkMode, isSelected: selectedTab == .home) }
            .tag(AppTab.home)

            TonightScreen(
                viewModel: homeViewModel,
                onSelectPlayer: navigateToPlayer
            )
            .tint(Color.msMaroonAccent)
            .tabItem { AdaptiveTabLabel(title: "Tonight", filled: "sportscourt.fill", outlined: "sportscourt", isDark: tabDarkMode, isSelected: selectedTab == .tonight) }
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
                .tabItem { AdaptiveTabLabel(title: "Players", filled: "person.3.fill", outlined: "person.3", isDark: tabDarkMode, isSelected: selectedTab == .browse) }
                .tag(AppTab.browse)

            CowbellScreen()
                .tint(Color.msMaroonAccent)
                .tabItem { AdaptiveTabLabel(title: "Cowbell", filled: "bell.fill", outlined: "bell", isDark: tabDarkMode, isSelected: selectedTab == .cowbell) }
                .tag(AppTab.cowbell)

            TriviaScreen()
                .tint(Color.msMaroonAccent)
                .tabItem { AdaptiveTabLabel(title: "Trivia", filled: "questionmark.bubble.fill", outlined: "questionmark.bubble", isDark: tabDarkMode, isSelected: selectedTab == .trivia) }
                .tag(AppTab.trivia)
        }
        .tint(Color.appSelectedTab)
        .background(TabBarContrast(mode: AppearanceMode(rawValue: appearanceMode) ?? .system))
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

// Newer iOS versions draw unselected tabs nearly white in dark mode.
// Make the selected tab bold white on maroon and the other tabs a readable gray.
private struct TabBarContrast: UIViewRepresentable {
    let mode: AppearanceMode

    func makeUIView(context: Context) -> BridgeView {
        let view = BridgeView()
        view.isUserInteractionEnabled = false
        view.isHidden = true
        return view
    }

    func updateUIView(_ uiView: BridgeView, context: Context) {
        uiView.mode = mode
        uiView.scheduleUpdate()
    }

    final class BridgeView: UIView {
        var mode: AppearanceMode = .system
        private weak var styledBar: UITabBar?
        private var originalStandard: UITabBarAppearance?
        private var originalScrollEdge: UITabBarAppearance?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            registerForTraitChangesIfNeeded()
            scheduleUpdate()
        }

        private func registerForTraitChangesIfNeeded() {
            guard !registered else { return }
            registered = true
            registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: BridgeView, _: UITraitCollection) in
                view.scheduleUpdate()
            }
        }
        private var registered = false

        func scheduleUpdate() {
            DispatchQueue.main.async { [weak self] in self?.apply() }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in self?.apply() }
        }

        private func findBar(in controller: UIViewController?) -> UITabBar? {
            guard let controller else { return nil }
            if let tabs = controller as? UITabBarController { return tabs.tabBar }
            for child in controller.children {
                if let bar = findBar(in: child) { return bar }
            }
            return nil
        }

        private func apply() {
            guard let window, let bar = findBar(in: window.rootViewController) else { return }
            if styledBar !== bar {
                styledBar = bar
                originalStandard = nil
                originalScrollEdge = nil
            }
            let dark: Bool
            switch mode {
            case .dark: dark = true
            case .light: dark = false
            case .system: dark = window.traitCollection.userInterfaceStyle == .dark
            }

            if dark {
                if originalStandard == nil {
                    originalStandard = bar.standardAppearance
                    originalScrollEdge = bar.scrollEdgeAppearance
                }
                if let originalStandard {
                    bar.standardAppearance = darkAppearance(from: originalStandard)
                }
                if let originalScrollEdge {
                    bar.scrollEdgeAppearance = darkAppearance(from: originalScrollEdge)
                }
                bar.tintColor = .white
                bar.unselectedItemTintColor = DarkAccentPalette.color(0xA1A1A6)
                recolorLabels(in: bar)
            } else if let originalStandard {
                bar.standardAppearance = originalStandard
                bar.scrollEdgeAppearance = originalScrollEdge
                bar.tintColor = UIColor(red: 0.44, green: 0.04, blue: 0.12, alpha: 1)
                bar.unselectedItemTintColor = nil
                self.originalStandard = nil
                self.originalScrollEdge = nil
            }
        }

        private func recolorLabels(in bar: UITabBar) {
            let selectedTitle = bar.selectedItem?.title
            var changed = 0

            func visit(_ view: UIView) {
                if let label = view as? UILabel, let text = label.text,
                   ["Home", "Tonight", "Players", "Cowbell", "Trivia"].contains(text) {
                    changed += 1
                    label.textColor = text == selectedTitle ? .white : DarkAccentPalette.color(0xA1A1A6)
                    label.font = .systemFont(ofSize: 10, weight: text == selectedTitle ? .bold : .regular)
                }
                for child in view.subviews { visit(child) }
            }

            visit(bar)
        }

        private func darkAppearance(from base: UITabBarAppearance) -> UITabBarAppearance {
            let appearance = base.copy()
            let unselected = DarkAccentPalette.color(0xA1A1A6)
            for item in [
                appearance.stackedLayoutAppearance,
                appearance.inlineLayoutAppearance,
                appearance.compactInlineLayoutAppearance
            ] {
                item.selected.iconColor = .white
                item.selected.titleTextAttributes[.foregroundColor] = UIColor.white
                item.selected.titleTextAttributes[.font] = UIFont.systemFont(ofSize: 10, weight: .bold)
                item.normal.iconColor = unselected
                item.normal.titleTextAttributes[.foregroundColor] = unselected
            }
            appearance.selectionIndicatorTintColor = UIColor(red: 0.44, green: 0.04, blue: 0.12, alpha: 1)
            return appearance
        }
    }
}

private struct AdaptiveTabLabel: View {
    let title: String
    let filled: String
    let outlined: String
    let isDark: Bool
    let isSelected: Bool

    var body: some View {
        if isDark, let icon = renderedIcon {
            Label {
                Text(title)
            } icon: {
                Image(uiImage: icon).renderingMode(.original)
            }
        } else {
            Label(title, systemImage: filled)
        }
    }

    private var renderedIcon: UIImage? {
        let configuration = UIImage.SymbolConfiguration(pointSize: 21, weight: isSelected ? .semibold : .regular)
        let color = isSelected ? UIColor.white : DarkAccentPalette.color(0xA1A1A6)
        guard let symbol = UIImage(systemName: isSelected ? filled : outlined, withConfiguration: configuration) else {
            return nil
        }
        let canvas = CGSize(width: 44, height: 30)
        return UIGraphicsImageRenderer(size: canvas).image { _ in
            if isSelected {
                UIColor(red: 0.44, green: 0.04, blue: 0.12, alpha: 1).setFill()
                UIBezierPath(roundedRect: CGRect(origin: .zero, size: canvas), cornerRadius: 15).fill()
            }
            let image = symbol.withTintColor(color, renderingMode: .alwaysOriginal)
            let size = image.size
            let scale = min(1, 25 / max(size.height, 1), 34 / max(size.width, 1))
            let drawn = CGSize(width: size.width * scale, height: size.height * scale)
            image.draw(in: CGRect(
                x: (canvas.width - drawn.width) / 2,
                y: (canvas.height - drawn.height) / 2,
                width: drawn.width,
                height: drawn.height
            ))
        }.withRenderingMode(.alwaysOriginal)
    }
}

enum AppTab {
    case home, tonight, browse, player, cowbell, trivia
}

#Preview {
    ContentView()
}
