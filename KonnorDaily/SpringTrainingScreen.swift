import SwiftUI

@MainActor
@Observable
final class SpringTrainingViewModel {
    var report: SpringTrainingReport?
    var isLoading = false

    func load(forceRefresh: Bool = false) async {
        isLoading = true
        defer { isLoading = false }
        let result = await Task.detached(priority: .userInitiated) {
            await SpringTrainingService().report(forceRefresh: forceRefresh)
        }.value
        if let result { report = result }
    }
}

/// Full Spring Training tracker: camp status, org, spring line, and cuts for every Dawg.
struct SpringTrainingScreen: View {
    let onSelectPlayer: (PlayerCatalogEntry) -> Void

    @State private var viewModel = SpringTrainingViewModel()
    @State private var filter: Filter = .all

    enum Filter: String, CaseIterable, Identifiable {
        case all = "All"
        case fortyMan = "40-Man"
        case nri = "NRI"
        case minors = "MiLB"
        case unconfirmed = "TBD"
        var id: String { rawValue }

        func includes(_ status: SpringCampStatus) -> Bool {
            switch self {
            case .all: return true
            case .fortyMan: return status == .majorLeague40Man
            case .nri: return status == .nonRosterInvite
            case .minors: return status == .minorLeague
            case .unconfirmed: return status == .notConfirmed
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let report = viewModel.report {
                    header(report)
                    Picker("Camp", selection: $filter) {
                        ForEach(Filter.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    let rows = report.entries.filter { filter.includes($0.campStatus) }
                    if rows.isEmpty {
                        emptyState("No Dawgs in this group yet.")
                    } else {
                        // One column on phones and the Duo outer display; two or more
                        // columns once the window is wide (Duo inner display, iPad).
                        LazyVGrid(
                            columns: [GridItem(.adaptive(minimum: 330), spacing: 12, alignment: .top)],
                            alignment: .leading,
                            spacing: 12
                        ) {
                            ForEach(rows) { entry in
                                SpringDawgRow(entry: entry) { onSelectPlayer(entry.catalogEntry) }
                            }
                        }
                    }
                } else if viewModel.isLoading {
                    ProgressView("Loading spring camp…")
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                } else {
                    emptyState("Couldn't load spring training data. Pull to refresh.")
                }
            }
            .padding(20)
            .frame(maxWidth: 1100)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Spring Training")
        .refreshable { await viewModel.load(forceRefresh: true) }
        .task { if viewModel.report == nil { await viewModel.load() } }
    }

    @ViewBuilder
    private func header(_ report: SpringTrainingReport) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(report.headline, systemImage: "sun.max.fill")
                .font(.title3.weight(.bold))
            if report.isLastSpring {
                Text("Showing last spring’s stats. Camp status and moves are for Spring \(report.upcomingSeason); unconfirmed players are marked TBD.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if let countdown = report.countdownText {
                Label(countdown, systemImage: "calendar")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.orange)
            }
            let counts = Dictionary(grouping: report.entries, by: \.campStatus).mapValues(\.count)
            HStack(spacing: 12) {
                countPill("40-Man", counts[.majorLeague40Man] ?? 0)
                countPill("NRI", counts[.nonRosterInvite] ?? 0)
                countPill("MiLB", counts[.minorLeague] ?? 0)
                countPill("TBD", counts[.notConfirmed] ?? 0)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
    }

    private func countPill(_ label: String, _ count: Int) -> some View {
        VStack(spacing: 2) {
            Text("\(count)").font(.headline)
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
    }

    private func emptyState(_ text: String) -> some View {
        Label(text, systemImage: "baseball")
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
    }
}

struct SpringDawgRow: View {
    let entry: SpringDawgEntry
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    PlayerHeadshotImage(
                        url: entry.catalogEntry.headshotURL,
                        initials: entry.catalogEntry.initials,
                        accessibilityLabel: "\(entry.catalogEntry.displayName) headshot",
                        size: 48
                    )
                    VStack(alignment: .leading, spacing: 3) {
                        Text(entry.catalogEntry.displayName).font(.headline).foregroundStyle(.primary)
                        Text([entry.catalogEntry.role, entry.orgName].compactMap { $0 }.joined(separator: " · "))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    SpringCampBadge(status: entry.campStatus)
                }
                Text(entry.statLine)
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(entry.hasStats ? .primary : .secondary)
                if let latest = entry.transactions.first {
                    Label("\(latest.displayDate): \(latest.description)", systemImage: latest.systemImage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
}

struct SpringCampBadge: View {
    let status: SpringCampStatus

    var body: some View {
        Label(status.shortLabel, systemImage: status.systemImage)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color.opacity(0.18), in: Capsule())
            .foregroundStyle(color)
    }

    private var color: Color {
        switch status {
        case .majorLeague40Man: return .green
        case .nonRosterInvite: return .orange
        case .minorLeague: return .gray
        case .notConfirmed: return .secondary
        }
    }
}

/// Home entry: a big card in Feb–Opening Day, otherwise a compact always-available row.
struct SpringTrainingHomeCard: View {
    let onSelectPlayer: (PlayerCatalogEntry) -> Void
    @State private var report: SpringTrainingReport?

    private var isSpring: Bool { SpringTrainingService.isSpringWindow() }

    var body: some View {
        NavigationLink {
            SpringTrainingScreen(onSelectPlayer: onSelectPlayer)
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Spring Training", systemImage: "sun.max.fill")
                        .font(.headline)
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(.secondary)
                }
                if isSpring, let report {
                    if let countdown = report.countdownText {
                        Text(countdown).font(.subheadline.weight(.semibold)).foregroundStyle(.orange)
                    }
                    if report.isLastSpring {
                        Text(report.headline)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    let top = report.entries.filter(\.hasStats).prefix(3)
                    if top.isEmpty {
                        Text("Camp's open — spring lines will show up after the first games.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    ForEach(Array(top)) { entry in
                        HStack {
                            Text(entry.catalogEntry.displayName).font(.subheadline.weight(.medium))
                            Spacer()
                            Text(entry.statLine).font(.caption.monospacedDigit()).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                } else {
                    Text(report.map { "Camp status, spring stats & cuts · \($0.headline)" } ?? "Camp status, spring stats & cuts for every Dawg")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .task {
            report = await Task.detached(priority: .utility) {
                await SpringTrainingService().report()
            }.value
        }
    }
}

/// Player-page section: this Dawg's camp status, spring line, and spring moves.
struct SpringTrainingPlayerSection: View {
    let dashboard: PlayerDashboard
    @State private var entry: SpringDawgEntry?
    @State private var headline: String?
    @State private var isLastSpring = false
    @State private var loaded = false

    var body: some View {
        Group {
            if loaded {
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: headline.map { "Spring Training · \($0)" } ?? "Spring Training", systemImage: "sun.max.fill")
                    if let entry {
                        HStack {
                            SpringCampBadge(status: entry.campStatus)
                            if let org = entry.orgName {
                                Text(org).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Text(entry.campStatus.label).font(.subheadline.weight(.semibold))
                        if entry.hasStats {
                            statGrid(entry)
                        } else {
                            Text("No spring stats yet. Lines show up once Cactus & Grapefruit League games start.")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        if isLastSpring {
                            Text("Stats are from last spring; camp status and moves are for the upcoming spring.")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                        ForEach(entry.transactions.prefix(3)) { txn in
                            Label("\(txn.displayDate): \(txn.description)", systemImage: txn.systemImage)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        Text("Spring camp info isn't available for this Dawg yet.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
            }
        }
        .task(id: dashboard.catalogEntry.id) {
            let report = await Task.detached(priority: .utility) {
                await SpringTrainingService().report()
            }.value
            entry = report?.entry(for: dashboard.catalogEntry.id)
            headline = report?.headline
            isLastSpring = report?.isLastSpring ?? false
            loaded = true
        }
    }

    private func statGrid(_ entry: SpringDawgEntry) -> some View {
        let s = entry.springStat
        let items: [(String, String)] = entry.isPitcher
            ? [("ERA", s?.era ?? "—"), ("WHIP", s?.whip ?? "—"), ("IP", s?.inningsPitched ?? "0"),
               ("K", "\(s?.strikeOuts ?? 0)"), ("BB", "\(s?.baseOnBalls ?? 0)")]
            : [("AVG", s?.avg ?? "—"), ("OBP", s?.obp ?? "—"), ("SLG", s?.slg ?? "—"),
               ("OPS", s?.ops ?? "—"), ("HR", "\(s?.homeRuns ?? 0)"), ("AB", "\(s?.atBats ?? 0)")]
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 8)], spacing: 8) {
            ForEach(items, id: \.0) { item in
                VStack(spacing: 2) {
                    Text(item.1).font(.subheadline.weight(.bold).monospacedDigit())
                    Text(item.0).font(.caption2).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
            }
        }
    }
}
