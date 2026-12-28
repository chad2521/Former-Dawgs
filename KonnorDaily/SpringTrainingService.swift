import Foundation

/// Where a Dawg is (or was) in camp for a given spring.
enum SpringCampStatus: String, Codable {
    case majorLeague40Man
    case nonRosterInvite
    case minorLeague
    case notConfirmed

    var label: String {
        switch self {
        case .majorLeague40Man: return "Big-League Camp · 40-Man"
        case .nonRosterInvite: return "Non-Roster Invite"
        case .minorLeague: return "Minor-League Camp"
        case .notConfirmed: return "Camp Status Not Confirmed"
        }
    }

    var shortLabel: String {
        switch self {
        case .majorLeague40Man: return "40-Man"
        case .nonRosterInvite: return "NRI"
        case .minorLeague: return "MiLB Camp"
        case .notConfirmed: return "TBD"
        }
    }

    var systemImage: String {
        switch self {
        case .majorLeague40Man: return "star.circle.fill"
        case .nonRosterInvite: return "envelope.open.fill"
        case .minorLeague: return "figure.baseball"
        case .notConfirmed: return "questionmark.circle"
        }
    }

    var sortRank: Int {
        switch self {
        case .majorLeague40Man: return 0
        case .nonRosterInvite: return 1
        case .minorLeague: return 2
        case .notConfirmed: return 3
        }
    }

    /// Classify the current camp from its roster and dated moves, never last year's stats.
    static func resolve(isOnFortyMan: Bool, transactions: [SpringTransaction], season: Int) -> Self {
        if isOnFortyMan { return .majorLeague40Man }
        for transaction in SpringTransaction.inSeason(transactions, season: season) {
            let description = transaction.description.lowercased()
            if (description.contains("reassigned") || description.contains("optioned")),
               (description.contains("minor league") || description.contains("minor-league") || description.contains("minors")) {
                return .minorLeague
            }
            if description.contains("invited") || description.contains("non-roster invite") || description.contains("non roster invite") {
                return .nonRosterInvite
            }
        }
        // A missing roster/invite feed is not evidence of a minor-league assignment.
        return .notConfirmed
    }
}

struct SpringTransaction: Codable, Identifiable, Hashable {
    let id: Int
    let date: String
    let typeDesc: String
    let description: String

    static func inSeason(_ transactions: [Self], season: Int) -> [Self] {
        transactions.filter { $0.date.hasPrefix("\(season)-") }
            .sorted { $0.date > $1.date }
    }

    var displayDate: String {
        let parser = DateFormatter()
        parser.locale = Locale(identifier: "en_US_POSIX")
        parser.dateFormat = "yyyy-MM-dd"
        guard let date = parser.date(from: date) else { return self.date }
        let out = DateFormatter()
        out.dateFormat = "MMM d"
        return out.string(from: date)
    }

    var systemImage: String {
        let lower = description.lowercased()
        if lower.contains("reassigned") { return "arrow.down.circle" }
        if lower.contains("optioned") { return "arrow.down.right.circle" }
        if lower.contains("released") || lower.contains("designated") { return "xmark.circle" }
        if lower.contains("selected") || lower.contains("recalled") { return "arrow.up.circle.fill" }
        if lower.contains("invited") || lower.contains("signed") { return "signature" }
        return "arrow.left.arrow.right.circle"
    }
}

struct SpringDawgEntry: Codable, Identifiable {
    var id: Int { playerID }

    let playerID: Int
    let isPitcher: Bool
    let campStatus: SpringCampStatus
    let orgName: String?
    let orgID: Int?
    let springStat: BaseballStat?
    let transactions: [SpringTransaction]

    var catalogEntry: PlayerCatalogEntry { PlayerCatalog.player(for: playerID) }

    var hasStats: Bool {
        guard let springStat else { return false }
        if isPitcher { return springStat.inningsPitched != nil }
        return (springStat.atBats ?? 0) > 0 || (springStat.gamesPlayed ?? 0) > 0
    }

