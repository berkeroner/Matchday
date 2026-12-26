import AppKit

@MainActor
final class MatchdayAppDelegate: NSObject, NSApplicationDelegate {
    private let widgetController = DesktopWidgetController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        widgetController.start()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

@main
struct MatchdayMain {
    static func main() {
        let app = NSApplication.shared
        let delegate = MatchdayAppDelegate()
        app.delegate = delegate
        app.run()
    }
}
