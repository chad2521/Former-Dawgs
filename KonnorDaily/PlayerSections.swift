import SwiftUI

struct StatsSection: View {
    let dashboard: PlayerDashboard

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: statsTitle, systemImage: "chart.bar.fill")

            if let stat = dashboard.seasonStat?.stat {
                if dashboard.catalogEntry.kind == .pitcher {
                    PitchingStats(stat: stat)
                } else {
                    HittingStats(stat: stat)
                }
            } else {
                Text("No current season stat line returned yet.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var statsTitle: String {
        guard dashboard.catalogEntry.isMinorLeaguer else { return "Season Stats" }
        if let sport = dashboard.seasonStat?.sport?.abbreviation {
            return "\(sport) Season Stats"
        }
        return "MiLB Season Stats"
    }
}

struct MinorLeagueBanner: View {
    let dashboard: PlayerDashboard

    var body: some View {
        Label(bannerText, systemImage: "exclamationmark.triangle.fill")
            .font(.headline)
            // Wrap instead of clipping on narrow widths (Duo outer display).
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Color.msMaroon)
            .foregroundStyle(.white)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var bannerText: String {
        let level = dashboard.catalogEntry.levelLabel
        if let team = dashboard.profile.currentTeam?.name {
            return "Minor Leagues \u{2014} \(level) (\(team))"
        }
        return "Minor Leagues \u{2014} \(level)"
    }
}

struct CareerTimelineSection: View {
    let dashboard: PlayerDashboard

    private var stops: [CareerStop] { CareerStop.timeline(for: dashboard) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Career Arc", systemImage: "map.fill")

            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(stops.enumerated()), id: \.element.id) { index, stop in
                    CareerTimelineRow(stop: stop, isLast: index == stops.count - 1)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }
}

private struct CareerTimelineRow: View {
    let stop: CareerStop
    let isLast: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                ZStack {
                    Circle()
                        .strokeBorder(stop.isCurrent ? Color.msMaroonAccent : Color.secondary.opacity(0.4), lineWidth: 2)
                        .background(Circle().fill(stop.isCurrent ? Color.msMaroonAccent : Color.clear))
                        .frame(width: 14, height: 14)
                    if stop.isPast {
                        Image(systemName: "checkmark")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.secondary)
                    }
                }
                if !isLast {
                    Rectangle()
                        .fill(stop.isPast ? Color.msMaroonAccent.opacity(0.4) : Color.secondary.opacity(0.2))
                        .frame(width: 2)
                        .frame(maxHeight: .infinity)
                }
            }
            .frame(width: 18)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(stop.title)
                        .font(.subheadline)
                        .fontWeight(stop.isCurrent ? .bold : .semibold)
                        .foregroundStyle(stop.isCurrent ? Color.msMaroonText : .primary)
                    if stop.isCurrent {
                        Text("NOW")
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.msMaroon)
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
                    }
                }
                if let subtitle = stop.subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.bottom, isLast ? 0 : 14)
            .padding(.top, 1)

            Spacer(minLength: 0)
        }
    }
}

private struct CareerStop: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String?
    let isCurrent: Bool
    let isPast: Bool

    static func timeline(for dashboard: PlayerDashboard) -> [CareerStop] {
        let currentRank = dashboard.catalogEntry.levelSortRank
        let teamName = dashboard.profile.currentTeam?.name

        let path: [(label: String, rank: Int)] = [
            ("Mississippi State", -1),
            ("Rookie Ball", 5),
            ("Single-A", 4),
            ("High-A", 3),
            ("Double-A", 2),
            ("Triple-A", 1),
            ("Major Leagues", 0)
        ]

        return path.map { entry in
            let isCurrent: Bool
            let isPast: Bool
            let subtitle: String?

            if entry.rank == -1 {
                isCurrent = false
                isPast = true
                subtitle = "State \(dashboard.catalogEntry.msuYears)"
            } else {
                isCurrent = entry.rank == currentRank
                isPast = entry.rank > currentRank
                subtitle = isCurrent ? teamName : nil
            }

            return CareerStop(title: entry.label, subtitle: subtitle, isCurrent: isCurrent, isPast: isPast)
        }
    }
}

