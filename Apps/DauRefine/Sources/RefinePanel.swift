import AppKit
import SwiftUI

/// The panel over the app being typed in. It never takes the keyboard: the app keeps its caret
/// and selection, and the input method passes on Return and Esc.
@MainActor
final class RefinePanel {
    private let panel: Panel
    private let anchor: CGRect

    private final class Panel: NSPanel {
        override var canBecomeKey: Bool { false }
        override var canBecomeMain: Bool { false }
    }

    /// Buttons work at the first click though the panel is not key.
    private final class Host: NSHostingView<AnyView> {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        var resized: (() -> Void)?
        override func invalidateIntrinsicContentSize() {
            super.invalidateIntrinsicContentSize()
            DispatchQueue.main.async { [weak self] in self?.resized?() }
        }
    }

    /// - Parameter caret: on the screen; nil or empty (Chrome and VS Code give a zero
    ///   rectangle) puts the panel at the mouse.
    init(_ view: some View, caret: CGRect?) {
        let mouse = CGRect(origin: NSEvent.mouseLocation, size: CGSize(width: 1, height: 18))
        anchor = caret.flatMap { $0.height > 0 && $0.origin != .zero ? $0 : nil } ?? mouse
        panel = Panel(
            contentRect: .zero, styleMask: [.nonactivatingPanel, .titled, .fullSizeContentView],
            backing: .buffered, defer: true)
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            panel.standardWindowButton(button)?.isHidden = true
        }
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        // Not key, yet in use: its buttons must not look off.
        let host = Host(
            rootView: AnyView(
                view.environment(\.controlActiveState, .key)))
        // The hidden title bar takes no room.
        host.safeAreaRegions = []
        host.resized = { [weak self] in self?.place() }
        panel.contentView = host
    }

    func show() {
        place()
        panel.orderFrontRegardless()
    }

    func close() { panel.orderOut(nil) }

    private func place() {
        guard let size = panel.contentView?.fittingSize, size.height > 0 else { return }
        let screen =
            NSScreen.screens.first { $0.frame.intersects(anchor) } ?? NSScreen.main
        guard let area = screen?.visibleFrame else { return }
        panel.setFrame(Self.frame(for: size, at: anchor, in: area), display: true)
    }

    /// Below the caret, above it when there is no room, and always on the screen.
    static func frame(for size: CGSize, at anchor: CGRect, in area: CGRect) -> CGRect {
        let gap: CGFloat = 6
        var y = anchor.minY - gap - size.height
        if y < area.minY { y = anchor.maxY + gap }
        y = max(area.minY, min(y, area.maxY - size.height))
        let x = max(area.minX, min(anchor.minX, area.maxX - size.width))
        return CGRect(origin: CGPoint(x: x, y: y), size: size)
    }
}
