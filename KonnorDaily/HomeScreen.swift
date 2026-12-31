import SwiftUI

struct HomeScreen: View {
    var viewModel: HomeViewModel
    @AppStorage("appearanceMode", store: SharedAppGroup.defaults) private var appearanceMode = AppearanceMode.system.rawValue
    @AppStorage("favoritePlayerIDs", store: SharedAppGroup.defaults) private var favoritePlayerIDsStorage = ""
    @State private var isShowingPlayerSelector = false
    @State private var comparePlayerAID = PlayerCatalog.fallback.id
    @State private var comparePlayerBID = PlayerCatalog.players.dropFirst().first?.id ?? PlayerCatalog.fallback.id
    let onSelectPlayer: (PlayerCatalogEntry) -> Void
    let onOpenTrivia: () -> Void
    var onOpenTonightMap: () -> Void = {}

    private var favoritePlayerIDs: Set<Int> {
        FavoritePlayerStore.ids(from: favoritePlayerIDsStorage)
    }

    private var liveCount: Int {
        viewModel.summary?.tonightScoreboard.filter { $0.todayGame?.state == .live }.count ?? 0
    }

    private var activeTodayCount: Int {
        viewModel.summary?.todaysActivePlayers.count
            ?? viewModel.summary?.tonightScoreboard.count
            ?? 0
    }

