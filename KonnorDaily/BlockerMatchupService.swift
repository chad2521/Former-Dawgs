import Foundation

/// Side-by-side card for the Dawg and the MLB depth-chart player ahead of them.
struct BlockerPlayerCard: Codable, Identifiable {
    var id: Int { playerID }

    let playerID: Int
    let fullName: String
    let positionAbbreviation: String
    let teamName: String
    let levelLabel: String
    let isPitcher: Bool
    let seasonStat: BaseballStat?

    var headshotURL: URL? {
        URL(string: "https://midfield.mlbstatic.com/v1/people/\(playerID)/spots/240")
    }

    var initials: String {
        let parts = fullName.split(separator: " ")
        let letters = parts.prefix(2).compactMap { $0.first }
        return String(letters).uppercased()
    }
}

/// Result of comparing a Former Dawg to the best same-position player on their MLB club.
struct BlockerMatchup: Codable, Identifiable {
    var id: Int { dawgPlayerID }

    let dawgPlayerID: Int
    let franchiseOrgID: Int
    let franchiseName: String
    let positionLabel: String
    /// True when this Dawg is the top (or only) MLB option at the position.
    let youreTheGuy: Bool
    let dawgCard: BlockerPlayerCard
    /// The player ahead on the depth chart; nil when `youreTheGuy` and no backup was found.
    let blockerCard: BlockerPlayerCard?

    var sectionTitle: String {
        youreTheGuy ? "You're the Guy" : "Blocker Matchup"
    }

    var sectionSubtitle: String {
        if youreTheGuy {
            if let blockerCard {
                return "Top at \(positionLabel) for the \(franchiseName) — depth: \(blockerCard.fullName)"
            }
            return "You're the primary \(positionLabel) on the \(franchiseName) roster"
        }
        return "Ahead of you at \(positionLabel) · \(franchiseName)"
    }
}

/// Resolves franchise MLB roster blockers and caches light roster/matchup payloads.
struct BlockerMatchupService {
    private let rosterTTL: TimeInterval = 6 * 60 * 60
    private let matchupTTL: TimeInterval = 45 * 60

    func matchup(for dashboard: PlayerDashboard, forceRefresh: Bool = false) async -> BlockerMatchup? {
        let season = Calendar.current.component(.year, from: Date())
        let cacheKey = "blocker-matchup-\(dashboard.catalogEntry.id)-\(season)"

        if !forceRefresh,
           let cached = OfflineCache.load(BlockerMatchup.self, forKey: cacheKey),
           Date().timeIntervalSince(cached.savedAt) < matchupTTL {
            return cached.value
        }

        guard let franchiseID = dashboard.franchiseOrgID else { return nil }

        let position = resolvedPosition(for: dashboard)
        let family = matchingAbbreviations(
            for: position,
            kind: dashboard.catalogEntry.kind,
            catalogRole: dashboard.catalogEntry.role
        )

        guard let roster = await fetchRoster(teamID: franchiseID, forceRefresh: forceRefresh) else {
            return nil
        }

        let dawgOnMLB = roster.contains { $0.person.id == dashboard.catalogEntry.id }
        let others = roster.filter { entry in
            entry.person.id != dashboard.catalogEntry.id
                && family.contains(entry.position.abbreviation.uppercased())
        }

        let dawgCard = makeDawgCard(from: dashboard, position: position)
        let franchiseName = TeamLogoCatalog.franchiseName(forTeamID: franchiseID)
            ?? dashboard.profile.currentTeam?.name
            ?? "MLB club"

        if others.isEmpty {
            guard dawgOnMLB else { return nil }
            let matchup = BlockerMatchup(
                dawgPlayerID: dashboard.catalogEntry.id,
                franchiseOrgID: franchiseID,
                franchiseName: franchiseName,
                positionLabel: position,
                youreTheGuy: true,
                dawgCard: dawgCard,
                blockerCard: nil
            )
            OfflineCache.save(matchup, forKey: cacheKey)
            return matchup
        }

        let ranked = rankCandidates(others, preferredPosition: position, isPitcher: dashboard.catalogEntry.kind == .pitcher)
        guard let best = ranked.first else { return nil }

        var blockerCard = await makeBlockerCard(
            from: best,
            franchiseName: franchiseName,
            isPitcher: dashboard.catalogEntry.kind == .pitcher,
            season: season
        )

        // If hydrate stats were thin, refill from the same people/stats endpoint PlayerService uses.
        if blockerCard.seasonStat == nil {
            blockerCard = await enrich(card: blockerCard, isPitcher: blockerCard.isPitcher, season: season)
        }

        let dawgScore = score(
            stat: dashboard.seasonStat?.stat,
            isPitcher: dashboard.catalogEntry.kind == .pitcher,
            exactPositionBonus: true
        )
        let blockerScore = score(
            stat: blockerCard.seasonStat,
            isPitcher: blockerCard.isPitcher,
            exactPositionBonus: best.position.abbreviation.uppercased() == position
        )

        let youreTheGuy = dawgOnMLB && dawgScore >= blockerScore

        let matchup = BlockerMatchup(
            dawgPlayerID: dashboard.catalogEntry.id,
            franchiseOrgID: franchiseID,
            franchiseName: franchiseName,
            positionLabel: position,
            youreTheGuy: youreTheGuy,
            dawgCard: dawgCard,
            blockerCard: blockerCard
        )
        OfflineCache.save(matchup, forKey: cacheKey)
        return matchup
    }