    /// e.g. ".273/.347/.341 · .688 OPS · 0 HR · 44 AB" or "3.86 ERA · 1.14 WHIP · 9.1 IP · 7 K · 2 BB".
    var statLine: String {
        guard let s = springStat, hasStats else { return "No spring stats yet" }
        if isPitcher {
            return "\(s.era ?? "—") ERA · \(s.whip ?? "—") WHIP · \(s.inningsPitched ?? "0") IP · \(s.strikeOuts ?? 0) K · \(s.baseOnBalls ?? 0) BB"
        }
        return "\(s.avg ?? "—")/\(s.obp ?? "—")/\(s.slg ?? "—") · \(s.ops ?? "—") OPS · \(s.homeRuns ?? 0) HR · \(s.atBats ?? 0) AB"
    }
}

struct SpringTrainingReport: Codable {
    /// Season the displayed stats belong to; transactions always use upcomingSeason.
    let statsSeason: Int
    /// The spring we're heading into (or in).
    let upcomingSeason: Int
    /// True when this spring has no stats yet and we're showing the prior spring.
    let isLastSpring: Bool
    let springStartDate: String?
    let openingDayDate: String?
    let entries: [SpringDawgEntry]

    var headline: String {
        isLastSpring ? "Last Spring (\(statsSeason))" : "Spring \(statsSeason)"
    }

    var countdownText: String? {
        let parser = DateFormatter()
        parser.locale = Locale(identifier: "en_US_POSIX")
        parser.dateFormat = "yyyy-MM-dd"
        let today = Calendar.current.startOfDay(for: Date())
        if let start = springStartDate.flatMap(parser.date(from:)), start > today {
            let days = Calendar.current.dateComponents([.day], from: today, to: start).day ?? 0
            return "\(days) day\(days == 1 ? "" : "s") until spring games"
        }
        if let opener = openingDayDate.flatMap(parser.date(from:)), opener > today {
            let days = Calendar.current.dateComponents([.day], from: today, to: opener).day ?? 0
            return "\(days) day\(days == 1 ? "" : "s") until Opening Day"
        }
        return nil
    }

    func entry(for playerID: Int) -> SpringDawgEntry? {
        entries.first { $0.playerID == playerID }
    }
}

/// Spring window dates from /seasons/{year}.
struct SpringWindow: Codable {
    let season: Int
    let springStartDate: String?
    let springEndDate: String?
    let regularSeasonStartDate: String?
}

/// Builds the Spring Training tracker from the free MLB Stats API (gameType=S).
struct SpringTrainingService {
    private let reportTTL: TimeInterval = 45 * 60
    private let rosterTTL: TimeInterval = 6 * 60 * 60
    private let windowTTL: TimeInterval = 24 * 60 * 60
    private let base = "https://statsapi.mlb.com/api/v1"