    var body: some View {
        GeometryReader { geometry in
            let isWide = geometry.size.width >= AdaptiveLayout.wideMinWidth
            let usesMultiColumn = geometry.size.width >= AdaptiveLayout.multiColumnMinWidth

            NavigationStack {
                ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            // Static maroon header (replaces the Dudy Noble satellite flyover)
                            StadiumFlyoverHero(
                                tonightLiveCount: liveCount,
                                activeTodayCount: activeTodayCount
                            )

                            VStack(alignment: .leading, spacing: 26) {
                                if viewModel.isShowingCachedData, viewModel.summary != nil {
                                    Label("Offline — showing saved data", systemImage: "wifi.slash")
                                        .font(.footnote.weight(.medium))
                                        .foregroundStyle(.secondary)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(14)
                                        .sleekCard(cornerRadius: 18)
                                }

                                if isShowingPlayerSelector {
                                PlayerSelectorDropdown(
                                    selectedPlayer: nil,
                                    favoritePlayerIDs: favoritePlayerIDs,
                                    onSelectPlayer: { player in
                                        isShowingPlayerSelector = false
                                        onSelectPlayer(player)
                                    },
                                    onToggleFavorite: { id in
                                        FavoritePlayerStore.toggle(id, in: &favoritePlayerIDsStorage)
                                        CloudSyncStore.syncToCloud()
                                    },
                                    isExpanded: $isShowingPlayerSelector
                                )
                                }

                                if viewModel.isLoading, viewModel.summary == nil {
                                    LoadingView()
                                } else if let summary = viewModel.summary {
                                    YourDawgsTodaySection(
                                        scoreboard: summary.tonightScoreboard,
                                        favoritePlayerIDs: favoritePlayerIDs,
                                        onSelectPlayer: onSelectPlayer,
                                        onPickFavorites: { isShowingPlayerSelector.toggle() }
                                    )
                                }

                                if let summary = viewModel.summary {
                                    homeContent(summary: summary, usesMultiColumn: usesMultiColumn)
                                } else if !viewModel.isLoading {
                                    EmptyStateView(playerName: "Former Dawgs")
                                }

                                if let error = viewModel.errorMessage {
                                    ErrorRetryView(message: error) {
                                        Task { await viewModel.refresh() }
                                    }
                                }
                            }
                            .frame(maxWidth: isWide ? AdaptiveLayout.maxContentWidth : .infinity)
                            .padding(20)
                            .frame(maxWidth: .infinity)
                            .background(Color(.systemGroupedBackground))
                        }
                    }
                    .background(Color(.systemGroupedBackground))
                    .navigationBarTitleDisplayMode(.inline)
                    .refreshable { await viewModel.refresh(forceRefresh: true) }
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            appearanceModeMenu
                        }
                        ToolbarItem(placement: .topBarTrailing) {
                            Button {
                                Task { await viewModel.refresh() }
                            } label: {
                                Image(systemName: "arrow.clockwise")
                                    .foregroundStyle(Color.msMaroonText)
                            }
                            .disabled(viewModel.isLoading)
                        }
                    }
            }
        }
        .task {
            if viewModel.summary == nil {
                await viewModel.refresh()
            }
        }
        .animation(.easeInOut(duration: 0.3), value: viewModel.summary != nil)
    }

    @ViewBuilder
    private func homeContent(summary: FormerDawgsHomeSummary, usesMultiColumn: Bool) -> some View {
        if SpringTrainingService.isSpringWindow() {
            SpringTrainingHomeCard(onSelectPlayer: onSelectPlayer)
        }

        dailyTriviaButton

        if usesMultiColumn {
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 18, alignment: .top),
                    GridItem(.flexible(), spacing: 18, alignment: .top)
                ],
                alignment: .leading,
                spacing: 18
            ) {
                HomePlayerCard(title: "Hottest Hitter", systemImage: "flame.fill", dashboard: summary.hottestHitter, action: onSelectPlayer)
                HomePlayerCard(title: "Hottest Pitcher", systemImage: "flame.circle.fill", dashboard: summary.hottestPitcher, action: onSelectPlayer)
                HomeStoryCard(title: "Latest Promotion", systemImage: "arrow.up.circle.fill", highlight: summary.latestPromotion, action: onSelectPlayer)
                HomeStoryCard(title: "Latest Headline", systemImage: "newspaper.fill", highlight: summary.latestHeadline, action: onSelectPlayer)
            }
        } else {
            HomePlayerCard(title: "Hottest Hitter", systemImage: "flame.fill", dashboard: summary.hottestHitter, action: onSelectPlayer)
            HomePlayerCard(title: "Hottest Pitcher", systemImage: "flame.circle.fill", dashboard: summary.hottestPitcher, action: onSelectPlayer)
            HomeStoryCard(title: "Latest Promotion", systemImage: "arrow.up.circle.fill", highlight: summary.latestPromotion, action: onSelectPlayer)
            HomeStoryCard(title: "Latest Headline", systemImage: "newspaper.fill", highlight: summary.latestHeadline, action: onSelectPlayer)
        }

        let recentDraftees = DynamicDrafteeStore.recentDraftees()
        if !recentDraftees.isEmpty {
            FreshDrafteesSection(draftees: recentDraftees, action: onSelectPlayer)
        }

        TodaysDawgsSection(
            summary: summary.todaySummary,
            activePlayers: summary.todaysActivePlayers,
            action: onSelectPlayer
        )
        WeeklyLeadersSection(title: "Weekly Hitter Leaders", entries: summary.weeklyHitterLeaders, action: onSelectPlayer)
        WeeklyLeadersSection(title: "Weekly Pitcher Leaders", entries: summary.weeklyPitcherLeaders, action: onSelectPlayer)
        TransactionTimelineSection(highlights: summary.transactionTimeline, action: onSelectPlayer)

        if !summary.favoritesWatchlist.isEmpty {
            FavoritesWatchlistSection(dashboards: summary.favoritesWatchlist, action: onSelectPlayer)
        }

        ComparePlayersSection(
            comparePlayerAID: $comparePlayerAID,
            comparePlayerBID: $comparePlayerBID,
            dashboards: summary.comparisonOptions
        )

        // Always-available entry (also lets the tracker be tested off-season).
        if !SpringTrainingService.isSpringWindow() {
            SpringTrainingHomeCard(onSelectPlayer: onSelectPlayer)
        }
    }

    private var dailyTriviaButton: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Trivia", systemImage: "questionmark.bubble.fill")
                .font(.headline)

            Button { onOpenTrivia() } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Bulldog Daily Trivia")
                            .font(.headline)
                            .foregroundStyle(.primary)
                        Text("A fresh multiple-choice question for Mississippi State baseball fans")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right.circle.fill")
                        .foregroundStyle(Color.appText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .sleekCard(cornerRadius: 21)
            }
            .buttonStyle(.plain)
        }
    }

    private var appearanceModeMenu: some View {
        Menu {
            Picker("Appearance", selection: $appearanceMode) {
                ForEach(AppearanceMode.allCases) { mode in
                    Text(mode.title).tag(mode.rawValue)
                }
            }
        } label: {
            let mode = AppearanceMode(rawValue: appearanceMode) ?? .system
            Image(systemName: mode.iconName)
                .foregroundStyle(Color.msMaroonText)
        }
    }
}
