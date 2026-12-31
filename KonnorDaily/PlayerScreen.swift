import SwiftUI

struct PlayerScreen: View {
    var viewModel: DashboardViewModel
    var onClose: (() -> Void)?

    @AppStorage("selectedPlayerID", store: SharedAppGroup.defaults) private var selectedPlayerID = PlayerCatalog.fallback.id
    @AppStorage("favoritePlayerIDs", store: SharedAppGroup.defaults) private var favoritePlayerIDsStorage = ""
    @State private var isShowingPlayerSelector = false

    private var selectedPlayer: PlayerCatalogEntry {
        PlayerCatalog.player(for: selectedPlayerID)
    }

    private var favoritePlayerIDs: Set<Int> {
        FavoritePlayerStore.ids(from: favoritePlayerIDsStorage)
    }

    private var favoritePlayers: [PlayerCatalogEntry] {
        PlayerCatalog.players.filter { favoritePlayerIDs.contains($0.id) }
    }

    var body: some View {
        GeometryReader { geometry in
            let isLandscape = geometry.size.width > geometry.size.height
            let isWide = geometry.size.width >= AdaptiveLayout.wideMinWidth
            // Unfolded / dual-screen iPhones are nearly square, so treat any
            // roomy portrait-ish width as "wide portrait" for the side-by-side header.
            let isWidePortrait = !isLandscape && geometry.size.width >= AdaptiveLayout.multiColumnMinWidth
            let usesMultiColumn = geometry.size.width >= AdaptiveLayout.multiColumnMinWidth

            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: isLandscape ? 18 : 22) {
                        topSection(isLandscape: isLandscape, isWidePortrait: isWidePortrait)
                        dashboardContent(usesMultiColumn: usesMultiColumn)
                    }
                    .frame(maxWidth: isWide ? AdaptiveLayout.maxContentWidth : .infinity)
                    .frame(minHeight: geometry.size.height, alignment: .top)
                    .padding(isWidePortrait ? 24 : (isLandscape ? 16 : 20))
                    .frame(maxWidth: .infinity)
                }
                .background(Color(.systemGroupedBackground))
                .navigationTitle("Former Dawgs")
                .refreshable {
                    await viewModel.refresh(player: selectedPlayer, forceRefresh: true)
                }
                .toolbar {
                    if let onClose {
                        ToolbarItem(placement: .topBarLeading) {
                            Button(action: onClose) {
                                Label("Players", systemImage: "chevron.left")
                            }
                        }
                    }
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        FavoriteStarButton(
                            isFavorite: favoritePlayerIDs.contains(selectedPlayer.id),
                            accessibilityLabel: favoritePlayerIDs.contains(selectedPlayer.id) ? "Remove \(selectedPlayer.displayName) from favorites" : "Add \(selectedPlayer.displayName) to favorites",
                            size: 18
                        ) {
                            FavoritePlayerStore.toggle(selectedPlayer.id, in: &favoritePlayerIDsStorage)
                            CloudSyncStore.syncToCloud()
                        }
                        Button {
                            Task { await viewModel.refresh(player: selectedPlayer) }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                        }
                        .disabled(viewModel.isLoading)
                    }
                }
            }
        }
        .task(id: selectedPlayerID) {
            if viewModel.dashboard?.catalogEntry.id != selectedPlayerID {
                await viewModel.refresh(player: selectedPlayer)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: viewModel.dashboard?.catalogEntry.id)
    }

    @ViewBuilder
    private func topSection(isLandscape: Bool, isWidePortrait: Bool) -> some View {
        if isLandscape || isWidePortrait {
            HStack(alignment: .top, spacing: 18) {
                VStack(alignment: .leading, spacing: 18) {
                    BrandHeader(isLandscape: true, isWidePortrait: isWidePortrait)
                    playerSelector
                }
                .frame(maxWidth: isWidePortrait ? 340 : 320)

                playerHeader(isLandscape: true, isWidePortrait: isWidePortrait)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            VStack(alignment: .leading, spacing: 22) {
                BrandHeader(isLandscape: false, isWidePortrait: false)
                playerSelector
                playerHeader(isLandscape: false, isWidePortrait: false)
            }
        }
    }

    private var playerSelector: some View {
        PlayerSelectorDropdown(
            selectedPlayer: selectedPlayer,
            favoritePlayerIDs: favoritePlayerIDs,
            onSelectPlayer: selectPlayer,
            onToggleFavorite: { id in
                FavoritePlayerStore.toggle(id, in: &favoritePlayerIDsStorage)
                CloudSyncStore.syncToCloud()
            },
            isExpanded: $isShowingPlayerSelector
        )
    }

    @ViewBuilder
    private func dashboardContent(usesMultiColumn: Bool) -> some View {
        if let dashboard = viewModel.dashboard {
            if let todayGame = dashboard.todayGame {
                TodayGameBanner(
                    game: todayGame,
                    isTracking: DawgLiveActivityManager.shared.activeActivity(for: dashboard.catalogEntry.id) != nil,
                    onTrack: { DawgLiveActivityManager.shared.startOrUpdate(for: dashboard) }
                )
            }

            if dashboard.catalogEntry.isMinorLeaguer {
                MinorLeagueBanner(dashboard: dashboard)
            }

            if !favoritePlayers.isEmpty {
                FavoritesStrip(players: favoritePlayers, selectedPlayerID: $selectedPlayerID, activeTodayIDs: PlayerRuntimeStore.playersWithGameToday())
            }

            if usesMultiColumn {
                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 18, alignment: .top),
                        GridItem(.flexible(), spacing: 18, alignment: .top)
                    ],
                    alignment: .leading,
                    spacing: 18
                ) {
                    StatsSection(dashboard: dashboard)
                    BlockerMatchupSection(dashboard: dashboard)
                    SpringTrainingPlayerSection(dashboard: dashboard)
                    CareerTimelineSection(dashboard: dashboard)
                    RecentGameLogsSection(dashboard: dashboard)
                    HighlightsSection(player: dashboard.catalogEntry, videos: dashboard.videos)
                    StoriesSection(stories: dashboard.stories)
                }
            } else {
                StatsSection(dashboard: dashboard)
                BlockerMatchupSection(dashboard: dashboard)
                SpringTrainingPlayerSection(dashboard: dashboard)
                CareerTimelineSection(dashboard: dashboard)
                RecentGameLogsSection(dashboard: dashboard)
                HighlightsSection(player: dashboard.catalogEntry, videos: dashboard.videos)
                StoriesSection(stories: dashboard.stories)
            }
        } else if viewModel.isLoading {
            if !favoritePlayers.isEmpty {
                FavoritesStrip(players: favoritePlayers, selectedPlayerID: $selectedPlayerID, activeTodayIDs: PlayerRuntimeStore.playersWithGameToday())
            }
            LoadingView()
        } else {
            if !favoritePlayers.isEmpty {
                FavoritesStrip(players: favoritePlayers, selectedPlayerID: $selectedPlayerID, activeTodayIDs: PlayerRuntimeStore.playersWithGameToday())
            }
            EmptyStateView(playerName: selectedPlayer.displayName)
        }

        if let error = viewModel.errorMessage {
            ErrorRetryView(message: error) {
                Task { await viewModel.refresh(player: selectedPlayer) }
            }
        }
    }

    private func playerHeader(isLandscape: Bool, isWidePortrait: Bool) -> some View {
        let headshotSize: CGFloat = isWidePortrait ? 96 : (isLandscape ? 84 : 92)

        let nameSize: CGFloat = isWidePortrait ? 32 : (isLandscape ? 30 : 34)

        let details = VStack(alignment: .leading, spacing: 8) {
            Text(viewModel.dashboard?.name ?? selectedPlayer.displayName)
                .font(.system(size: nameSize, weight: .bold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                // Never break a name mid-word when the card gets narrow.
                .allowsTightening(true)
            Text(viewModel.dashboard?.teamLine ?? selectedPlayer.role)
                .font(.headline)
                .foregroundStyle(.white.opacity(0.82))
            Text(viewModel.dashboard?.msuLine ?? selectedPlayer.fallbackLine)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.82))

            if let lastUpdated = viewModel.lastUpdated {
                Label {
                    Text(viewModel.isShowingCachedData
                         ? "Offline · saved \(lastUpdated.formatted(date: .omitted, time: .shortened))"
                         : "Updated \(lastUpdated.formatted(date: .omitted, time: .shortened))")
                } icon: {
                    Image(systemName: viewModel.isShowingCachedData ? "wifi.slash" : "checkmark.circle")
                }
                .font(.caption)
                .foregroundStyle(.white.opacity(0.72))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .layoutPriority(1)

        let headshot = PlayerHeadshotImage(
            url: selectedPlayer.headshotURL,
            initials: selectedPlayer.initials,
            accessibilityLabel: "\(selectedPlayer.displayName) headshot",
            size: headshotSize
        )

        let logo: RemoteLogoImage? = selectedPlayer.teamLogoURL.map {
            RemoteLogoImage(
                url: $0,
                accessibilityLabel: "\(selectedPlayer.displayName) team logo",
                height: 64
            )
        }

        // On narrow widths (iPhone Duo outer display, Split View) the team logo
        // moves under the name instead of squeezing it until words break apart.
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 16) {
                headshot
                details
                if let logo { logo }
            }

            HStack(alignment: .top, spacing: 16) {
                headshot
                VStack(alignment: .leading, spacing: 12) {
                    details
                    if let logo { logo }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(isWidePortrait ? 20 : (isLandscape ? 18 : 22))
        .background(
            LinearGradient(
                colors: [Color.msMaroon, Color(red: 0.07, green: 0.07, blue: 0.08)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .foregroundStyle(.white)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
        )
        .shadow(color: Color.msMaroon.opacity(0.22), radius: 14, x: 0, y: 6)
    }

    private func selectPlayer(_ player: PlayerCatalogEntry) {
        selectedPlayerID = player.id
        isShowingPlayerSelector = false
    }
}
