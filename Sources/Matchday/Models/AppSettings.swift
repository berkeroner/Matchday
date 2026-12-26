import Foundation
import SwiftUI

@MainActor
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    private let defaults = UserDefaults.standard

    private enum Keys {
        static let enabledLeagues = "skormasa.enabledLeagues"
        static let favoriteTeams = "skormasa.favoriteTeams"
        static let windowLevelMode = "skormasa.windowLevelMode"
        static let themeMode = "skormasa.themeMode"
        static let glassOpacity = "skormasa.glassOpacity"
        static let compactMode = "skormasa.compactMode"
        static let widgetOriginX = "skormasa.widgetOriginX"
        static let widgetOriginY = "skormasa.widgetOriginY"
        static let widgetWidth = "skormasa.widgetWidth"
        static let widgetHeight = "skormasa.widgetHeight"
    }

    @Published var enabledLeagues: Set<LeagueID> {
        didSet { saveLeagues() }
    }

    @Published var favoriteTeamsText: String {
        didSet { defaults.set(favoriteTeamsText, forKey: Keys.favoriteTeams) }
    }

    @Published var windowLevelMode: WidgetWindowLevelMode {
        didSet {
            defaults.set(windowLevelMode.rawValue, forKey: Keys.windowLevelMode)
            NotificationCenter.default.post(name: .widgetWindowConfigChanged, object: nil)
        }
    }

    @Published var themeMode: WidgetThemeMode {
        didSet { defaults.set(themeMode.rawValue, forKey: Keys.themeMode) }
    }

    @Published var glassOpacity: Double {
        didSet { defaults.set(glassOpacity, forKey: Keys.glassOpacity) }
    }

    @Published var compactMode: Bool {
        didSet {
            defaults.set(compactMode, forKey: Keys.compactMode)
            NotificationCenter.default.post(name: .widgetCompactPresetChanged, object: nil)
        }
    }

    @Published var launchAtLoginEnabled: Bool = false

    var favoriteTeams: [String] {
        favoriteTeamsText
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { !$0.isEmpty }
    }

    private init() {
        if let saved = defaults.stringArray(forKey: Keys.enabledLeagues) {
            let parsed = Set(saved.compactMap { LeagueID(rawValue: $0) })
            self.enabledLeagues = parsed.isEmpty ? Set(LeagueID.allCases) : parsed
        } else {
            self.enabledLeagues = Set(LeagueID.allCases)
        }

        self.favoriteTeamsText = defaults.string(forKey: Keys.favoriteTeams)
            ?? "Galatasaray, Fenerbahçe, Beşiktaş, Trabzonspor, Türkiye, Turkey"

        if let rawLevel = defaults.string(forKey: Keys.windowLevelMode),
           let parsedLevel = WidgetWindowLevelMode(rawValue: rawLevel) {
            self.windowLevelMode = parsedLevel
        } else {
            self.windowLevelMode = .desktopPinned
        }

        if let rawTheme = defaults.string(forKey: Keys.themeMode),
           let parsedTheme = WidgetThemeMode(rawValue: rawTheme) {
            self.themeMode = parsedTheme
        } else {
            self.themeMode = .autoWallpaper
        }

        let storedOpacity = defaults.object(forKey: Keys.glassOpacity) as? Double
        self.glassOpacity = storedOpacity ?? 0.62

        self.compactMode = defaults.bool(forKey: Keys.compactMode)
        self.launchAtLoginEnabled = LaunchAgentManager.isInstalled()
    }

    func toggleLeague(_ league: LeagueID) {
        if enabledLeagues.contains(league) {
            if enabledLeagues.count > 1 {
                enabledLeagues.remove(league)
            }
        } else {
            enabledLeagues.insert(league)
        }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        if enabled {
            LaunchAgentManager.install()
        } else {
            LaunchAgentManager.uninstall()
        }
        launchAtLoginEnabled = LaunchAgentManager.isInstalled()
    }

    func saveWidgetFrame(_ frame: NSRect) {
        defaults.set(frame.origin.x, forKey: Keys.widgetOriginX)
        defaults.set(frame.origin.y, forKey: Keys.widgetOriginY)
        defaults.set(frame.size.width, forKey: Keys.widgetWidth)
        defaults.set(frame.size.height, forKey: Keys.widgetHeight)
    }

    func savedWidgetFrame() -> NSRect? {
        guard defaults.object(forKey: Keys.widgetOriginX) != nil,
              defaults.object(forKey: Keys.widgetOriginY) != nil else {
            return nil
        }
        let x = defaults.double(forKey: Keys.widgetOriginX)
        let y = defaults.double(forKey: Keys.widgetOriginY)
        let w = defaults.double(forKey: Keys.widgetWidth)
        let h = defaults.double(forKey: Keys.widgetHeight)
        return NSRect(x: x, y: y, width: w >= 300 ? w : 396, height: h >= 280 ? h : 620)
    }

    private func saveLeagues() {
        defaults.set(enabledLeagues.map(\.rawValue), forKey: Keys.enabledLeagues)
    }
}

extension Notification.Name {
    static let widgetWindowConfigChanged = Notification.Name("skormasa.widgetWindowConfigChanged")
    static let widgetCompactPresetChanged = Notification.Name("skormasa.widgetCompactPresetChanged")
    static let widgetRefreshRequested = Notification.Name("skormasa.widgetRefreshRequested")
}