struct HittingStats: View {
    let stat: BaseballStat

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 10)], spacing: 10) {
                StatTile(label: "AVG", value: stat.avg ?? "-")
                StatTile(label: "OPS", value: stat.ops ?? "-")
                StatTile(label: "HR", value: stat.homeRuns.display)
                StatTile(label: "RBI", value: stat.rbi.display)
                StatTile(label: "SB", value: stat.stolenBases.display)
                StatTile(label: "H", value: stat.hits.display)
            }

            Text("\(stat.gamesPlayed.display) G, \(stat.atBats.display) AB, \(stat.runs.display) R, \(stat.doubles.display) 2B, \(stat.triples.display) 3B")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

struct PitchingStats: View {
    let stat: BaseballStat

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 10)], spacing: 10) {
                StatTile(label: "ERA", value: stat.era ?? "-")
                StatTile(label: "WHIP", value: stat.whip ?? "-")
                StatTile(label: "IP", value: stat.inningsPitched ?? "-")
                StatTile(label: "K", value: stat.strikeOuts.display)
                StatTile(label: "W-L", value: "\(stat.wins.display)-\(stat.losses.display)")
                StatTile(label: "SV", value: stat.saves.display)
            }

            Text("\(stat.gamesPlayed.display) G, \(stat.gamesStarted.display) GS, \(stat.baseOnBalls.display) BB")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

struct RecentGameLogsSection: View {
    let dashboard: PlayerDashboard

    private var gameLogs: [GameLogEntry] {
        dashboard.gameLogs
    }

