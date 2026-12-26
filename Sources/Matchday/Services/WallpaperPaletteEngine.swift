import AppKit
import CoreGraphics
import ImageIO
import SwiftUI

struct WallpaperPalette: Equatable {
    let isDark: Bool
    let dominantTint: Color
    let accent: Color
    let secondaryAccent: Color
    let surfaceOverlay: Color
    let cardBackground: Color
    let cardHoverBackground: Color
    let primaryText: Color
    let secondaryText: Color
    let borderHighlight: Color
    let sourceName: String

    static let fallbackDark = WallpaperPalette(
        isDark: true,
        dominantTint: Color(red: 0.14, green: 0.16, blue: 0.21),
        accent: Color.white.opacity(0.92),
        secondaryAccent: Color(red: 0.62, green: 0.72, blue: 0.88),
        surfaceOverlay: Color(red: 0.13, green: 0.15, blue: 0.19),
        cardBackground: Color.white.opacity(0.06),
        cardHoverBackground: Color.white.opacity(0.11),
        primaryText: Color.white.opacity(0.96),
        secondaryText: Color.white.opacity(0.56),
        borderHighlight: Color.white.opacity(0.32),
        sourceName: "Varsayılan Koyu"
    )

    static let fallbackLight = WallpaperPalette(
        isDark: false,
        dominantTint: Color(red: 0.90, green: 0.92, blue: 0.95),
        accent: Color.black.opacity(0.86),
        secondaryAccent: Color(red: 0.24, green: 0.34, blue: 0.52),
        surfaceOverlay: Color(red: 0.95, green: 0.96, blue: 0.98),
        cardBackground: Color.black.opacity(0.045),
        cardHoverBackground: Color.black.opacity(0.085),
        primaryText: Color.black.opacity(0.90),
        secondaryText: Color.black.opacity(0.52),
        borderHighlight: Color.white.opacity(0.75),
        sourceName: "Varsayılan Açık"
    )
}

@MainActor
final class WallpaperPaletteEngine: ObservableObject {
    static let shared = WallpaperPaletteEngine()

    @Published private(set) var detectedPalette: WallpaperPalette = .fallbackDark
    @Published private(set) var lastWallpaperURL: URL?

    private var lastWallpaperMtime: Date?
    private var pollTimer: Timer?
    private var observers: [NSObjectProtocol] = []

    private init() {
        refresh(force: true)
        startMonitoring()
    }

    func effectivePalette(for mode: WidgetThemeMode) -> WallpaperPalette {
        switch mode {
        case .autoWallpaper:
            return detectedPalette
        case .darkGlass:
            return WallpaperPalette(
                isDark: true,
                dominantTint: detectedPalette.dominantTint,
                accent: adjustedSubtleAccent(detectedPalette.accent, forDark: true),
                secondaryAccent: adjustedSubtleAccent(detectedPalette.secondaryAccent, forDark: true),
                surfaceOverlay: Color(red: 0.12, green: 0.14, blue: 0.18),
                cardBackground: Color.white.opacity(0.065),
                cardHoverBackground: Color.white.opacity(0.115),
                primaryText: Color.white.opacity(0.96),
                secondaryText: Color.white.opacity(0.56),
                borderHighlight: Color.white.opacity(0.30),
                sourceName: "\(detectedPalette.sourceName) (Koyu)"
            )
        case .lightGlass:
            return WallpaperPalette(
                isDark: false,
                dominantTint: detectedPalette.dominantTint,
                accent: adjustedSubtleAccent(detectedPalette.accent, forDark: false),
                secondaryAccent: adjustedSubtleAccent(detectedPalette.secondaryAccent, forDark: false),
                surfaceOverlay: Color(red: 0.95, green: 0.96, blue: 0.98),
                cardBackground: Color.black.opacity(0.045),
                cardHoverBackground: Color.black.opacity(0.085),
                primaryText: Color.black.opacity(0.90),
                secondaryText: Color.black.opacity(0.52),
                borderHighlight: Color.white.opacity(0.76),
                sourceName: "\(detectedPalette.sourceName) (Açık)"
            )
        }
    }

    func refresh(force: Bool = false, preferredScreen: NSScreen? = nil) {
        let screen = preferredScreen ?? NSScreen.main ?? NSScreen.screens.first
        guard let screen else { return }

        let url = NSWorkspace.shared.desktopImageURL(for: screen)
        let mtime = url.flatMap { try? FileManager.default.attributesOfItem(atPath: $0.path)[.modificationDate] as? Date }

        if !force && url == lastWallpaperURL && mtime == lastWallpaperMtime {
            return
        }

        lastWallpaperURL = url
        lastWallpaperMtime = mtime

        if let url, let extracted = extractPalette(from: url) {
            withAnimation(.easeInOut(duration: 0.45)) {
                self.detectedPalette = extracted
            }
        } else {
            let systemDark = NSApp?.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            self.detectedPalette = systemDark ? .fallbackDark : .fallbackLight
        }
    }

