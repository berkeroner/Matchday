import AppKit
import Foundation

// MARK: - ESPN Raw JSON Models

private struct ESPNScoreboardResponse: Decodable {
    let events: [ESPNEvent]?
}

private struct ESPNEvent: Decodable {
    let id: String
    let name: String?
    let shortName: String?
    let date: String?
    let status: ESPNStatus?
    let competitions: [ESPNCompetition]?
    let links: [ESPNLink]?
    let circuit: ESPNCircuit?
}

private struct ESPNCircuit: Decodable {
    let fullName: String?
}

private struct ESPNCompetition: Decodable {
    let id: String?
    let date: String?
    let type: ESPNCompType?
    let status: ESPNStatus?
    let competitors: [ESPNCompetitor]?
    let details: [ESPNMatchDetail]?
    let headlines: [ESPNHeadline]?
}

private struct ESPNCompType: Decodable {
    let id: String?
    let abbreviation: String?
    let text: String?
}

private struct ESPNStatus: Decodable {
    let displayClock: String?
    let type: ESPNStatusType?
}

private struct ESPNStatusType: Decodable {
    let name: String?
    let state: String?
    let completed: Bool?
    let detail: String?
    let shortDetail: String?
}

private struct ESPNCompetitor: Decodable {
    let id: String?
    let homeAway: String?
    let order: Int?
    let score: String?
    let winner: Bool?
    let team: ESPNTeam?
    let athlete: ESPNAthlete?
}

private struct ESPNTeam: Decodable {
    let id: String?
    let shortDisplayName: String?
    let displayName: String?
    let logo: String?
}

private struct ESPNAthlete: Decodable {
    let displayName: String?
    let shortName: String?
    let flag: ESPNFlag?
}

private struct ESPNFlag: Decodable {
    let alt: String?
}

private struct ESPNMatchDetail: Decodable {
    let scoringPlay: Bool?
    let redCard: Bool?
    let penaltyKick: Bool?
    let ownGoal: Bool?
    let clock: ESPNClock?
    let team: ESPNDetailTeam?
    let athletesInvolved: [ESPNInvolvedAthlete]?
}

private struct ESPNClock: Decodable {
    let displayValue: String?
}

private struct ESPNDetailTeam: Decodable {
    let id: String?
}

private struct ESPNInvolvedAthlete: Decodable {
    let shortName: String?
    let displayName: String?
}

private struct ESPNHeadline: Decodable {
    let description: String?
    let shortLinkText: String?
}

private struct ESPNLink: Decodable {
    let rel: [String]?
    let href: String?
    let text: String?
}

// MARK: - Sports Data Store

@MainActor
final class SportsDataStore: ObservableObject {
    static let shared = SportsDataStore()

    @Published private(set) var liveMatches: [FootballMatch] = []
    @Published private(set) var todayMatches: [FootballMatch] = []
    @Published private(set) var yesterdayMatches: [FootballMatch] = []
    @Published private(set) var yesterdayFallbackMode: Bool = false
    @Published private(set) var f1Sessions: [F1Session] = []
    @Published private(set) var isLoading: Bool = false
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var errorMessage: String?

    private let session: URLSession
    private var refreshTimer: Timer?
    private var wakeObserver: NSObjectProtocol?
    private var manualRefreshObserver: NSObjectProtocol?

