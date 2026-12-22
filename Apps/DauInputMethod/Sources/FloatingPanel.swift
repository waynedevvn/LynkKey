import AppKit
import SwiftUI

/// A small panel of the input method over the app being typed in. It takes no focus, so the app
/// keeps its caret and selection, and its buttons work at the first click.
@MainActor
final class FloatingPanel<Content: View> {
    private let panel: NSPanel
    private let host: Host

    private final class Host: NSHostingView<Content> {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }

    init(_ content: Content) {
        host = Host(rootView: content)
        panel = NSPanel(
            contentRect: CGRect(origin: .zero, size: host.fittingSize),
            styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: true)
        panel.contentView = host
        panel.level = .popUpMenu
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        // macOS starts an input method hidden, and a hidden app shows no window that can hide.
        panel.canHide = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }

    /// Shows `content` below and right of `point`, or above it at the bottom of the screen.
    func show(_ content: Content? = nil, at point: CGPoint, lineHeight: CGFloat) {
        if let content { host.rootView = content }
        let size = host.fittingSize
        let area =
            (NSScreen.screens.first { $0.frame.contains(point) } ?? NSScreen.main)?.visibleFrame
            ?? .infinite
        let x = max(area.minX, min(point.x, area.maxX - size.width))
        var y = point.y - size.height
        if y < area.minY { y = min(point.y + lineHeight, area.maxY - size.height) }
        panel.setFrame(CGRect(origin: CGPoint(x: x, y: y), size: size), display: true)
        panel.orderFrontRegardless()
        #if DEBUG
            settingsLogger.notice(
                "event=floating-panel hidden=\(NSApp.isHidden, privacy: .public) visible=\(self.panel.isVisible, privacy: .public) number=\(self.panel.windowNumber, privacy: .public) frame=\(NSStringFromRect(self.panel.frame), privacy: .public) screens=\(NSScreen.screens.count, privacy: .public)"
            )
        #endif
    }

    func show(_ content: Content, in frame: CGRect) {
        host.rootView = content
        panel.setFrame(frame, display: true)
        panel.orderFrontRegardless()
    }

    /// Shows `content` above `rect`, or below it at the top of the screen.
    func show(_ content: Content, above rect: CGRect) {
        host.rootView = content
        let size = host.fittingSize
        let area =
            (NSScreen.screens.first { $0.frame.intersects(rect) } ?? NSScreen.main)?.visibleFrame
            ?? .infinite
        let x = max(area.minX, min(rect.minX - 18, area.maxX - size.width))
        var y = rect.maxY - 6
        if y + size.height > area.maxY { y = rect.minY - size.height + 6 }
        panel.setFrame(CGRect(origin: CGPoint(x: x, y: y), size: size), display: true)
        panel.orderFrontRegardless()
    }

    func hide() { panel.orderOut(nil) }
}
