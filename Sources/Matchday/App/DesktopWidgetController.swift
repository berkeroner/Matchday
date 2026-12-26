import AppKit
import Combine
import SwiftUI

final class DesktopWidgetPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class DesktopWidgetController: NSObject, NSWindowDelegate {
    private var widgetPanel: DesktopWidgetPanel?
    private var settingsWindow: NSWindow?
    private var statusItem: NSStatusItem?
    private var dragStartFrame: NSRect?
    private var dragStartMouse: NSPoint?
    private var moveStartOrigin: NSPoint?
    private var moveStartMouse: NSPoint?
    private var cancellables = Set<AnyCancellable>()
    private var configObserver: NSObjectProtocol?
    private var compactObserver: NSObjectProtocol?

    func start() {
        setupStatusItem()
        setupWidgetWindow()
        observeSettingsAndStore()

        WallpaperPaletteEngine.shared.refresh(force: true, preferredScreen: widgetPanel?.screen ?? NSScreen.main)
        SportsDataStore.shared.startAutoRefresh()
    }

    // MARK: - Widget Window

    private func setupWidgetWindow() {
        let defaultFrame = computeDefaultFrame()
        let savedFrame = AppSettings.shared.savedWidgetFrame()
        let initialFrame = validateFrameOnScreens(savedFrame ?? defaultFrame) ?? defaultFrame

        let panel = DesktopWidgetPanel(
            contentRect: initialFrame,
            styleMask: [.borderless, .nonactivatingPanel, .resizable],
            backing: .buffered,
            defer: false
        )
        panel.delegate = self
        panel.minSize = NSSize(width: 300, height: 210)
        panel.maxSize = NSSize(width: 780, height: 1100)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isMovable = true
        panel.isMovableByWindowBackground = true
        panel.hidesOnDeactivate = false
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.acceptsMouseMovedEvents = true

        let rootView = WidgetRootView(
            onOpenSettings: { [weak self] in
                self?.openSettings()
            },
            onMoveChanged: { [weak self] in
                self?.applyMoveDragFromMouse()
            },
            onMoveEnded: { [weak self] in
                self?.endMoveDrag()
            },
            onResizeChanged: { [weak self] in
                self?.applyResizeDragFromMouse()
            },
            onResizeEnded: { [weak self] in
                self?.endResizeDrag()
            }
        )
        let hostingView = NSHostingView(rootView: rootView)
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentView = hostingView

        self.widgetPanel = panel
        applyWindowConfig()
        panel.orderFront(nil)
    }

    private func applyWindowConfig() {
        guard let panel = widgetPanel else { return }
        let settings = AppSettings.shared

        switch settings.windowLevelMode {
        case .desktopPinned:
            panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
            panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        case .floatingOnTop:
            panel.level = .floating
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        case .normalWindow:
            panel.level = .normal
            panel.collectionBehavior = [.moveToActiveSpace]
        }
    }

    private func applyCompactPreset() {
        guard let panel = widgetPanel else { return }
        let settings = AppSettings.shared
        let targetHeight: CGFloat = settings.compactMode ? 430 : 620
        var frame = panel.frame
        let heightDelta = targetHeight - frame.height
        if abs(heightDelta) > 1 {
            frame.origin.y -= heightDelta
            frame.size.height = targetHeight
            panel.setFrame(frame, display: true, animate: true)
            settings.saveWidgetFrame(frame)
        }
    }

    private func applyMoveDragFromMouse() {
        guard let panel = widgetPanel else { return }
        let currentMouse = NSEvent.mouseLocation
        if moveStartOrigin == nil || moveStartMouse == nil {
            moveStartOrigin = panel.frame.origin
            moveStartMouse = currentMouse
        }
        guard let startOrigin = moveStartOrigin, let startMouse = moveStartMouse else { return }

        let dx = currentMouse.x - startMouse.x
        let dy = currentMouse.y - startMouse.y
        let newOrigin = NSPoint(x: startOrigin.x + dx, y: startOrigin.y + dy)
        panel.setFrameOrigin(newOrigin)
    }

    private func endMoveDrag() {
        moveStartOrigin = nil
        moveStartMouse = nil
        if let panel = widgetPanel {
            AppSettings.shared.saveWidgetFrame(panel.frame)
            WallpaperPaletteEngine.shared.refresh(force: false, preferredScreen: panel.screen)
        }
    }

    private func applyResizeDragFromMouse() {
        guard let panel = widgetPanel else { return }
        let currentMouse = NSEvent.mouseLocation
        if dragStartFrame == nil || dragStartMouse == nil {
            dragStartFrame = panel.frame
            dragStartMouse = currentMouse
        }
        guard let start = dragStartFrame, let startMouse = dragStartMouse else { return }

        let dx = currentMouse.x - startMouse.x
        let dy = startMouse.y - currentMouse.y // Screen Y increases upward

        let newWidth = min(panel.maxSize.width, max(panel.minSize.width, start.size.width + dx))
        let newHeight = min(panel.maxSize.height, max(panel.minSize.height, start.size.height + dy))
        let heightDiff = newHeight - start.size.height

        var frame = start
        frame.size.width = newWidth
        frame.size.height = newHeight
        frame.origin.y = start.origin.y - heightDiff
        panel.setFrame(frame, display: true, animate: false)
    }

    private func endResizeDrag() {
        dragStartFrame = nil
        dragStartMouse = nil
        if let panel = widgetPanel {
            AppSettings.shared.saveWidgetFrame(panel.frame)
        }
    }

    private func computeDefaultFrame() -> NSRect {
        let screen = NSScreen.main ?? NSScreen.screens.first
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let width: CGFloat = 396
        let height: CGFloat = AppSettings.shared.compactMode ? 430 : 620
        let margin: CGFloat = 18
        let x = visible.maxX - width - margin
        let y = visible.maxY - height - margin
        return NSRect(x: x, y: y, width: width, height: height)
    }

