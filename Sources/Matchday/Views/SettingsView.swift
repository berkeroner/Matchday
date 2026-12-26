import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings = AppSettings.shared
    @ObservedObject var paletteEngine = WallpaperPaletteEngine.shared
    @ObservedObject var store = SportsDataStore.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Header
                HStack {
                    Image(systemName: "sportscourt.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(paletteEngine.detectedPalette.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Matchday Ayarları")
                            .font(.title3.bold())
                        Text("Masaüstü widget görünümü, ligler ve otomatik başlatma")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }

                Divider()

                // Appearance & Wallpaper Sync
                GroupBox("Duvar Kağıdı & Görünüm") {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Renk Teması")
                            Spacer()
                            Picker("", selection: $settings.themeMode) {
                                ForEach(WidgetThemeMode.allCases) { mode in
                                    Text(mode.rawValue).tag(mode)
                                }
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 280)
                        }

                        HStack {
                            Text("Cam Yoğunluğu")
                            Slider(value: $settings.glassOpacity, in: 0.25...0.90, step: 0.05)
                            Text("\(Int(settings.glassOpacity * 100))%")
                                .font(.caption.monospacedDigit())
                                .frame(width: 38, alignment: .trailing)
                        }

                        HStack(spacing: 10) {
                            Text("Algılanan Duvar Kağıdı:")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            HStack(spacing: 4) {
                                swatch(paletteEngine.detectedPalette.dominantTint)
                                swatch(paletteEngine.detectedPalette.accent)
                                swatch(paletteEngine.detectedPalette.secondaryAccent)
                            }
                            Text(paletteEngine.detectedPalette.sourceName)
                                .font(.caption.weight(.medium))
                                .lineLimit(1)
                            Spacer()
                            Button("Yeniden Tara") {
                                paletteEngine.refresh(force: true)
                            }
                            .controlSize(.small)
                        }
                    }
                    .padding(6)
                }

                // Window Behavior & Launch at Login
                GroupBox("Widget Davranışı") {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Pencere Konumu")
                            Spacer()
                            Picker("", selection: $settings.windowLevelMode) {
                                ForEach(WidgetWindowLevelMode.allCases) { mode in
                                    Text(mode.rawValue).tag(mode)
                                }
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 280)
                        }

                        Toggle(isOn: Binding(
                            get: { settings.launchAtLoginEnabled },
                            set: { settings.setLaunchAtLogin($0) }
                        )) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Bilgisayar açıldığında otomatik başlat")
                                Text("macOS LaunchAgent üzerinden oturum açılışında widget'ı başlatır.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(6)
                }

                // Favorite Teams
                GroupBox("Favori Takımlar (En Üstte Öne Çıkarılır)") {
                    VStack(alignment: .leading, spacing: 6) {
                        TextField("Galatasaray, Fenerbahçe, Beşiktaş, Türkiye...", text: $settings.favoriteTeamsText)
                            .textFieldStyle(.roundedBorder)
                        Text("Virgülle ayırarak istediğin takımları yazabilirsin.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(6)
                }

                // Leagues
                GroupBox("Takip Edilen Ligler ve Sporlar") {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(SportCategory.allCases, id: \.self) { category in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(category.rawValue)
                                    .font(.caption.bold())
                                    .foregroundStyle(.secondary)

                                let leagues = LeagueID.allCases.filter { $0.category == category }
                                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 6) {
                                    ForEach(leagues) { league in
                                        Toggle(league.displayName, isOn: Binding(
                                            get: { settings.enabledLeagues.contains(league) },
                                            set: { _ in
                                                settings.toggleLeague(league)
                                                Task { await store.refreshAll() }
                                            }
                                        ))
                                        .toggleStyle(.checkbox)
                                    }
                                }
                            }
                        }
                    }
                    .padding(6)
                }

                HStack {
                    Spacer()
                    Button("Skorları Şimdi Güncelle") {
                        Task { await store.refreshAll() }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding(18)
        }
        .frame(width: 480, height: 590)
    }

    private func swatch(_ color: Color) -> some View {
        Circle()
            .fill(color)
            .frame(width: 12, height: 12)
            .overlay(Circle().stroke(Color.primary.opacity(0.25), lineWidth: 0.6))
    }
}
