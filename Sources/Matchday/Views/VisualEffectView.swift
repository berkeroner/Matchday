import AppKit
import SwiftUI

final class DraggableVisualEffectView: NSVisualEffectView {
    override var mouseDownCanMoveWindow: Bool { true }
}

struct VisualEffectView: NSViewRepresentable {
    let isDark: Bool

    func makeNSView(context: Context) -> DraggableVisualEffectView {
        let view = DraggableVisualEffectView()
        view.blendingMode = .behindWindow
        view.state = .active
        view.material = isDark ? .hudWindow : .popover
        view.appearance = NSAppearance(named: isDark ? .vibrantDark : .vibrantLight)
        return view
    }

    func updateNSView(_ nsView: DraggableVisualEffectView, context: Context) {
        nsView.blendingMode = .behindWindow
        nsView.state = .active
        nsView.material = isDark ? .hudWindow : .popover
        nsView.appearance = NSAppearance(named: isDark ? .vibrantDark : .vibrantLight)
    }
}
