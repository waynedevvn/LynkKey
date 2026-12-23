import AppKit
import Observation
import SwiftUI

/// A small panel of the input method over the app being typed in. It takes no focus, so the app
/// keeps its caret and selection, and its buttons work at the first click. It grows out of a point
/// and shrinks back into it, as the system's popovers do.
@MainActor
final class FloatingPanel<Content: View> {
    private let panel: NSPanel
    private let host: Host
    private let motion = PanelMotion()

    private final class Host: NSHostingView<PanelMoving<Content>> {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }

    init(_ content: Content) {
        host = Host(rootView: PanelMoving(motion: motion, content: content))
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
        if let content { set(content) }
        let size = host.fittingSize
        let area =
            (NSScreen.screens.first { $0.frame.contains(point) } ?? NSScreen.main)?.visibleFrame
            ?? .infinite
        let x = max(area.minX, min(point.x, area.maxX - size.width))
        var y = point.y - size.height
        if y < area.minY { y = min(point.y + lineHeight, area.maxY - size.height) }
        appear(in: CGRect(origin: CGPoint(x: x, y: y), size: size), from: .topLeading)
    }

    /// - Parameter anchor: what it grows out of.
    func show(_ content: Content, in frame: CGRect, from anchor: UnitPoint) {
        set(content)
        appear(in: frame, from: anchor)
    }

    /// Shows `content` above `rect`, or below it at the top of the screen.
    func show(_ content: Content, above rect: CGRect) {
        set(content)
        let size = host.fittingSize
        let area =
            (NSScreen.screens.first { $0.frame.intersects(rect) } ?? NSScreen.main)?.visibleFrame
            ?? .infinite
        let x = max(area.minX, min(rect.minX - 18, area.maxX - size.width))
        var y = rect.maxY - 6
        let above = y + size.height <= area.maxY
        if !above { y = rect.minY - size.height + 6 }
        appear(
            in: CGRect(origin: CGPoint(x: x, y: y), size: size), from: above ? .bottom : .top)
    }

    private func set(_ content: Content) {
        host.rootView = PanelMoving(motion: motion, content: content)
    }

    private func appear(in frame: CGRect, from anchor: UnitPoint) {
        let isNew = !panel.isVisible || !motion.isShown
        motion.number += 1
        if isNew { motion.start(from: anchor) }
        panel.setFrame(frame, display: true)
        panel.ignoresMouseEvents = false
        panel.orderFrontRegardless()
        if isNew { withAnimation(PanelMotion.opening) { motion.isShown = true } }
    }

    /// - Parameter atOnce: for a key, which nothing may stand in the way of.
    func hide(atOnce: Bool = false) {
        guard panel.isVisible else { return }
        motion.number += 1
        let number = motion.number
        guard !atOnce else {
            motion.isShown = false
            panel.orderOut(nil)
            return
        }
        panel.ignoresMouseEvents = true
        motion.end()
        withAnimation(PanelMotion.closing) { motion.isShown = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + PanelMotion.closingTime) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.motion.number == number else { return }
                self.panel.orderOut(nil)
            }
        }
    }
}

/// Timed on film of the system's Writing Tools.
@MainActor
@Observable
final class PanelMotion {
    var isShown = false
    private(set) var anchor = UnitPoint.center
    private(set) var small = 0.3
    /// Tells the latest change from the end of an older one.
    @ObservationIgnored var number = 0

    static let closingTime = 0.23
    static var opening: Animation {
        reduces ? .easeOut(duration: 0.12) : .spring(duration: 0.24, bounce: 0.18)
    }
    static var closing: Animation { .easeIn(duration: reduces ? 0.12 : 0.18) }
    static var reduces: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    func start(from anchor: UnitPoint) {
        isShown = false
        self.anchor = anchor
        small = Self.reduces ? 1 : 0.3
    }

    func end() { small = Self.reduces ? 1 : 0.12 }
}

struct PanelMoving<Content: View>: View {
    let motion: PanelMotion
    let content: Content

    var body: some View {
        content
            .scaleEffect(motion.isShown ? 1 : motion.small, anchor: motion.anchor)
            .opacity(motion.isShown ? 1 : 0)
    }
}