    private static let dayParser: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "America/Chicago")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    // MARK: - Spring window (Home card visibility)

    /// True from Feb 1 through Opening Day of the current year.
    static func isSpringWindow(now: Date = Date()) -> Bool {
        let cal = Calendar.current
        let year = cal.component(.year, from: now)
        let cachedOpener = OfflineCache.load(SpringWindow.self, forKey: "spring-window-\(year)")?
            .value.regularSeasonStartDate.flatMap(dayParser.date(from:))
        guard let feb1 = cal.date(from: DateComponents(year: year, month: 2, day: 1)),
              let fallbackOpener = cal.date(from: DateComponents(year: year, month: 3, day: 31)) else {
            return false
        }
        let opener = cachedOpener ?? fallbackOpener
        return now >= feb1 && now <= opener.addingTimeInterval(24 * 60 * 60)
    }

    // MARK: - Report

    func report(forceRefresh: Bool = false) async -> SpringTrainingReport? {
        let players = PlayerCatalog.players.filter { !PlayerCatalog.excludedPlayerIDs.contains($0.id) }
        let now = Date()
        let year = Calendar.current.component(.year, from: now)
        let thisWindow = await window(for: year, forceRefresh: forceRefresh)
        let opener = thisWindow?.regularSeasonStartDate.flatMap(Self.dayParser.date(from:))
        let upcoming = (opener.map { now < $0.addingTimeInterval(24 * 60 * 60) } ?? (Calendar.current.component(.month, from: now) <= 3))
            ? year : year + 1
        let upcomingWindow = upcoming == year ? thisWindow : await window(for: upcoming, forceRefresh: forceRefresh)
        // Invalidate legacy reports that may contain last year's camp transactions.
        let cacheKey = "spring-training-report-v2-\(upcoming)"
        if !forceRefresh,
           let cached = OfflineCache.load(SpringTrainingReport.self, forKey: cacheKey),
           Date().timeIntervalSince(cached.savedAt) < reportTTL {
            return cached.value
        }

        do {
            let ids = players.map(\.id)
            let currentPeople = try await fetchPeople(ids: ids, season: upcoming)
            var statsSeason = upcoming
            var statsPeople = currentPeople
            var isLastSpring = false
            if !Self.hasPlayedSpringGames(currentPeople),
               let historicalPeople = try? await fetchPeople(ids: ids, season: upcoming - 1),
               Self.hasPlayedSpringGames(historicalPeople) {
                statsSeason = upcoming - 1
                isLastSpring = true
                statsPeople = historicalPeople
            }

            // Roster status and transactions belong to this camp, even before games begin.
            let transactionsByPlayer = await fetchTransactions(
                window: upcomingWindow,
                season: upcoming,
                playerIDs: Set(players.map(\.id)),
                forceRefresh: forceRefresh
            )

            // Org per player: parent org of current team, else the MLB club itself, else spring split team.
            var orgByPlayer: [Int: (id: Int, name: String)] = [:]
            for person in currentPeople {
                if let team = person.currentTeam {
                    let orgID = team.parentOrgId ?? team.id
                    let name = TeamLogoCatalog.franchiseName(forTeamID: orgID) ?? (team.parentOrgId == nil ? team.name : nil)
                    if TeamLogoCatalog.code(for: orgID) != nil || team.parentOrgId != nil {
                        orgByPlayer[person.id] = (orgID, name ?? team.name)
                        continue
                    }
                }
                if let split = person.stats?.first?.splits?.first, let team = split.team {
                    orgByPlayer[person.id] = (team.id, team.name)
                }
            }

            let fortyMan = await fetchFortyManIDs(orgIDs: Set(orgByPlayer.values.map(\.id)), forceRefresh: forceRefresh)
            let peopleByID = Dictionary(statsPeople.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })

            let entries: [SpringDawgEntry] = players.map { player in
                let person = peopleByID[player.id]
                let isPitcher = player.kind == .pitcher
                let groupName = isPitcher ? "pitching" : "hitting"
                let split = person?.stats?
                    .first { $0.group?.displayName == groupName }?
                    .splits?.first
                let txns = SpringTransaction.inSeason(transactionsByPlayer[player.id] ?? [], season: upcoming)
                let org = orgByPlayer[player.id]
                let status = SpringCampStatus.resolve(
                    isOnFortyMan: fortyMan.contains(player.id),
                    transactions: txns,
                    season: upcoming
                )

                return SpringDawgEntry(
                    playerID: player.id,
                    isPitcher: isPitcher,
                    campStatus: status,
                    orgName: org?.name,
                    orgID: org?.id,
                    springStat: split?.stat,
                    transactions: txns
                )
            }
            .sorted { lhs, rhs in
                if lhs.campStatus.sortRank != rhs.campStatus.sortRank {
                    return lhs.campStatus.sortRank < rhs.campStatus.sortRank
                }
                if lhs.hasStats != rhs.hasStats { return lhs.hasStats }
                return lhs.catalogEntry.displayName.localizedCaseInsensitiveCompare(rhs.catalogEntry.displayName) == .orderedAscending
            }

            let report = SpringTrainingReport(
                statsSeason: statsSeason,
                upcomingSeason: upcoming,
                isLastSpring: isLastSpring,
                springStartDate: upcomingWindow?.springStartDate,
                openingDayDate: upcomingWindow?.regularSeasonStartDate,
                entries: entries
            )
            OfflineCache.save(report, forKey: cacheKey)
            return report
        } catch {
            return OfflineCache.load(SpringTrainingReport.self, forKey: cacheKey)?.value
        }
    }

    private static func hasPlayedSpringGames(_ people: [PeopleResponse.Person]) -> Bool {
        people.contains { person in
            (person.stats ?? []).contains { bundle in
                (bundle.splits ?? []).contains { split in
                    (split.stat.gamesPlayed ?? 0) > 0 ||
                    (split.stat.atBats ?? 0) > 0 ||
                    (Double(split.stat.inningsPitched ?? "") ?? 0) > 0
                }
            }
        }
    }

    // MARK: - Seasons

    private struct SeasonsResponse: Decodable {
        let seasons: [Season]?
        struct Season: Decodable {
            let springStartDate: String?
            let springEndDate: String?
            let regularSeasonStartDate: String?
        }
    }

    private func window(for season: Int, forceRefresh: Bool) async -> SpringWindow? {
        let key = "spring-window-\(season)"
        if !forceRefresh, let cached = OfflineCache.load(SpringWindow.self, forKey: key),
           Date().timeIntervalSince(cached.savedAt) < windowTTL {
            return cached.value
        }
        guard let url = URL(string: "\(base)/seasons/\(season)?sportId=1") else { return nil }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            guard let s = try JSONDecoder().decode(SeasonsResponse.self, from: data).seasons?.first else {
                return OfflineCache.load(SpringWindow.self, forKey: key)?.value
            }
            let window = SpringWindow(
                season: season,
                springStartDate: s.springStartDate,
                springEndDate: s.springEndDate,
                regularSeasonStartDate: s.regularSeasonStartDate
            )
            OfflineCache.save(window, forKey: key)
            return window
        } catch {
            return OfflineCache.load(SpringWindow.self, forKey: key)?.value
        }
    }

    // MARK: - People + spring stats (one batched call)

    private struct PeopleResponse: Decodable {
        let people: [Person]?

        struct Person: Decodable {
            let id: Int
            let fullName: String?
            let currentTeam: Team?
            let stats: [StatsBundle]?
        }

        struct StatsBundle: Decodable {
            let group: Named?
            let splits: [Split]?
            struct Named: Decodable { let displayName: String? }
            struct Split: Decodable {
                let season: String?
                let stat: BaseballStat
                let team: Team?
            }
        }
    }

    private func fetchPeople(ids: [Int], season: Int) async throws -> [PeopleResponse.Person] {
        var all: [PeopleResponse.Person] = []
        // Keep URLs a sane length.
        for chunk in stride(from: 0, to: ids.count, by: 60).map({ Array(ids[$0..<min($0 + 60, ids.count)]) }) {
            var components = URLComponents(string: "\(base)/people")!
            components.queryItems = [
                URLQueryItem(name: "personIds", value: chunk.map(String.init).joined(separator: ",")),
                URLQueryItem(name: "hydrate", value: "currentTeam,stats(group=[hitting,pitching],type=season,season=\(season),gameType=S)")
            ]
            guard let url = components.url else { continue }
            let (data, _) = try await URLSession.shared.data(from: url)
            all += try JSONDecoder().decode(PeopleResponse.self, from: data).people ?? []
        }
        return all
    }

    // MARK: - 40-man rosters

    private struct RosterResponse: Decodable {
        let roster: [Entry]?
        struct Entry: Decodable {
            let person: Person
            struct Person: Decodable { let id: Int }
        }
    }

    private func fetchFortyManIDs(orgIDs: Set<Int>, forceRefresh: Bool) async -> Set<Int> {
        await withTaskGroup(of: [Int].self) { group in
            for orgID in orgIDs where TeamLogoCatalog.code(for: orgID) != nil {
                group.addTask {
                    let key = "mlb-roster-40man-\(orgID)"
                    if !forceRefresh, let cached = OfflineCache.load([Int].self, forKey: key),
                       Date().timeIntervalSince(cached.savedAt) < rosterTTL {
                        return cached.value
                    }
                    guard let url = URL(string: "\(base)/teams/\(orgID)/roster?rosterType=40Man") else { return [] }
                    do {
                        let (data, _) = try await URLSession.shared.data(from: url)
                        let ids = (try JSONDecoder().decode(RosterResponse.self, from: data).roster ?? []).map(\.person.id)
                        OfflineCache.save(ids, forKey: key)
                        return ids
                    } catch {
                        return OfflineCache.load([Int].self, forKey: key)?.value ?? []
                    }
                }
            }
            var result = Set<Int>()
            for await ids in group { result.formUnion(ids) }
            return result
        }
    }

    // MARK: - Spring transactions (one league-wide call, filtered to Dawgs)

    private struct TransactionsResponse: Decodable {
        let transactions: [Txn]?
        struct Txn: Decodable {
            let id: Int
            let person: Person?
            let date: String?
            let typeDesc: String?
            let description: String?
            struct Person: Decodable { let id: Int }
        }
    }

    private struct CachedTransactions: Codable {
        let byPlayer: [String: [SpringTransaction]]
    }

    private func fetchTransactions(
        window: SpringWindow?,
        season: Int,
        playerIDs: Set<Int>,
        forceRefresh: Bool
    ) async -> [Int: [SpringTransaction]] {
        let key = "spring-transactions-v2-\(season)"
        if !forceRefresh, let cached = OfflineCache.load(CachedTransactions.self, forKey: key),
           Date().timeIntervalSince(cached.savedAt) < reportTTL {
            return decode(cached.value)
        }

        // Camp invites go out in January; cuts run through Opening Day.
        let start = "\(season)-01-01"
        let end = window?.regularSeasonStartDate ?? "\(season)-03-31"
        guard let url = URL(string: "\(base)/transactions?startDate=\(start)&endDate=\(end)&sportId=1") else { return [:] }

        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let txns = try JSONDecoder().decode(TransactionsResponse.self, from: data).transactions ?? []
            var byPlayer: [String: [SpringTransaction]] = [:]
            for txn in txns {
                guard let pid = txn.person?.id, playerIDs.contains(pid),
                      let desc = txn.description, !desc.isEmpty,
                      let date = txn.date else { continue }
                let type = txn.typeDesc ?? ""
                // Skip noisy status-only rows.
                let lower = desc.lowercased()
                if type == "Status Change",
                   !lower.contains("reassigned"), !lower.contains("optioned"),
                   !lower.contains("invited"), !lower.contains("non-roster"), !lower.contains("non roster") { continue }
                byPlayer[String(pid), default: []].append(
                    SpringTransaction(id: txn.id, date: date, typeDesc: type, description: desc)
                )
            }
            for (k, v) in byPlayer { byPlayer[k] = v.sorted { $0.date > $1.date } }
            let cached = CachedTransactions(byPlayer: byPlayer)
            OfflineCache.save(cached, forKey: key)
            return decode(cached)
        } catch {
            if let cached = OfflineCache.load(CachedTransactions.self, forKey: key) { return decode(cached.value) }
            return [:]
        }
    }

    private func decode(_ cached: CachedTransactions) -> [Int: [SpringTransaction]] {
        var out: [Int: [SpringTransaction]] = [:]
        for (k, v) in cached.byPlayer { if let id = Int(k) { out[id] = v } }
        return out
    }
}