    private var insights: [String] {
        gameLogInsights(for: dashboard)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Recent Game Logs", systemImage: "list.bullet.rectangle.portrait.fill")

            if gameLogs.isEmpty {
                Text("No recent game logs available yet.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                if !insights.isEmpty {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
                        ForEach(insights, id: \.self) { insight in
                            Text(insight)
                                .font(.caption)
                                .fontWeight(.semibold)
                                .foregroundStyle(Color.appText)
                                .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
                                .padding(12)
                                .background(Color(.secondarySystemGroupedBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }
                }

                ForEach(gameLogs) { log in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(log.formattedDate)
                                .font(.subheadline)
                                .fontWeight(.semibold)
                            Spacer()
                            Text(log.opponentText)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Text(log.line)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(14)
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
        }
    }

    private func gameLogInsights(for dashboard: PlayerDashboard) -> [String] {
        let logs = dashboard.gameLogs
        guard !logs.isEmpty else { return [] }

        if dashboard.catalogEntry.kind == .pitcher {
            let recentStrikeouts = logs.prefix(5).compactMap(\.strikeOuts).reduce(0, +)
            let recentInnings = logs.prefix(5).compactMap(\.inningsPitched).reduce(0, +)
            let lastAppearance = logs.first?.formattedDate ?? "Recent"
            return [
                "\(lastAppearance) appearance",
                "\(recentStrikeouts) K over last 5 logs",
                "\(formattedInnings(recentInnings)) IP tracked recently"
            ]
        }

        let recentHits = logs.prefix(5).compactMap(\.hits).reduce(0, +)
        let recentRBI = logs.prefix(5).compactMap(\.rbi).reduce(0, +)
        let hitGames = logs.prefix(5).filter { ($0.hits ?? 0) > 0 }.count
        return [
            "\(recentHits) hits over last 5 logs",
            "\(hitGames) games with a hit",
            "\(recentRBI) RBI tracked recently"
        ]
    }

    private func formattedInnings(_ value: Double) -> String {
        value == floor(value) ? String(Int(value)) : String(format: "%.1f", value)
    }
}

struct HighlightsSection: View {
    let player: PlayerCatalogEntry
    let videos: [HighlightVideo]

    /// The best validated highlight resolved from the YouTube Data API.
    @State private var resolvedVideo: HighlightVideo?
    /// Curated X (Twitter) video posts or search deep links.
    @State private var xVideos: [HighlightVideo] = []
    @State private var isResolvingVideo = false

    private var links: [(String, String, URL)] {
        let query = player.displayName.replacingOccurrences(of: " ", with: "+")
        let xSearch = XVideoService().searchURL(for: player.displayName)
        return [
            ("MLB Player Page", "Stats, video, and transactions", URL(string: "https://www.mlb.com/player/\(player.id)")!),
            ("YouTube Search", "More highlights and clips", URL(string: "https://www.youtube.com/results?search_query=\(query)+Mississippi+State+highlights")!),
            ("Videos on X", "Clips and highlights on X", xSearch)
        ]
    }

    /// Dashboard videos minus anything already shown as the top YouTube highlight
    /// or in the dedicated X rows (avoids duplicate links).
    private var remainingVideos: [HighlightVideo] {
        var seen = Set<URL>()
        if let resolvedVideo { seen.insert(resolvedVideo.url) }
        for video in xVideos { seen.insert(video.url) }
        return videos.filter { seen.insert($0.url).inserted }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Highlights & Video", systemImage: "play.rectangle.fill")

            topHighlight

            ForEach(xVideos) { video in
                Link(destination: video.url) {
                    RowLink(
                        title: video.title,
                        subtitle: [video.source, video.publishedText].filter { !$0.isEmpty }.joined(separator: " \u{2022} "),
                        systemImage: "play.circle.fill"
                    )
                }
                .buttonStyle(.plain)
            }

            if remainingVideos.isEmpty && resolvedVideo == nil && xVideos.isEmpty && !isResolvingVideo {
                Text("No recent direct highlight links found.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(remainingVideos) { video in
                    Link(destination: video.url) {
                        RowLink(
                            title: video.title,
                            subtitle: [video.source, video.publishedText].filter { !$0.isEmpty }.joined(separator: " \u{2022} "),
                            systemImage: "play.circle.fill"
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            ForEach(links, id: \.0) { title, subtitle, url in
                Link(destination: url) {
                    RowLink(title: title, subtitle: subtitle, systemImage: "arrow.up.right.square")
                }
                .buttonStyle(.plain)
            }
        }
        .task(id: player.id) {
            await resolveHighlight()
        }
    }

    /// The validated best highlight, shown above the raw video list when found.
    @ViewBuilder
    private var topHighlight: some View {
        if let video = resolvedVideo {
            Link(destination: video.url) {
                RowLink(
                    title: video.title,
                    subtitle: "Top highlight \u{2022} \(video.publishedText)",
                    systemImage: "star.fill"
                )
            }
            .buttonStyle(.plain)
        } else if isResolvingVideo {
            HStack(spacing: 6) {
                ProgressView()
                    .controlSize(.small)
                Text("Finding best highlight\u{2026}")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// Queries YouTube for the best playable highlight and X for video posts /
    /// curated search links for this player.
    private func resolveHighlight() async {
        resolvedVideo = nil
        xVideos = []
        isResolvingVideo = true
        defer { isResolvingVideo = false }

        async let youtube = YouTubeHighlightService().bestHighlight(
            for: player.displayName,
            preferPitching: player.kind == .pitcher
        )
        async let x = XVideoService().videos(for: player.displayName)

        let best = await youtube
        let fromX = await x
        guard !Task.isCancelled else { return }
        resolvedVideo = best
        xVideos = fromX
    }
}

struct StoriesSection: View {
    let stories: [Story]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Recent Stories", systemImage: "newspaper.fill")

            if stories.isEmpty {
                Text("No recent stories found.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(stories) { story in
                    Link(destination: story.url) {
                        RowLink(
                            title: story.title,
                            subtitle: [story.source, story.publishedText].filter { !$0.isEmpty }.joined(separator: " \u{2022} "),
                            systemImage: "doc.text"
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}


struct BlockerMatchupSection: View {
    let dashboard: PlayerDashboard

    @State private var matchup: BlockerMatchup?
    @State private var isLoading = false

    var body: some View {
        Group {
            if let matchup {
                content(matchup)
            } else if isLoading {
                EmptyView()
            } else {
                EmptyView()
            }
        }
        .task(id: dashboard.catalogEntry.id) {
            await loadMatchup()
        }
    }

    @ViewBuilder
    private func content(_ matchup: BlockerMatchup) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(
                title: matchup.sectionTitle,
                systemImage: matchup.youreTheGuy ? "crown.fill" : "person.line.dotted.person.fill"
            )

            Text(matchup.sectionSubtitle)
                .font(.caption)
                .foregroundStyle(.secondary)

            if matchup.youreTheGuy, matchup.blockerCard == nil {
                youreTheGuyBanner(matchup)
            } else if let blocker = matchup.blockerCard {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 12) {
                        blockerCardView(matchup.dawgCard, badge: "Dawg", emphasize: matchup.youreTheGuy)
                        blockerCardView(blocker, badge: matchup.youreTheGuy ? "Depth" : "Ahead", emphasize: !matchup.youreTheGuy)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        blockerCardView(matchup.dawgCard, badge: "Dawg", emphasize: matchup.youreTheGuy)
                        blockerCardView(blocker, badge: matchup.youreTheGuy ? "Depth" : "Ahead", emphasize: !matchup.youreTheGuy)
                    }
                }

                if let rows = comparisonRows(dawg: matchup.dawgCard, blocker: blocker), !rows.isEmpty {
                    VStack(spacing: 8) {
                        ForEach(rows, id: \.label) { row in
                            HStack {
                                Text(row.dawgValue)
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Text(row.label)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 44)
                                Text(row.blockerValue)
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity, alignment: .trailing)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color(.secondarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }
                }
            }
        }
    }

    private func youreTheGuyBanner(_ matchup: BlockerMatchup) -> some View {
        HStack(spacing: 12) {
            PlayerHeadshotImage(
                url: matchup.dawgCard.headshotURL,
                initials: matchup.dawgCard.initials,
                accessibilityLabel: "\(matchup.dawgCard.fullName) headshot",
                size: 56
            )
            VStack(alignment: .leading, spacing: 4) {
                Text(matchup.dawgCard.fullName)
                    .font(.headline)
                Text("No one ahead at \(matchup.positionLabel) on the \(matchup.franchiseName) active roster.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.msMaroon.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func blockerCardView(_ card: BlockerPlayerCard, badge: String, emphasize: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                PlayerHeadshotImage(
                    url: card.headshotURL,
                    initials: card.initials,
                    accessibilityLabel: "\(card.fullName) headshot",
                    size: 48
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text(badge.uppercased())
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(emphasize ? Color.msMaroonText : .secondary)
                    Text(card.fullName)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                    Text("\(card.positionAbbreviation) · \(card.levelLabel)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(card.teamName)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(emphasize ? Color.msMaroon.opacity(0.55) : Color.clear, lineWidth: 1.5)
        )
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private struct ComparisonRow {
        let label: String
        let dawgValue: String
        let blockerValue: String
    }

    private func comparisonRows(dawg: BlockerPlayerCard, blocker: BlockerPlayerCard) -> [ComparisonRow]? {
        let isPitcher = dawg.isPitcher || blocker.isPitcher
        let d = dawg.seasonStat
        let b = blocker.seasonStat
        guard d != nil || b != nil else { return nil }

        if isPitcher {
            return [
                .init(label: "ERA", dawgValue: d?.era ?? "—", blockerValue: b?.era ?? "—"),
                .init(label: "WHIP", dawgValue: d?.whip ?? "—", blockerValue: b?.whip ?? "—"),
                .init(label: "IP", dawgValue: d?.inningsPitched ?? "—", blockerValue: b?.inningsPitched ?? "—"),
                .init(label: "K", dawgValue: (d?.strikeOuts).display, blockerValue: (b?.strikeOuts).display)
            ]
        }
        return [
            .init(label: "AVG", dawgValue: d?.avg ?? "—", blockerValue: b?.avg ?? "—"),
            .init(label: "OPS", dawgValue: d?.ops ?? "—", blockerValue: b?.ops ?? "—"),
            .init(label: "HR", dawgValue: (d?.homeRuns).display, blockerValue: (b?.homeRuns).display),
            .init(label: "RBI", dawgValue: (d?.rbi).display, blockerValue: (b?.rbi).display)
        ]
    }

    private func loadMatchup() async {
        isLoading = true
        defer { isLoading = false }
        matchup = await BlockerMatchupService().matchup(for: dashboard)
    }
}
