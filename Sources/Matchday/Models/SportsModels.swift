import Foundation

enum SportCategory: String, Codable, CaseIterable, Sendable {
    case turkishFootball = "Türk Futbolu"
    case europeanFootball = "Avrupa Futbolu"
    case internationalFootball = "Milli Takımlar"
    case formula1 = "Formula 1"
}

enum LeagueID: String, Codable, CaseIterable, Identifiable, Sendable {
    case superLig = "tur.1"
    case championsLeague = "uefa.champions"
    case europaLeague = "uefa.europa"
    case conferenceLeague = "uefa.europa.conf"
    case premierLeague = "eng.1"
    case laLiga = "esp.1"
    case serieA = "ita.1"
    case bundesliga = "ger.1"
    case ligue1 = "fra.1"
    case nationsLeague = "uefa.nations"
    case worldCup = "fifa.world"
    case fifaFriendly = "fifa.friendly"
    case formula1 = "f1"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .superLig: return "Trendyol Süper Lig"
        case .championsLeague: return "UEFA Şampiyonlar Ligi"
        case .europaLeague: return "UEFA Avrupa Ligi"
        case .conferenceLeague: return "UEFA Konferans Ligi"
        case .premierLeague: return "Premier League"
        case .laLiga: return "La Liga"
        case .serieA: return "Serie A"
        case .bundesliga: return "Bundesliga"
        case .ligue1: return "Ligue 1"
        case .nationsLeague: return "UEFA Uluslar Ligi"
        case .worldCup: return "FIFA Dünya Kupası"
        case .fifaFriendly: return "Milli Maçlar"
        case .formula1: return "Formula 1"
        }
    }

    var shortName: String {
        switch self {
        case .superLig: return "Süper Lig"
        case .championsLeague: return "UCL"
        case .europaLeague: return "UEL"
        case .conferenceLeague: return "UECL"
        case .premierLeague: return "Premier Lig"
        case .laLiga: return "La Liga"
        case .serieA: return "Serie A"
        case .bundesliga: return "Bundesliga"
        case .ligue1: return "Ligue 1"
        case .nationsLeague: return "Uluslar Ligi"
        case .worldCup: return "Dünya Kupası"
        case .fifaFriendly: return "Milli Maç"
        case .formula1: return "F1"
        }
    }

    var badgeText: String {
        switch self {
        case .superLig: return "TR"
        case .championsLeague: return "UCL"
        case .europaLeague: return "UEL"
        case .conferenceLeague: return "UECL"
        case .premierLeague: return "EPL"
        case .laLiga: return "LAL"
        case .serieA: return "SA"
        case .bundesliga: return "BUN"
        case .ligue1: return "L1"
        case .nationsLeague: return "UNL"
        case .worldCup: return "WC"
        case .fifaFriendly: return "INT"
        case .formula1: return "F1"
        }
    }

    var category: SportCategory {
        switch self {
        case .superLig: return .turkishFootball
        case .championsLeague, .europaLeague, .conferenceLeague,
             .premierLeague, .laLiga, .serieA, .bundesliga, .ligue1:
            return .europeanFootball
        case .nationsLeague, .worldCup, .fifaFriendly:
            return .internationalFootball
        case .formula1:
            return .formula1
        }
    }

    var basePriority: Int {
        switch self {
        case .superLig: return 100
        case .championsLeague: return 98
        case .worldCup: return 96
        case .nationsLeague: return 90
        case .europaLeague: return 88
        case .premierLeague: return 86
        case .laLiga: return 82
        case .conferenceLeague: return 80
        case .serieA: return 78
        case .bundesliga: return 76
        case .formula1: return 92
        case .fifaFriendly: return 70
        case .ligue1: return 68
        }
    }

    var isSoccer: Bool {
        self != .formula1
    }

    func scoreboardURL(dateString: String? = nil) -> URL? {
        if self == .formula1 {
            return URL(string: "https://site.api.espn.com/apis/site/v2/sports/racing/f1/scoreboard")
        }
        var urlString = "https://site.api.espn.com/apis/site/v2/sports/soccer/\(rawValue)/scoreboard"
        if let dateString {
            urlString += "?dates=\(dateString)"
        }
        return URL(string: urlString)
    }
}

enum MatchPhase: String, Codable, Sendable, Hashable {
    case live
    case upcoming
    case finished
}

struct MatchEventDetail: Identifiable, Hashable, Sendable {
    let id: String
    let minute: String
    let playerName: String
    let isHome: Bool
    let isGoal: Bool
    let isPenalty: Bool
    let isOwnGoal: Bool
    let isRedCard: Bool

    var formattedLabel: String {
        var suffix = ""
        if isPenalty { suffix = " (P)" }
        else if isOwnGoal { suffix = " (KK)" }
        return "\(minute) \(playerName)\(suffix)"
    }
}

struct FootballMatch: Identifiable, Hashable, Sendable {
    let id: String
    let league: LeagueID
    let date: Date
    let phase: MatchPhase
    let statusDisplay: String
    let homeTeam: String
    let awayTeam: String
    let homeLogoURL: URL?
    let awayLogoURL: URL?
    let homeScore: Int?
    let awayScore: Int?
    let events: [MatchEventDetail]
    let summaryURL: URL?
    let highlightsURL: URL?
    let headline: String?
    let importanceScore: Int
    let isFavoriteMatch: Bool

    var isLive: Bool { phase == .live }
    var isFinished: Bool { phase == .finished }
    var isUpcoming: Bool { phase == .upcoming }
}

struct F1DriverResult: Identifiable, Hashable, Sendable {
    let id: String
    let position: Int
    let name: String
    let country: String
}

struct F1Session: Identifiable, Hashable, Sendable {
    let id: String
    let grandPrixName: String
    let circuitName: String
    let sessionCode: String
    let sessionTurkishName: String
    let date: Date
    let phase: MatchPhase
    let statusDisplay: String
    let topDrivers: [F1DriverResult]
    let summaryURL: URL?
    let highlightsURL: URL?
}

enum WidgetTab: String, CaseIterable, Identifiable {
    case overview = "Özet"
    case live = "Canlı"
    case today = "Bugün"
    case yesterday = "Dün"
    case f1 = "F1"

    var id: String { rawValue }
}

enum WidgetWindowLevelMode: String, Codable, CaseIterable, Identifiable {
    case desktopPinned = "Masaüstüne Sabit"
    case floatingOnTop = "Her Zaman Üstte"
    case normalWindow = "Normal Pencere"

    var id: String { rawValue }
}

enum WidgetThemeMode: String, Codable, CaseIterable, Identifiable {
    case autoWallpaper = "Duvar Kağıdı Uyumlu"
    case darkGlass = "Koyu Cam"
    case lightGlass = "Açık Cam"

    var id: String { rawValue }
}
