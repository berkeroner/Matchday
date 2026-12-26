import AppKit
import SwiftUI

struct TeamBadgeView: View {
    let name: String
    let url: URL?
    let palette: WallpaperPalette
    var size: CGFloat = 18

    var body: some View {
        Group {
            if let url {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let img):
                        img.resizable()
                            .scaledToFit()
                    default:
                        fallbackCircle
                    }
                }
            } else {
                fallbackCircle
            }
        }
        .frame(width: size, height: size)
    }

    private var fallbackCircle: some View {
        let initials = String(name.prefix(2)).uppercased()
        return ZStack {
            Circle()
                .fill(palette.cardHoverBackground)
            Text(initials)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundColor(palette.primaryText)
        }
    }
}

struct MatchRowView: View {
    let match: FootballMatch
    let palette: WallpaperPalette
    var showDateBadge: Bool = false

    @State private var isExpanded = false
    @State private var isHovering = false

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "tr_TR")
        f.dateFormat = "HH:mm"
        return f
    }()

    private static let shortDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "tr_TR")
        f.dateFormat = "d MMM"
        return f
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Subtle meta row (Apple Weather-style muted caption)
            HStack(spacing: 6) {
                if match.isFavoriteMatch {
                    Image(systemName: "star.fill")
                        .font(.system(size: 8.5))
                        .foregroundColor(palette.primaryText.opacity(0.82))
                }

                Text(match.league.shortName)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(palette.secondaryText)

                if showDateBadge {
                    Text("· \(Self.shortDateFormatter.string(from: match.date))")
                        .font(.system(size: 10.5, weight: .regular))
                        .foregroundColor(palette.secondaryText.opacity(0.85))
                }

                Spacer()

                if match.isFinished, let yt = match.highlightsURL {
                    Button {
                        NSWorkspace.shared.open(yt)
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "play.fill")
                                .font(.system(size: 7.5))
                            Text("Özet")
                                .font(.system(size: 10, weight: .medium))
                        }
                        .foregroundColor(palette.primaryText.opacity(isHovering ? 0.95 : 0.72))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(palette.primaryText.opacity(isHovering ? 0.14 : 0.08))
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .help("YouTube'da maç özetini aç")
                }

                statusLabel
            }

            // Main clean scoreboard row (no clunky boxes)
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Text(match.homeTeam)
                        .font(.system(size: 13.5, weight: homeWon ? .semibold : .regular))
                        .foregroundColor(palette.primaryText)
                        .lineLimit(1)
                        .multilineTextAlignment(.trailing)
                    TeamBadgeView(name: match.homeTeam, url: match.homeLogoURL, palette: palette, size: 18)
                }
                .frame(maxWidth: .infinity, alignment: .trailing)

                centerScoreDisplay
                    .frame(minWidth: 52)

                HStack(spacing: 6) {
                    TeamBadgeView(name: match.awayTeam, url: match.awayLogoURL, palette: palette, size: 18)
                    Text(match.awayTeam)
                        .font(.system(size: 13.5, weight: awayWon ? .semibold : .regular))
                        .foregroundColor(palette.primaryText)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            // Expandable details drawer (scorers, headline, clean frosted buttons)
            if isExpanded {
                VStack(alignment: .leading, spacing: 8) {
                    if !match.events.isEmpty {
                        HStack(alignment: .top, spacing: 10) {
                            VStack(alignment: .trailing, spacing: 2.5) {
                                ForEach(match.events.filter(\.isHome)) { ev in
                                    eventLabel(ev)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .trailing)

                            VStack(alignment: .leading, spacing: 2.5) {
                                ForEach(match.events.filter { !$0.isHome }) { ev in
                                    eventLabel(ev)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    } else if let headline = match.headline, !headline.isEmpty {
                        Text(headline)
                            .font(.system(size: 11, weight: .regular))
                            .foregroundColor(palette.secondaryText)
                            .lineLimit(2)
                    }

                    HStack(spacing: 8) {
                        if let yt = match.highlightsURL {
                            Button {
                                NSWorkspace.shared.open(yt)
                            } label: {
                                Label("YouTube Özet", systemImage: "play.fill")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(palette.primaryText)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(palette.primaryText.opacity(0.14))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }

                        if let summary = match.summaryURL {
                            Button {
                                NSWorkspace.shared.open(summary)
                            } label: {
                                Label("Maç Raporu", systemImage: "arrow.up.right")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(palette.primaryText.opacity(0.85))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(palette.primaryText.opacity(0.08))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                        Spacer()
                    }
                }
                .padding(.top, 4)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(isHovering || isExpanded ? palette.cardHoverBackground : Color.clear)
        )
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.2)) {
                isExpanded.toggle()
            }
        }
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.14)) {
                isHovering = hovering
            }
        }
    }

    private var homeWon: Bool {
        guard let h = match.homeScore, let a = match.awayScore else { return false }
        return h > a
    }

    private var awayWon: Bool {
        guard let h = match.homeScore, let a = match.awayScore else { return false }
        return a > h
    }

    @ViewBuilder
    private var centerScoreDisplay: some View {
        if match.isUpcoming {
            Text(Self.timeFormatter.string(from: match.date))
                .font(.system(size: 13.5, weight: .medium).monospacedDigit())
                .foregroundColor(palette.primaryText.opacity(0.88))
        } else {
            let hs = match.homeScore.map(String.init) ?? "-"
            let as_ = match.awayScore.map(String.init) ?? "-"
            Text("\(hs) – \(as_)")
                .font(.system(size: 15.5, weight: .semibold).monospacedDigit())
                .foregroundColor(palette.primaryText)
        }
    }

    @ViewBuilder
    private var statusLabel: some View {
        switch match.phase {
        case .live:
            HStack(spacing: 4) {
                Circle()
                    .fill(Color(red: 1.0, green: 0.36, blue: 0.34))
                    .frame(width: 5.5, height: 5.5)
                Text(match.statusDisplay)
                    .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                    .foregroundColor(Color(red: 1.0, green: 0.45, blue: 0.42))
            }
        case .finished:
            Text(match.statusDisplay)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundColor(palette.secondaryText)
        case .upcoming:
            Text(relativeCountdown(to: match.date))
                .font(.system(size: 10.5, weight: .regular))
                .foregroundColor(palette.secondaryText)
        }
    }

    private func eventLabel(_ ev: MatchEventDetail) -> some View {
        HStack(spacing: 3) {
            if ev.isRedCard {
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(Color(red: 0.95, green: 0.30, blue: 0.28))
                    .frame(width: 5.5, height: 7.5)
            } else {
                Image(systemName: "soccerball")
                    .font(.system(size: 8))
                    .foregroundColor(palette.secondaryText)
            }
            Text(ev.formattedLabel)
                .font(.system(size: 10.5, weight: .regular))
                .foregroundColor(palette.secondaryText)
                .lineLimit(1)
        }
    }

    private func relativeCountdown(to date: Date) -> String {
        let diff = Int(date.timeIntervalSinceNow)
        if diff <= 0 { return "Başlıyor" }
        let hours = diff / 3600
        let mins = (diff % 3600) / 60
        if hours >= 24 {
            return Self.shortDateFormatter.string(from: date)
        } else if hours > 0 {
            return "\(hours)s \(mins)dk"
        } else {
            return "\(max(1, mins))dk"
        }
    }
}