    // MARK: - Roster

    private struct MLBRosterResponse: Decodable {
        let roster: [RosterEntry]?

        struct RosterEntry: Decodable {
            let person: Person
            let position: PositionInfo
            let jerseyNumber: String?
            let status: Status?

            struct Person: Decodable {
                let id: Int
                let fullName: String
                let stats: [StatsBundle]?
            }

            struct PositionInfo: Decodable {
                let abbreviation: String
                let code: String?
                let name: String?
                let type: String?
            }

            struct Status: Decodable {
                let code: String?
                let description: String?
            }

            struct StatsBundle: Decodable {
                let group: Named?
                let splits: [Split]?

                struct Named: Decodable {
                    let displayName: String?
                }

                struct Split: Decodable {
                    let season: String?
                    let stat: BaseballStat
                    let team: Team?
                }
            }
        }
    }

    private func fetchRoster(teamID: Int, forceRefresh: Bool) async -> [MLBRosterResponse.RosterEntry]? {
        let key = "mlb-roster-active-\(teamID)"
        if !forceRefresh,
           let cached = OfflineCache.load([CachedRosterEntry].self, forKey: key),
           Date().timeIntervalSince(cached.savedAt) < rosterTTL {
            return cached.value.map { $0.asRosterEntry() }
        }

        var components = URLComponents(string: "https://statsapi.mlb.com/api/v1/teams/\(teamID)/roster")!
        components.queryItems = [
            URLQueryItem(name: "rosterType", value: "active"),
            URLQueryItem(name: "hydrate", value: "person(stats(type=season))")
        ]
        guard let url = components.url else { return nil }

        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let decoded = try JSONDecoder().decode(MLBRosterResponse.self, from: data)
            let roster = decoded.roster ?? []
            OfflineCache.save(roster.map(CachedRosterEntry.init(from:)), forKey: key)
            return roster
        } catch {
            if let cached = OfflineCache.load([CachedRosterEntry].self, forKey: key) {
                return cached.value.map { $0.asRosterEntry() }
            }
            return nil
        }
    }

    /// Codable mirror so Offline roster cache does not depend on nested Decodable-only types.
    private struct CachedRosterEntry: Codable {
        let playerID: Int
        let fullName: String
        let positionAbbreviation: String
        let jerseyNumber: String?
        let seasonStat: BaseballStat?
        let statGroup: String?
        let teamName: String?

        init(from entry: MLBRosterResponse.RosterEntry) {
            playerID = entry.person.id
            fullName = entry.person.fullName
            positionAbbreviation = entry.position.abbreviation
            jerseyNumber = entry.jerseyNumber
            let preferred = Self.preferredSplit(from: entry.person.stats, preferPitching: entry.position.abbreviation.uppercased() == "P")
            seasonStat = preferred?.stat
            statGroup = preferred?.group
            teamName = preferred?.teamName
        }

        func asRosterEntry() -> MLBRosterResponse.RosterEntry {
            let split: MLBRosterResponse.RosterEntry.StatsBundle.Split? = {
                guard let seasonStat else { return nil }
                let team = teamName.map { Team(id: 0, name: $0, parentOrgId: nil) }
                return .init(season: nil, stat: seasonStat, team: team)
            }()
            let bundle = split.map {
                MLBRosterResponse.RosterEntry.StatsBundle(
                    group: .init(displayName: statGroup),
                    splits: [$0]
                )
            }
            return MLBRosterResponse.RosterEntry(
                person: .init(id: playerID, fullName: fullName, stats: bundle.map { [$0] } ?? nil),
                position: .init(abbreviation: positionAbbreviation, code: nil, name: nil, type: nil),
                jerseyNumber: jerseyNumber,
                status: nil
            )
        }

        static func preferredSplit(
            from bundles: [MLBRosterResponse.RosterEntry.StatsBundle]?,
            preferPitching: Bool
        ) -> (stat: BaseballStat, group: String?, teamName: String?)? {
            guard let bundles, !bundles.isEmpty else { return nil }
            let wanted = preferPitching ? "pitching" : "hitting"
            let ordered = bundles.sorted { lhs, rhs in
                let l = (lhs.group?.displayName ?? "").lowercased()
                let r = (rhs.group?.displayName ?? "").lowercased()
                if l == wanted && r != wanted { return true }
                if r == wanted && l != wanted { return false }
                return false
            }
            for bundle in ordered {
                if let split = bundle.splits?.first {
                    return (split.stat, bundle.group?.displayName, split.team?.name)
                }
            }
            return nil
        }
    }

    // MARK: - Cards / ranking

    private func makeDawgCard(from dashboard: PlayerDashboard, position: String) -> BlockerPlayerCard {
        BlockerPlayerCard(
            playerID: dashboard.catalogEntry.id,
            fullName: dashboard.profile.fullName,
            positionAbbreviation: position,
            teamName: dashboard.profile.currentTeam?.name
                ?? dashboard.seasonStat?.team?.name
                ?? "Professional Baseball",
            levelLabel: dashboard.catalogEntry.levelLabel,
            isPitcher: dashboard.catalogEntry.kind == .pitcher,
            seasonStat: dashboard.seasonStat?.stat
        )
    }

    private func makeBlockerCard(
        from entry: MLBRosterResponse.RosterEntry,
        franchiseName: String,
        isPitcher: Bool,
        season: Int
    ) async -> BlockerPlayerCard {
        let preferred = CachedRosterEntry.preferredSplit(
            from: entry.person.stats,
            preferPitching: isPitcher || entry.position.abbreviation.uppercased() == "P"
        )
        return BlockerPlayerCard(
            playerID: entry.person.id,
            fullName: entry.person.fullName,
            positionAbbreviation: entry.position.abbreviation.uppercased(),
            teamName: preferred?.teamName ?? franchiseName,
            levelLabel: "MLB",
            isPitcher: isPitcher || entry.position.abbreviation.uppercased() == "P",
            seasonStat: preferred?.stat
        )
    }

    private func enrich(card: BlockerPlayerCard, isPitcher: Bool, season: Int) async -> BlockerPlayerCard {
        guard let stat = try? await fetchSeasonStat(playerID: card.playerID, isPitcher: isPitcher, season: season) else {
            return card
        }
        return BlockerPlayerCard(
            playerID: card.playerID,
            fullName: card.fullName,
            positionAbbreviation: card.positionAbbreviation,
            teamName: card.teamName,
            levelLabel: card.levelLabel,
            isPitcher: card.isPitcher,
            seasonStat: stat
        )
    }

    private func fetchSeasonStat(playerID: Int, isPitcher: Bool, season: Int) async throws -> BaseballStat? {
        var components = URLComponents(string: "https://statsapi.mlb.com/api/v1/people/\(playerID)/stats")!
        components.queryItems = [
            URLQueryItem(name: "stats", value: "season"),
            URLQueryItem(name: "group", value: isPitcher ? "pitching" : "hitting"),
            URLQueryItem(name: "season", value: String(season))
        ]
        let (data, _) = try await URLSession.shared.data(from: components.url!)
        let response = try JSONDecoder().decode(PlayerStatsResponse.self, from: data)
        return response.stats.first?.splits.first?.stat
    }

    private func rankCandidates(
        _ entries: [MLBRosterResponse.RosterEntry],
        preferredPosition: String,
        isPitcher: Bool
    ) -> [MLBRosterResponse.RosterEntry] {
        entries.sorted { lhs, rhs in
            let lExact = lhs.position.abbreviation.uppercased() == preferredPosition
            let rExact = rhs.position.abbreviation.uppercased() == preferredPosition
            if lExact != rExact { return lExact && !rExact }

            let lStat = CachedRosterEntry.preferredSplit(from: lhs.person.stats, preferPitching: isPitcher)?.stat
            let rStat = CachedRosterEntry.preferredSplit(from: rhs.person.stats, preferPitching: isPitcher)?.stat
            let lScore = score(stat: lStat, isPitcher: isPitcher, exactPositionBonus: lExact)
            let rScore = score(stat: rStat, isPitcher: isPitcher, exactPositionBonus: rExact)
            if lScore != rScore { return lScore > rScore }
            return lhs.person.fullName.localizedCaseInsensitiveCompare(rhs.person.fullName) == .orderedAscending
        }
    }

    private func score(stat: BaseballStat?, isPitcher: Bool, exactPositionBonus: Bool) -> Double {
        let bonus = exactPositionBonus ? 5.0 : 0.0
        guard let stat else { return bonus }
        if isPitcher {
            let ip = Double(stat.inningsPitched ?? "") ?? 0
            let era = Double(stat.era ?? "") ?? 9.0
            let whip = Double(stat.whip ?? "") ?? 2.0
            return bonus
                + ip * 2.0
                + Double(stat.gamesStarted ?? 0) * 4.0
                + Double(stat.strikeOuts ?? 0) * 0.4
                + Double(stat.saves ?? 0) * 2.0
                + Double(stat.wins ?? 0) * 2.0
                - era * 8.0
                - whip * 6.0
        }
        return bonus
            + (Double(stat.ops ?? "") ?? 0) * 100
            + (Double(stat.avg ?? "") ?? 0) * 25
            + Double(stat.homeRuns ?? 0) * 4
            + Double(stat.rbi ?? 0) * 0.5
            + Double(stat.hits ?? 0) * 0.15
    }

    // MARK: - Position helpers

    private func resolvedPosition(for dashboard: PlayerDashboard) -> String {
        if dashboard.catalogEntry.kind == .pitcher { return "P" }
        if let raw = dashboard.profile.primaryPosition?.abbreviation {
            let abbr = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if !abbr.isEmpty {
                return abbr.uppercased()
            }
        }
        return inferredPosition(from: dashboard.catalogEntry.role)
    }

    private func inferredPosition(from role: String) -> String {
        let upper = role.uppercased()
        if upper.contains("HP") || upper == "P" || upper.contains("PITCH") { return "P" }
        if upper == "C" || upper.hasPrefix("C/") || upper.hasSuffix("/C") { return "C" }
        if upper.contains("SS") { return "SS" }
        if upper.contains("2B") { return "2B" }
        if upper.contains("3B") { return "3B" }
        if upper.contains("1B") { return "1B" }
        if upper.contains("CF") { return "CF" }
        if upper.contains("LF") { return "LF" }
        if upper.contains("RF") { return "RF" }
        if upper.contains("DH") { return "DH" }
        if upper.contains("OF") { return "OF" }
        if upper.contains("INF") { return "INF" }
        return upper
    }

    private func matchingAbbreviations(for position: String, kind: PlayerKind, catalogRole: String) -> Set<String> {
        if kind == .pitcher || position == "P" { return ["P"] }

        let role = catalogRole.uppercased()
        let ofSet: Set<String> = ["LF", "CF", "RF", "OF", "DH"]
        let infSet: Set<String> = ["1B", "2B", "3B", "SS", "INF"]

        if position == "OF" || role.contains("OF") {
            return ofSet
        }
        if position == "INF" || role == "INF" {
            return infSet
        }
        if ofSet.contains(position) {
            // Same-position preference is handled in ranking; still allow OF family.
            return ofSet
        }
        if ["1B", "3B"].contains(position) {
            return [position, "DH"]
        }
        if position == "DH" {
            return ["DH", "1B", "LF", "RF"]
        }
        if position == "C" {
            return ["C"]
        }
        return [position]
    }
}
