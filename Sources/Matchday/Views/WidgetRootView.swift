import AppKit
import SwiftUI

struct WidgetRootView: View {
    @ObservedObject var store = SportsDataStore.shared
    @ObservedObject var paletteEngine = WallpaperPaletteEngine.shared
    @ObservedObject var settings = AppSettings.shared

    let onOpenSettings: () -> Void
    let onMoveChanged: () -> Void
    let onMoveEnded: () -> Void
    let onResizeChanged: () -> Void
    let onResizeEnded: () -> Void

    @State private var selectedTab: WidgetTab = .overview
    @State private var isHoveringWidget = false
    @State private var isHoveringResize = false

    private var palette: WallpaperPalette {
        paletteEngine.effectivePalette(for: settings.themeMode)
    }

    private static let turkishDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "tr_TR")
        f.dateFormat = "d MMMM"
        return f
    }()

    private static let turkishWeekdayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "tr_TR")
        f.dateFormat = "EEEE"
        return f
    }()

    private static let timeOnlyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "tr_TR")
        f.dateFormat = "HH:mm"
        return f
    }()

    private let cornerRadius: CGFloat = 28

    var body: some View {
        ZStack {
            // 1. Native macOS behind-window blur
            VisualEffectView(isDark: palette.isDark)

            // 2. Calm, unified wallpaper-tinted frosted slate glaze (Apple Weather aesthetic)
            LinearGradient(
                colors: [
                    palette.surfaceOverlay.opacity(min(0.86, settings.glassOpacity + 0.12)),
                    palette.surfaceOverlay.opacity(settings.glassOpacity * 0.92),
                    palette.dominantTint.opacity(settings.glassOpacity * 0.35)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            // 3. Whisper-soft top Liquid Glass inner reflection
            LinearGradient(
                colors: [
                    Color.white.opacity(palette.isDark ? 0.08 : 0.24),
                    Color.clear
                ],
                startPoint: .top,
                endPoint: .center
            )
            .allowsHitTesting(false)

            // 4. Main Content
            VStack(spacing: 0) {
                heroHeader
                    .padding(.horizontal, 20)
                    .padding(.top, 17)
                    .padding(.bottom, 12)
                    .contentShape(Rectangle())
                    .gesture(moveDragGesture)

                tabStrip
                    .padding(.horizontal, 18)
                    .padding(.bottom, 10)

                Rectangle()
                    .fill(palette.primaryText.opacity(0.08))
                    .frame(height: 0.5)
                    .padding(.horizontal, 18)

                contentArea

                footerBar
                    .padding(.horizontal, 18)
                    .padding(.vertical, 9)
                    .contentShape(Rectangle())
                    .gesture(moveDragGesture)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        // Signature Apple Liquid Glass specular rim (brightest at top-left & bottom-right curves)
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        stops: [
                            .init(color: Color.white.opacity(palette.isDark ? 0.38 : 0.85), location: 0.0),
                            .init(color: Color.white.opacity(palette.isDark ? 0.10 : 0.25), location: 0.35),
                            .init(color: Color.white.opacity(palette.isDark ? 0.07 : 0.20), location: 0.68),
                            .init(color: Color.white.opacity(palette.isDark ? 0.26 : 0.65), location: 1.0)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.0
                )
        )
        .shadow(color: Color.black.opacity(palette.isDark ? 0.34 : 0.14), radius: 18, x: 0, y: 10)
        .padding(8)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.18)) {
                isHoveringWidget = hovering
            }
        }
    }

    // MARK: - Apple Weather-Inspired Hero Header

    private var heroHeader: some View {
        HStack(alignment: .top, spacing: 12) {
            // Left: Title + Big Light Display Metric (like "Istanbul ↗" + "6°")
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text("Matchday")
                        .font(.system(size: 16.5, weight: .semibold))
                        .foregroundColor(palette.primaryText)

                    if !store.liveMatches.isEmpty {
                        Circle()
                            .fill(Color(red: 1.0, green: 0.35, blue: 0.33))
                            .frame(width: 6.5, height: 6.5)
                    } else {
                        Image(systemName: "sportscourt.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(palette.primaryText.opacity(0.85))
                    }
                }

                heroPrimaryDisplay
            }

            Spacer()

            // Right: Hover controls OR clean right-aligned summary (like Cloud icon + "Cloudy / H:8° L:6°")
            VStack(alignment: .trailing, spacing: 4) {
                if isHoveringWidget {
                    HStack(spacing: 5) {
                        headerIconButton(
                            systemName: settings.windowLevelMode == .floatingOnTop ? "pin.fill" : "pin",
                            help: settings.windowLevelMode == .floatingOnTop ? "Her zaman üstte (masaüstüne sabitle)" : "Masaüstüne sabit (her zaman üstte yap)",
                            isActive: settings.windowLevelMode == .floatingOnTop
                        ) {
                            settings.windowLevelMode = settings.windowLevelMode == .desktopPinned ? .floatingOnTop : .desktopPinned
                        }

                        headerIconButton(
                            systemName: "arrow.clockwise",
                            help: "Skorları ve duvar kağıdı rengini yenile",
                            isSpinning: store.isLoading
                        ) {
                            paletteEngine.refresh(force: true)
                            Task { await store.refreshAll() }
                        }

                        headerIconButton(
                            systemName: "slider.horizontal.3",
                            help: "Ayarlar",
                            action: onOpenSettings
                        )
                    }
                    .transition(.opacity)
                } else {
                    Image(systemName: rightHeaderSymbol)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(palette.primaryText)
                        .frame(height: 24)
                        .transition(.opacity)
                }

                VStack(alignment: .trailing, spacing: 1.5) {
                    Text(Self.turkishDateFormatter.string(from: Date()))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(palette.primaryText)
                    Text(rightSubtitleSummary)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(palette.secondaryText)
                }
            }
        }
    }

    @ViewBuilder
    private var heroPrimaryDisplay: some View {
        if let topLive = store.liveMatches.first {
            // Featured live match score in clean Apple display weight
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(topLive.homeScore ?? 0)–\(topLive.awayScore ?? 0)")
                    .font(.system(size: 36, weight: .light).monospacedDigit())
                    .foregroundColor(palette.primaryText)
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(abbreviate(topLive.homeTeam)) – \(abbreviate(topLive.awayTeam))")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(palette.primaryText.opacity(0.9))
                        .lineLimit(1)
                    Text("Canlı · \(topLive.statusDisplay)")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(Color(red: 1.0, green: 0.45, blue: 0.42))
                }
            }
        } else {
            // Clean big count of today's matches (or yesterday's when today is quiet)
            let count = store.todayMatches.isEmpty ? store.yesterdayMatches.count : store.todayMatches.count
            let label = store.todayMatches.isEmpty ? "Son Skor" : "Bugün Maç"
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text("\(count)")
                    .font(.system(size: 38, weight: .light).monospacedDigit())
                    .foregroundColor(palette.primaryText)
                Text(label)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(palette.secondaryText)
            }
        }
    }

    private var rightHeaderSymbol: String {
        if !store.liveMatches.isEmpty { return "dot.radiowaves.left.and.right" }
        if !store.todayMatches.isEmpty { return "calendar" }
        return "trophy.fill"
    }

    private var rightSubtitleSummary: String {
        let liveCount = store.liveMatches.count
        let todayCount = store.todayMatches.count
        if liveCount > 0 {
            return "Canlı:\(liveCount)  Bugün:\(todayCount)"
        }
        return Self.turkishWeekdayFormatter.string(from: Date()).capitalized
    }

    private func abbreviate(_ name: String) -> String {
        if name.count <= 10 { return name }
        return String(name.prefix(9)) + "…"
    }

    private func headerIconButton(
        systemName: String,
        help: String,
        isActive: Bool = false,
        isSpinning: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(isActive ? palette.primaryText : palette.primaryText.opacity(0.76))
                .rotationEffect(.degrees(isSpinning ? 360 : 0))
                .animation(isSpinning ? .linear(duration: 0.85).repeatForever(autoreverses: false) : .default, value: isSpinning)
                .frame(width: 24, height: 24)
                .background(palette.primaryText.opacity(isActive ? 0.18 : 0.08))
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
        .help(help)
    }

    // MARK: - Minimalist Frosted Tab Strip

    private var tabStrip: some View {
        HStack(spacing: 4) {
            ForEach(WidgetTab.allCases) { tab in
                let isSelected = selectedTab == tab
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        selectedTab = tab
                    }
                } label: {
                    HStack(spacing: 4) {
                        if tab == .live && !store.liveMatches.isEmpty {
                            Circle()
                                .fill(Color(red: 1.0, green: 0.36, blue: 0.34))
                                .frame(width: 5, height: 5)
                        }
                        Text(tabTitle(tab))
                            .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
                            .foregroundColor(isSelected ? palette.primaryText : palette.secondaryText)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5.5)
                    .background(
                        Capsule()
                            .fill(isSelected ? palette.primaryText.opacity(palette.isDark ? 0.15 : 0.10) : Color.clear)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func tabTitle(_ tab: WidgetTab) -> String {
        switch tab {
        case .live:
            return store.liveMatches.isEmpty ? "Canlı" : "Canlı \(store.liveMatches.count)"
        default:
            return tab.rawValue
        }
    }

    // MARK: - Scrollable Open-Air Content

    private var contentArea: some View {
        ScrollView(.vertical, showsIndicators: false) {
            LazyVStack(alignment: .leading, spacing: 2) {
                if let err = store.errorMessage, store.todayMatches.isEmpty && store.yesterdayMatches.isEmpty {
                    emptyStateView(icon: "wifi.exclamationmark", title: "Bağlantı Sorunu", subtitle: err)
                } else if store.isLoading && store.todayMatches.isEmpty && store.yesterdayMatches.isEmpty {
                    HStack(spacing: 8) {
                        ProgressView()
                            .scaleEffect(0.7)
                        Text("Yükleniyor...")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(palette.secondaryText)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 32)
                } else {
                    switch selectedTab {
                    case .overview:
                        overviewContent
                    case .live:
                        liveContent
                    case .today:
                        todayContent
                    case .yesterday:
                        yesterdayContent
                    case .f1:
                        f1Content
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)
            .padding(.bottom, 6)
        }
    }

    @ViewBuilder
    private var overviewContent: some View {
        if !store.liveMatches.isEmpty {
            sectionTitle("Canlı", count: store.liveMatches.count)
            matchList(Array(store.liveMatches.prefix(5)), showDateBadge: false)
        }

        let nonLiveToday = store.todayMatches.filter { !$0.isLive }
        if !nonLiveToday.isEmpty {
            sectionTitle("Bugün", count: nonLiveToday.count)
            matchList(Array(nonLiveToday.prefix(5)), showDateBadge: false)
        } else if store.liveMatches.isEmpty {
            sectionTitle("Bugün", count: 0)
            emptyInlineText("Seçili liglerde bugün maç yok.")
        }

        sectionTitle(
            store.yesterdayFallbackMode ? "Son Önemli Skorlar" : "Dünün Önemli Skorları",
            count: store.yesterdayMatches.count
        )
        if store.yesterdayMatches.isEmpty {
            emptyInlineText("Önceki gün oynanan maç bulunamadı.")
        } else {
            matchList(Array(store.yesterdayMatches.prefix(5)), showDateBadge: store.yesterdayFallbackMode)
        }

        if settings.enabledLeagues.contains(.formula1), let latestF1 = store.f1Sessions.first {
            sectionTitle("Formula 1", count: nil)
            F1SessionCardView(session: latestF1, palette: palette)
                .padding(.top, 2)
        }
    }

    @ViewBuilder
    private var liveContent: some View {
        if store.liveMatches.isEmpty {
            emptyStateView(
                icon: "dot.radiowaves.left.and.right",
                title: "Şu an canlı maç yok",
                subtitle: "Maç başladığında 45 sn'de bir otomatik güncellenir."
            )
        } else {
            matchList(store.liveMatches, showDateBadge: false)
        }
    }

    @ViewBuilder
    private var todayContent: some View {
        if store.todayMatches.isEmpty {
            emptyStateView(
                icon: "calendar",
                title: "Bugün maç görünmüyor",
                subtitle: "Seçili liglerde bugün karşılaşma yok."
            )
        } else {
            matchList(store.todayMatches, showDateBadge: false)
        }
    }

    @ViewBuilder
    private var yesterdayContent: some View {
        if store.yesterdayFallbackMode && !store.yesterdayMatches.isEmpty {
            Text("Dün maç oynanmadığı için en son tamamlanan önemli maçlar listeleniyor.")
                .font(.system(size: 11, weight: .regular))
                .foregroundColor(palette.secondaryText)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
        }

        if store.yesterdayMatches.isEmpty {
            emptyStateView(
                icon: "clock",
                title: "Kayıtlı maç skoru yok",
                subtitle: "Yakın tarihli tamamlanan maç bulunamadı."
            )
        } else {
            matchList(store.yesterdayMatches, showDateBadge: store.yesterdayFallbackMode)
        }
    }

    @ViewBuilder
    private var f1Content: some View {
        if store.f1Sessions.isEmpty {
            emptyStateView(
                icon: "flag.checkered",
                title: "F1 verisi yok",
                subtitle: "Yarış hafta sonu verileri burada görünür."
            )
        } else {
            ForEach(store.f1Sessions) { session in
                F1SessionCardView(session: session, palette: palette)
                    .padding(.vertical, 3)
            }
        }
    }

    private func matchList(_ matches: [FootballMatch], showDateBadge: Bool) -> some View {
        ForEach(Array(matches.enumerated()), id: \.element.id) { index, match in
            MatchRowView(match: match, palette: palette, showDateBadge: showDateBadge)
            if index < matches.count - 1 {
                Rectangle()
                    .fill(palette.primaryText.opacity(0.07))
                    .frame(height: 0.5)
                    .padding(.horizontal, 10)
            }
        }
    }

    private func sectionTitle(_ title: String, count: Int?) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(palette.secondaryText)
            Spacer()
            if let count, count > 0 {
                Text("\(count)")
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .foregroundColor(palette.secondaryText.opacity(0.7))
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 10)
        .padding(.bottom, 3)
    }

    private func emptyInlineText(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundColor(palette.secondaryText)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
    }

    private func emptyStateView(icon: String, title: String, subtitle: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 19, weight: .light))
                .foregroundColor(palette.secondaryText)
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(palette.primaryText)
            Text(subtitle)
                .font(.system(size: 11.5))
                .foregroundColor(palette.secondaryText)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal, 16)
    }

    // MARK: - Quiet Footer

    private var footerBar: some View {
        HStack(spacing: 8) {
            if let updated = store.lastUpdated {
                Text("Güncellendi \(Self.timeOnlyFormatter.string(from: updated))")
                    .font(.system(size: 10, weight: .regular).monospacedDigit())
                    .foregroundColor(palette.secondaryText.opacity(0.72))
            }

            Spacer()

            if isHoveringWidget {
                Text("Başlıktan sürükle · Detay için maça tıkla")
                    .font(.system(size: 10, weight: .regular))
                    .foregroundColor(palette.secondaryText.opacity(0.65))
                    .lineLimit(1)
                    .transition(.opacity)
            }

            ResizeGripView(
                color: isHoveringResize
                    ? palette.primaryText.opacity(0.85)
                    : palette.secondaryText.opacity(isHoveringWidget ? 0.55 : 0.22)
            )
            .frame(width: 13, height: 13)
            .contentShape(Rectangle().inset(by: -6))
            .onHover { hovering in
                isHoveringResize = hovering
            }
            .gesture(
                DragGesture(minimumDistance: 1)
                    .onChanged { _ in
                        onResizeChanged()
                    }
                    .onEnded { _ in
                        onResizeEnded()
                    }
            )
            .help("Sürükleyerek widget boyutunu ayarla")
        }
    }

    private var moveDragGesture: some Gesture {
        DragGesture(minimumDistance: 3)
            .onChanged { _ in
                onMoveChanged()
            }
            .onEnded { _ in
                onMoveEnded()
            }
    }
}

private struct ResizeGripView: View {
    let color: Color

    var body: some View {
        Canvas { ctx, size in
            var path = Path()
            let offsets: [CGFloat] = [3, 6.5, 10]
            for offset in offsets {
                path.move(to: CGPoint(x: size.width - offset, y: size.height - 1))
                path.addLine(to: CGPoint(x: size.width - 1, y: size.height - offset))
            }
            ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 1.15, lineCap: .round))
        }
    }
}