    private func startMonitoring() {
        let wsCenter = NSWorkspace.shared.notificationCenter
        observers.append(
            wsCenter.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.refresh(force: false) }
            }
        )
        observers.append(
            wsCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.refresh(force: true) }
            }
        )
        observers.append(
            NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.refresh(force: true) }
            }
        )
        observers.append(
            DistributedNotificationCenter.default().addObserver(
                forName: Notification.Name("AppleInterfaceThemeChangedNotification"),
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in self?.refresh(force: true) }
            }
        )

        pollTimer = Timer.scheduledTimer(withTimeInterval: 15.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refresh(force: false)
            }
        }
    }

    private func extractPalette(from url: URL) -> WallpaperPalette? {
        var targetURL = url
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
            if let firstImage = (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil))?
                .first(where: { ["jpg", "jpeg", "png", "heic", "webp", "tiff"].contains($0.pathExtension.lowercased()) }) {
                targetURL = firstImage
            } else {
                return nil
            }
        }

        guard let cgImage = loadDownsampledImage(from: targetURL, maxPixelSize: 96) else {
            return nil
        }

        let width = 48
        let height = 48
        let bytesPerPixel = 4
        let bytesPerRow = width * bytesPerPixel
        var rawBytes = [UInt8](repeating: 0, count: height * bytesPerRow)

        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                  data: &rawBytes,
                  width: width,
                  height: height,
                  bitsPerComponent: 8,
                  bytesPerRow: bytesPerRow,
                  space: colorSpace,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else {
            return nil
        }

        ctx.interpolationQuality = .medium
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        var sumR: Double = 0
        var sumG: Double = 0
        var sumB: Double = 0
        var sumLum: Double = 0
        let totalPixels = Double(width * height)

        struct HueBucket {
            var weight: Double = 0
            var rSum: Double = 0
            var gSum: Double = 0
            var bSum: Double = 0
        }

        let bucketCount = 18
        var buckets = Array(repeating: HueBucket(), count: bucketCount)

        for i in stride(from: 0, to: rawBytes.count, by: 4) {
            let r = Double(rawBytes[i]) / 255.0
            let g = Double(rawBytes[i + 1]) / 255.0
            let b = Double(rawBytes[i + 2]) / 255.0

            sumR += r
            sumG += g
            sumB += b
            let lum = 0.299 * r + 0.587 * g + 0.114 * b
            sumLum += lum

            let (h, s, v) = rgbToHSV(r: r, g: g, b: b)
            if s > 0.12 && v > 0.12 && v < 0.96 {
                let idx = min(bucketCount - 1, Int(h * Double(bucketCount)))
                let weight = s * max(0.25, v)
                buckets[idx].weight += weight
                buckets[idx].rSum += r * weight
                buckets[idx].gSum += g * weight
                buckets[idx].bSum += b * weight
            }
        }

        let avgR = sumR / totalPixels
        let avgG = sumG / totalPixels
        let avgB = sumB / totalPixels
        let avgLum = sumLum / totalPixels
        let isDark = avgLum < 0.58

        let rankedBuckets = buckets.enumerated()
            .filter { $0.element.weight > 0.4 }
            .sorted { $0.element.weight > $1.element.weight }

        let primaryAccentRGB: (Double, Double, Double)
        let secondaryAccentRGB: (Double, Double, Double)

        if let best = rankedBuckets.first {
            let b = best.element
            primaryAccentRGB = (b.rSum / b.weight, b.gSum / b.weight, b.bSum / b.weight)
            if let second = rankedBuckets.first(where: { candidate in
                let dist = abs(candidate.offset - best.offset)
                return min(dist, bucketCount - dist) >= 3
            }) {
                let sb = second.element
                secondaryAccentRGB = (sb.rSum / sb.weight, sb.gSum / sb.weight, sb.bSum / sb.weight)
            } else {
                let (h, s, v) = rgbToHSV(r: primaryAccentRGB.0, g: primaryAccentRGB.1, b: primaryAccentRGB.2)
                secondaryAccentRGB = hsvToRGB(h: (h + 0.12).truncatingRemainder(dividingBy: 1.0), s: min(0.35, s), v: v)
            }
        } else {
            primaryAccentRGB = isDark ? (0.76, 0.82, 0.92) : (0.24, 0.30, 0.40)
            secondaryAccentRGB = isDark ? (0.62, 0.68, 0.78) : (0.36, 0.42, 0.52)
        }

        // Apple Liquid Glass style: calm, muted, refined tint derived from wallpaper
        let tunedAccent = tuneSubtleAccent(rgb: primaryAccentRGB, isDarkSurface: isDark)
        let tunedSecondary = tuneSubtleAccent(rgb: secondaryAccentRGB, isDarkSurface: isDark)

        // Blend wallpaper average into a calm, Apple Weather-style frosted slate surface
        let surfaceOverlay: Color
        if isDark {
            // Soft slate baseline subtly tinted by wallpaper's real hue
            let baseR = 0.13, baseG = 0.15, baseB = 0.19
            surfaceOverlay = Color(
                red: baseR * 0.58 + avgR * 0.42,
                green: baseG * 0.58 + avgG * 0.42,
                blue: baseB * 0.58 + avgB * 0.42
            )
        } else {
            let baseR = 0.92, baseG = 0.93, baseB = 0.96
            surfaceOverlay = Color(
                red: baseR * 0.68 + avgR * 0.32,
                green: baseG * 0.68 + avgG * 0.32,
                blue: baseB * 0.68 + avgB * 0.32
            )
        }

        let dominantTint = Color(red: avgR, green: avgG, blue: avgB)

        return WallpaperPalette(
            isDark: isDark,
            dominantTint: dominantTint,
            accent: tunedAccent,
            secondaryAccent: tunedSecondary,
            surfaceOverlay: surfaceOverlay,
            cardBackground: isDark ? Color.white.opacity(0.065) : Color.black.opacity(0.045),
            cardHoverBackground: isDark ? Color.white.opacity(0.115) : Color.black.opacity(0.085),
            primaryText: isDark ? Color.white.opacity(0.96) : Color.black.opacity(0.90),
            secondaryText: isDark ? Color.white.opacity(0.56) : Color.black.opacity(0.52),
            borderHighlight: isDark ? Color.white.opacity(0.32) : Color.white.opacity(0.78),
            sourceName: targetURL.deletingPathExtension().lastPathComponent
        )
    }

    private func loadDownsampledImage(from url: URL, maxPixelSize: Int) -> CGImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            return NSImage(contentsOf: url)?.cgImage(forProposedRect: nil, context: nil, hints: nil)
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceCreateThumbnailWithTransform: true
        ]
        return CGImageSourceCreateThumbnailAtIndex(src, 0, options as CFDictionary)
            ?? CGImageSourceCreateImageAtIndex(src, 0, nil)
    }

    private func tuneSubtleAccent(rgb: (Double, Double, Double), isDarkSurface: Bool) -> Color {
        let (h, s, v) = rgbToHSV(r: rgb.0, g: rgb.1, b: rgb.2)
        // Restrained, tasteful saturation like native macOS widgets
        let targetS = min(0.52, max(0.18, s * 0.72))
        let targetV = isDarkSurface ? min(0.96, max(0.80, v * 1.15)) : min(0.54, max(0.28, v * 0.72))
        let (r, g, b) = hsvToRGB(h: h, s: targetS, v: targetV)
        return Color(red: r, green: g, blue: b)
    }

    private func adjustedSubtleAccent(_ color: Color, forDark: Bool) -> Color {
        let ns = NSColor(color).usingColorSpace(.sRGB) ?? NSColor.systemGray
        return tuneSubtleAccent(
            rgb: (Double(ns.redComponent), Double(ns.greenComponent), Double(ns.blueComponent)),
            isDarkSurface: forDark
        )
    }

    private func rgbToHSV(r: Double, g: Double, b: Double) -> (Double, Double, Double) {
        let maxV = max(r, max(g, b))
        let minV = min(r, min(g, b))
        let delta = maxV - minV

        var h: Double = 0
        if delta > 0.0001 {
            if maxV == r {
                h = ((g - b) / delta).truncatingRemainder(dividingBy: 6)
            } else if maxV == g {
                h = ((b - r) / delta) + 2
            } else {
                h = ((r - g) / delta) + 4
            }
            h /= 6.0
            if h < 0 { h += 1.0 }
        }
        let s = maxV > 0.0001 ? (delta / maxV) : 0
        return (h, s, maxV)
    }

    private func hsvToRGB(h: Double, s: Double, v: Double) -> (Double, Double, Double) {
        let c = v * s
        let x = c * (1 - abs((h * 6).truncatingRemainder(dividingBy: 2) - 1))
        let m = v - c
        let (r1, g1, b1): (Double, Double, Double)
        switch h * 6 {
        case 0..<1: (r1, g1, b1) = (c, x, 0)
        case 1..<2: (r1, g1, b1) = (x, c, 0)
        case 2..<3: (r1, g1, b1) = (0, c, x)
        case 3..<4: (r1, g1, b1) = (0, x, c)
        case 4..<5: (r1, g1, b1) = (x, 0, c)
        default: (r1, g1, b1) = (c, 0, x)
        }
        return (r1 + m, g1 + m, b1 + m)
    }
}