struct F1SessionCardView: View {
    let session: F1Session
    let palette: WallpaperPalette

    @State private var isHovering = false

    private static let dateTimeFmt: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "tr_TR")
        f.dateFormat = "d MMM · HH:mm"
        return f
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("Formula 1 · \(session.sessionTurkishName)")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(palette.secondaryText)

                Spacer()

                Text(Self.dateTimeFmt.string(from: session.date))
                    .font(.system(size: 10.5, weight: .regular))
                    .foregroundColor(palette.secondaryText)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(session.grandPrixName)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(palette.primaryText)
                    .lineLimit(1)
                Text(session.circuitName)
                    .font(.system(size: 11.5, weight: .regular))
                    .foregroundColor(palette.secondaryText)
            }

            if !session.topDrivers.isEmpty {
                HStack(spacing: 10) {
                    ForEach(session.topDrivers) { driver in
                        VStack(alignment: .leading, spacing: 2) {
                            Text("P\(driver.position)")
                                .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                                .foregroundColor(palette.secondaryText)
                            Text(shortDriverName(driver.name))
                                .font(.system(size: 12.5, weight: driver.position == 1 ? .semibold : .medium))
                                .foregroundColor(palette.primaryText)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.top, 2)
            }

            HStack(spacing: 8) {
                if let yt = session.highlightsURL {
                    Button {
                        NSWorkspace.shared.open(yt)
                    } label: {
                        Label("Özet", systemImage: "play.fill")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(palette.primaryText)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(palette.primaryText.opacity(0.12))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }

                if let summary = session.summaryURL {
                    Button {
                        NSWorkspace.shared.open(summary)
                    } label: {
                        Label("Sonuçlar", systemImage: "arrow.up.right")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(palette.primaryText.opacity(0.85))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(palette.primaryText.opacity(0.07))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
            .padding(.top, 2)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(isHovering ? palette.cardHoverBackground : palette.cardBackground.opacity(0.65))
        )
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.14)) {
                isHovering = hovering
            }
        }
    }

    private func shortDriverName(_ full: String) -> String {
        let parts = full.split(separator: " ")
        guard parts.count >= 2, let firstInitial = parts.first?.first else { return full }
        return "\(firstInitial). \(parts.last ?? "")"
    }
}