    private func validateFrameOnScreens(_ frame: NSRect) -> NSRect? {
        for screen in NSScreen.screens {
            if screen.visibleFrame.intersects(frame) {
                return frame
            }
        }
        return nil
    }

    func windowDidMove(_ notification: Notification) {
        guard let panel = widgetPanel else { return }
        AppSettings.shared.saveWidgetFrame(panel.frame)
    }

    func windowDidResize(_ notification: Notification) {
        guard let panel = widgetPanel else { return }
        AppSettings.shared.saveWidgetFrame(panel.frame)
    }

    func windowDidEndLiveResize(_ notification: Notification) {
        guard let panel = widgetPanel else { return }
        AppSettings.shared.saveWidgetFrame(panel.frame)
    }

    func windowDidChangeScreen(_ notification: Notification) {
        guard let panel = widgetPanel else { return }
        WallpaperPaletteEngine.shared.refresh(force: true, preferredScreen: panel.screen)
    }

    // MARK: - Menu Bar Status Item

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "sportscourt.fill", accessibilityDescription: "Matchday")
            button.imagePosition = .imageLeading
            button.toolTip = "Matchday — Masaüstü Maç Skorları"
        }
        self.statusItem = item
        rebuildStatusMenu()
    }

    private func updateStatusButtonBadge(liveCount: Int) {
        guard let button = statusItem?.button else { return }
        if liveCount > 0 {
            button.title = " \(liveCount)"
        } else {
            button.title = ""
        }
    }

    private func rebuildStatusMenu() {
        guard let statusItem else { return }
        let menu = NSMenu()
        let settings = AppSettings.shared

        let toggleTitle = (widgetPanel?.isVisible == true) ? "Widget'ı Gizle" : "Widget'ı Göster"
        let toggleItem = NSMenuItem(title: toggleTitle, action: #selector(toggleWidgetVisibility), keyEquivalent: "w")
        toggleItem.target = self
        menu.addItem(toggleItem)

        let refreshItem = NSMenuItem(title: "Skorları Şimdi Yenile", action: #selector(refreshNow), keyEquivalent: "r")
        refreshItem.target = self
        menu.addItem(refreshItem)

        let wallpaperItem = NSMenuItem(title: "Duvar Kağıdı Rengini Yeniden Algıla", action: #selector(rescanWallpaper), keyEquivalent: "")
        wallpaperItem.target = self
        menu.addItem(wallpaperItem)

        menu.addItem(.separator())

        let pinItem = NSMenuItem(title: "Masaüstüne Sabitle", action: #selector(setDesktopPinned), keyEquivalent: "")
        pinItem.target = self
        pinItem.state = settings.windowLevelMode == .desktopPinned ? .on : .off
        menu.addItem(pinItem)

        let floatItem = NSMenuItem(title: "Her Zaman Üstte Tut", action: #selector(setFloatingOnTop), keyEquivalent: "")
        floatItem.target = self
        floatItem.state = settings.windowLevelMode == .floatingOnTop ? .on : .off
        menu.addItem(floatItem)

        let resetPosItem = NSMenuItem(title: "Konum ve Boyutu Sıfırla", action: #selector(resetWidgetPosition), keyEquivalent: "")
        resetPosItem.target = self
        menu.addItem(resetPosItem)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(title: "Ayarlar...", action: #selector(openSettingsMenuAction), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Matchday'den Çık", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    private func observeSettingsAndStore() {
        configObserver = NotificationCenter.default.addObserver(
            forName: .widgetWindowConfigChanged,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.applyWindowConfig()
                self?.rebuildStatusMenu()
            }
        }

        compactObserver = NotificationCenter.default.addObserver(
            forName: .widgetCompactPresetChanged,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.applyCompactPreset()
            }
        }

        SportsDataStore.shared.$liveMatches
            .receive(on: RunLoop.main)
            .sink { [weak self] live in
                self?.updateStatusButtonBadge(liveCount: live.count)
            }
            .store(in: &cancellables)
    }

    // MARK: - Actions

    @objc private func toggleWidgetVisibility() {
        guard let panel = widgetPanel else { return }
        if panel.isVisible {
            panel.orderOut(nil)
        } else {
            panel.orderFront(nil)
        }
        rebuildStatusMenu()
    }

    @objc private func refreshNow() {
        NotificationCenter.default.post(name: .widgetRefreshRequested, object: nil)
    }

    @objc private func rescanWallpaper() {
        WallpaperPaletteEngine.shared.refresh(force: true, preferredScreen: widgetPanel?.screen ?? NSScreen.main)
    }

    @objc private func setDesktopPinned() {
        AppSettings.shared.windowLevelMode = .desktopPinned
    }

    @objc private func setFloatingOnTop() {
        AppSettings.shared.windowLevelMode = .floatingOnTop
    }

    @objc private func resetWidgetPosition() {
        guard let panel = widgetPanel else { return }
        let frame = computeDefaultFrame()
        panel.setFrame(frame, display: true, animate: true)
        AppSettings.shared.saveWidgetFrame(frame)
        if !panel.isVisible {
            panel.orderFront(nil)
        }
    }

    @objc private func openSettingsMenuAction() {
        openSettings()
    }

    func openSettings() {
        if let existing = settingsWindow {
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let hosting = NSHostingController(rootView: SettingsView())
        let win = NSWindow(contentViewController: hosting)
        win.title = "Matchday Ayarları"
        win.styleMask = [.titled, .closable, .miniaturizable]
        win.center()
        win.isReleasedWhenClosed = false
        self.settingsWindow = win

        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