    private nonisolated static let bigClubs: Set<String> = [
        "galatasaray", "fenerbahce", "fenerbahçe", "besiktas", "beşiktaş", "trabzonspor",
        "turkiye", "türkiye", "turkey", "samsunspor", "basaksehir", "başakşehir",
        "real madrid", "barcelona", "atletico madrid", "atlético madrid",
        "manchester city", "man city", "arsenal", "liverpool", "chelsea", "manchester united", "man united", "tottenham", "aston villa", "newcastle",
        "bayern munich", "bayern", "borussia dortmund", "dortmund", "bayer leverkusen", "leverkusen",
        "inter", "inter milan", "ac milan", "milan", "juventus", "napoli", "roma", "atalanta",
        "paris saint-germain", "psg", "marseille", "ajax", "benfica", "porto", "sporting",
        "spain", "france", "england", "germany", "italy", "argentina", "brazil", "portugal", "netherlands"
    ]

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 12
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        self.session = URLSession(configuration: config)

        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in await self?.refreshAll() }
        }

        manualRefreshObserver = NotificationCenter.default.addObserver(
            forName: .widgetRefreshRequested,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in await self?.refreshAll() }
        }
    }

    func startAutoRefresh() {
        Task { await refreshAll() }
        scheduleNextRefresh()
    }

    func refreshAll() async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil

        let enabled = AppSettings.shared.enabledLeagues
        let favoriteTerms = AppSettings.shared.favoriteTeams
        let soccerLeagues = LeagueID.allCases.filter { $0.isSoccer && enabled.contains($0) }
        let includeF1 = enabled.contains(.formula1)

        let calendar = Calendar.current
        let now = Date()
        let todayStart = calendar.startOfDay(for: now)
        let yesterdayDate = calendar.date(byAdding: .day, value: -1, to: todayStart) ?? now

        let apiDateFmt = DateFormatter()
        apiDateFmt.locale = Locale(identifier: "en_US_POSIX")
        apiDateFmt.dateFormat = "yyyyMMdd"
        let todayKey = apiDateFmt.string(from: todayStart)
        let yesterdayKey = apiDateFmt.string(from: yesterdayDate)

        enum FetchBucket: Sendable {
            case today([FootballMatch])
            case yesterday([FootballMatch])
            case recentFallback([FootballMatch])
            case f1([F1Session])
        }

        var todayCollected: [FootballMatch] = []
        var yesterdayCollected: [FootballMatch] = []
        var f1Collected: [F1Session] = []
        var anySuccess = false

        await withTaskGroup(of: FetchBucket?.self) { group in
            for league in soccerLeagues {
                group.addTask { [session] in
                    guard let url = league.scoreboardURL(dateString: todayKey) else { return nil }
                    guard let resp = await Self.fetchJSON(url: url, session: session) else { return nil }
                    let matches = Self.parseSoccerEvents(resp.events ?? [], league: league, favoriteTerms: favoriteTerms)
                    return .today(matches)
                }
                group.addTask { [session] in
                    guard let url = league.scoreboardURL(dateString: yesterdayKey) else { return nil }
                    guard let resp = await Self.fetchJSON(url: url, session: session) else { return nil }
                    let matches = Self.parseSoccerEvents(resp.events ?? [], league: league, favoriteTerms: favoriteTerms)
                    return .yesterday(matches)
                }
            }

            if includeF1 {
                group.addTask { [session] in
                    guard let url = LeagueID.formula1.scoreboardURL() else { return nil }
                    guard let resp = await Self.fetchJSON(url: url, session: session) else { return nil }
                    let sessions = Self.parseF1Events(resp.events ?? [])
                    return .f1(sessions)
                }
            }

            for await result in group {
                guard let result else { continue }
                anySuccess = true
                switch result {
                case .today(let list):
                    todayCollected.append(contentsOf: list)
                case .yesterday(let list):
                    yesterdayCollected.append(contentsOf: list)
                case .recentFallback:
                    break
                case .f1(let list):
                    f1Collected.append(contentsOf: list)
                }
            }
        }

        // If yesterday literally had 0 matches (e.g. holiday / break), fetch most recent finished matchday per league
        var usedFallback = false
        let actualYesterdayFinished = yesterdayCollected.filter { $0.phase == .finished }
        if actualYesterdayFinished.isEmpty && !soccerLeagues.isEmpty {
            usedFallback = true
            var fallbackMatches: [FootballMatch] = []
            let topLeaguesForFallback = Array(soccerLeagues.sorted { $0.basePriority > $1.basePriority }.prefix(8))
            await withTaskGroup(of: [FootballMatch].self) { group in
                for league in topLeaguesForFallback {
                    group.addTask { [session] in
                        guard let url = league.scoreboardURL(dateString: nil) else { return [] }
                        guard let resp = await Self.fetchJSON(url: url, session: session) else { return [] }
                        return Self.parseSoccerEvents(resp.events ?? [], league: league, favoriteTerms: favoriteTerms)
                            .filter { $0.phase == .finished && $0.date < todayStart }
                    }
                }
                for await batch in group {
                    fallbackMatches.append(contentsOf: batch)
                }
            }
            yesterdayCollected = fallbackMatches
        }

        // Deduplicate & partition cleanly by local day + live state
        let todayMap = Dictionary(todayCollected.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let yesterdayMap = Dictionary(yesterdayCollected.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        let allToday = Array(todayMap.values)
        let liveList = allToday
            .filter { $0.isLive }
            .sorted { Self.sortMatches($0, $1) }

        let sortedToday = allToday.sorted { lhs, rhs in
            if lhs.isLive != rhs.isLive { return lhs.isLive }
            if lhs.isFavoriteMatch != rhs.isFavoriteMatch { return lhs.isFavoriteMatch }
            if lhs.phase != rhs.phase {
                // Live -> Upcoming -> Finished today
                let order: [MatchPhase: Int] = [.live: 0, .upcoming: 1, .finished: 2]
                return (order[lhs.phase] ?? 3) < (order[rhs.phase] ?? 3)
            }
            if lhs.phase == .upcoming {
                if abs(lhs.date.timeIntervalSince(rhs.date)) > 1800 {
                    return lhs.date < rhs.date
                }
                return lhs.importanceScore > rhs.importanceScore
            }
            return lhs.importanceScore > rhs.importanceScore
        }

        let sortedYesterday = Array(yesterdayMap.values)
            .filter { !todayMap.keys.contains($0.id) }
            .sorted { lhs, rhs in
                if lhs.isFavoriteMatch != rhs.isFavoriteMatch { return lhs.isFavoriteMatch }
                if usedFallback {
                    let dayL = calendar.startOfDay(for: lhs.date)
                    let dayR = calendar.startOfDay(for: rhs.date)
                    if dayL != dayR && abs(lhs.importanceScore - rhs.importanceScore) < 25 {
                        return dayL > dayR
                    }
                }
                if lhs.importanceScore != rhs.importanceScore {
                    return lhs.importanceScore > rhs.importanceScore
                }
                return lhs.date > rhs.date
            }

        self.liveMatches = liveList
        self.todayMatches = sortedToday
        self.yesterdayMatches = sortedYesterday
        self.yesterdayFallbackMode = usedFallback
        self.f1Sessions = f1Collected.sorted { $0.date > $1.date }
        self.lastUpdated = Date()
        self.isLoading = false

        if !anySuccess {
            self.errorMessage = "Skor verilerine ulaşılamadı. İnternet bağlantını kontrol et."
        }

        scheduleNextRefresh()
    }

    private func scheduleNextRefresh() {
        refreshTimer?.invalidate()
        let hasLive = !liveMatches.isEmpty || f1Sessions.contains(where: { $0.phase == .live })
        let interval: TimeInterval = hasLive ? 45 : 600
        refreshTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: false) { [weak self] _ in
            Task { @MainActor in
                await self?.refreshAll()
            }
        }
    }

    // MARK: - Networking & Parsing

    private nonisolated static func fetchJSON(url: URL, session: URLSession) async -> ESPNScoreboardResponse? {
        var req = URLRequest(url: url)
        req.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)", forHTTPHeaderField: "User-Agent")
        do {
            let (data, response) = try await session.data(for: req)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return nil
            }
            return try JSONDecoder().decode(ESPNScoreboardResponse.self, from: data)
        } catch {
            return nil
        }
    }

    private nonisolated static func parseISODate(_ str: String?) -> Date {
        guard let str else { return Date() }
        let f1 = ISO8601DateFormatter()
        f1.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f1.date(from: str) { return d }
        let f2 = ISO8601DateFormatter()
        f2.formatOptions = [.withInternetDateTime]
        if let d = f2.date(from: str) { return d }
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "yyyy-MM-dd'T'HH:mm'Z'"
        df.timeZone = TimeZone(secondsFromGMT: 0)
        return df.date(from: str) ?? Date()
    }

    private nonisolated static func parseSoccerEvents(_ events: [ESPNEvent], league: LeagueID, favoriteTerms: [String]) -> [FootballMatch] {
        var result: [FootballMatch] = []

        for event in events {
            guard let comp = event.competitions?.first,
                  let competitors = comp.competitors,
                  competitors.count >= 2 else { continue }

            let home = competitors.first(where: { $0.homeAway == "home" }) ?? competitors[0]
            let away = competitors.first(where: { $0.homeAway == "away" }) ?? competitors[1]

            let homeName = home.team?.shortDisplayName ?? home.team?.displayName ?? "Ev Sahibi"
            let awayName = away.team?.shortDisplayName ?? away.team?.displayName ?? "Deplasman"
            let homeID = home.team?.id ?? home.id

            let status = comp.status ?? event.status
            let state = status?.type?.state ?? "pre"
            let statusName = status?.type?.name ?? ""

            if statusName == "STATUS_CANCELED" || statusName == "STATUS_POSTPONED" {
                continue
            }

            let phase: MatchPhase
            let statusDisplay: String
            switch state {
            case "in":
                phase = .live
                if statusName == "STATUS_HALFTIME" {
                    statusDisplay = "İY"
                } else if let clock = status?.displayClock, !clock.isEmpty {
                    statusDisplay = clock
                } else {
                    statusDisplay = "CANLI"
                }
            case "post":
                phase = .finished
                if statusName.contains("PEN") || statusName.contains("SHOOTOUT") {
                    statusDisplay = "PEN"
                } else if statusName.contains("AET") {
                    statusDisplay = "UZ"
                } else {
                    statusDisplay = "MS"
                }
            default:
                phase = .upcoming
                statusDisplay = ""
            }

            let homeScore = phase == .upcoming ? nil : Int(home.score ?? "")
            let awayScore = phase == .upcoming ? nil : Int(away.score ?? "")

            // Parse goal scorers & red cards
            var matchEvents: [MatchEventDetail] = []
            for (idx, detail) in (comp.details ?? []).enumerated() {
                let isGoal = detail.scoringPlay == true
                let isRed = detail.redCard == true
                guard isGoal || isRed else { continue }
                let player = detail.athletesInvolved?.first?.shortName
                    ?? detail.athletesInvolved?.first?.displayName
                    ?? (isGoal ? "Gol" : "Kırmızı Kart")
                let minute = detail.clock?.displayValue ?? ""
                let isHomeTeam = (detail.team?.id != nil && detail.team?.id == homeID)
                matchEvents.append(MatchEventDetail(
                    id: "\(event.id)-\(idx)",
                    minute: minute,
                    playerName: player,
                    isHome: isHomeTeam,
                    isGoal: isGoal,
                    isPenalty: detail.penaltyKick == true,
                    isOwnGoal: detail.ownGoal == true,
                    isRedCard: isRed
                ))
            }

            // Summary / recap URL
            let summaryHref = event.links?.first(where: { ($0.rel ?? []).contains("recap") })?.href
                ?? event.links?.first(where: { ($0.rel ?? []).contains("summary") })?.href
                ?? event.links?.first?.href
            let summaryURL = summaryHref.flatMap { URL(string: $0) }

            // YouTube highlights query URL
            let isTurkishContext = league == .superLig
                || homeName.lowercased().contains("turkey")
                || awayName.lowercased().contains("turkey")
                || homeName.lowercased().contains("türkiye")
                || awayName.lowercased().contains("türkiye")
            let ytSuffix = isTurkishContext ? "maç özeti" : "highlights"
            let ytQuery = "\(homeName) \(awayName) \(ytSuffix)"
                .addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            let highlightsURL = URL(string: "https://www.youtube.com/results?search_query=\(ytQuery)")

            // Importance & favorite scoring
            let homeLower = homeName.lowercased()
            let awayLower = awayName.lowercased()
            let isFav = favoriteTerms.contains { term in
                homeLower.contains(term) || awayLower.contains(term)
            }

            var score = league.basePriority
            if isFav { score += 120 }
            let homeBig = bigClubs.contains { homeLower.contains($0) }
            let awayBig = bigClubs.contains { awayLower.contains($0) }
            if homeBig && awayBig { score += 45 }
            else if homeBig || awayBig { score += 18 }

            if let hs = homeScore, let as_ = awayScore {
                if hs + as_ >= 4 { score += 12 }
                if hs + as_ >= 6 { score += 10 }
            }
            if phase == .live { score += 50 }

            let headline = comp.headlines?.first?.shortLinkText ?? comp.headlines?.first?.description

            result.append(FootballMatch(
                id: event.id,
                league: league,
                date: parseISODate(comp.date ?? event.date),
                phase: phase,
                statusDisplay: statusDisplay,
                homeTeam: homeName,
                awayTeam: awayName,
                homeLogoURL: home.team?.logo.flatMap { URL(string: $0) },
                awayLogoURL: away.team?.logo.flatMap { URL(string: $0) },
                homeScore: homeScore,
                awayScore: awayScore,
                events: matchEvents,
                summaryURL: summaryURL,
                highlightsURL: highlightsURL,
                headline: headline,
                importanceScore: score,
                isFavoriteMatch: isFav
            ))
        }

        return result
    }

    private nonisolated static func parseF1Events(_ events: [ESPNEvent]) -> [F1Session] {
        var sessions: [F1Session] = []

        for event in events {
            let gpName = event.name ?? "Formula 1 Grand Prix"
            let circuit = event.circuit?.fullName ?? "F1 Pisti"
            let summaryHref = event.links?.first(where: { ($0.rel ?? []).contains("results") })?.href
                ?? event.links?.first(where: { ($0.rel ?? []).contains("report") })?.href
                ?? event.links?.first?.href
            let summaryURL = summaryHref.flatMap { URL(string: $0) }

            // Prioritize Race, Sprint, Qual (plus any live session)
            let comps = event.competitions ?? []
            for comp in comps {
                let code = comp.type?.abbreviation ?? "Race"
                let state = comp.status?.type?.state ?? "pre"
                let isImportantSession = ["Race", "Sprint", "Qual", "SQ"].contains(code) || state == "in"
                if !isImportantSession { continue }

                let phase: MatchPhase
                let statusDisplay: String
                switch state {
                case "in":
                    phase = .live
                    statusDisplay = "CANLI"
                case "post":
                    phase = .finished
                    statusDisplay = "BİTTİ"
                default:
                    phase = .upcoming
                    statusDisplay = "YAKLAŞAN"
                }

                let trName: String
                switch code {
                case "Race": trName = "Yarış"
                case "Qual": trName = "Sıralama"
                case "Sprint": trName = "Sprint Yarışı"
                case "SQ": trName = "Sprint Sıralama"
                case "FP1": trName = "1. Antrenman"
                case "FP2": trName = "2. Antrenman"
                case "FP3": trName = "3. Antrenman"
                default: trName = code
                }

                let top3: [F1DriverResult] = (comp.competitors ?? [])
                    .sorted { ($0.order ?? 99) < ($1.order ?? 99) }
                    .prefix(3)
                    .enumerated()
                    .map { idx, c in
                        F1DriverResult(
                            id: "\(comp.id ?? event.id)-p\(idx + 1)",
                            position: c.order ?? (idx + 1),
                            name: c.athlete?.displayName ?? c.athlete?.shortName ?? "Pilot",
                            country: c.athlete?.flag?.alt ?? ""
                        )
                    }

                let ytQuery = "\(gpName) \(code == "Race" ? "Race Highlights" : "\(code) Highlights") F1"
                    .addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
                let highlightsURL = URL(string: "https://www.youtube.com/results?search_query=\(ytQuery)")

                sessions.append(F1Session(
                    id: "\(event.id)-\(comp.id ?? code)",
                    grandPrixName: gpName,
                    circuitName: circuit,
                    sessionCode: code,
                    sessionTurkishName: trName,
                    date: parseISODate(comp.date ?? event.date),
                    phase: phase,
                    statusDisplay: statusDisplay,
                    topDrivers: top3,
                    summaryURL: summaryURL,
                    highlightsURL: highlightsURL
                ))
            }
        }

        return sessions
    }

    private nonisolated static func sortMatches(_ lhs: FootballMatch, _ rhs: FootballMatch) -> Bool {
        if lhs.isFavoriteMatch != rhs.isFavoriteMatch { return lhs.isFavoriteMatch }
        if lhs.importanceScore != rhs.importanceScore { return lhs.importanceScore > rhs.importanceScore }
        return lhs.date < rhs.date
    }
}
