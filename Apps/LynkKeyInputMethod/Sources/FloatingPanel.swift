import AppKit
import LynkKeyShared
import Observation
import SwiftUI

/// Where every panel of Lynk Key stands: below the text it is about, its left edge on the same line
/// as the others'. All of them go above together when the tallest has no room below, so that nothing
/// changes sides from one step to the next.
@MainActor
enum PanelSide {
    /// The menu with everything open.
    private static let tallest: CGFloat = 420
    /// From the anchor to the left edge: as near as the arrow of a bubble can be to its corner.
    nonisolated static let inset = BubbleShape.corner + BubbleShape.base / 2

    static func area(of rect: CGRect) -> CGRect {
        (NSScreen.screens.first { $0.frame.intersects(rect) } ?? NSScreen.main)?.visibleFrame
            ?? .infinite
    }

    static func isBelow(_ rect: CGRect, in area: CGRect) -> Bool {
        rect.minY - tallest >= area.minY || area.maxY - rect.maxY < tallest
    }
}

/// A small panel of the input method over the app being typed in. It takes no focus, so the app
/// keeps its caret and selection, and its buttons work at the first click. It grows out of a point
/// and shrinks back into it, as the system's popovers do.
@MainActor
final class FloatingPanel<Content: View> {
    private let panel: KeyPanel
    private let host: Host
    private let motion = PanelMotion()

    private final class Host: NSHostingView<PanelMoving<Content>> {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }

    init(_ content: Content) {
        host = Host(rootView: PanelMoving(motion: motion, content: content))
        panel = KeyPanel(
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

    /// Takes the keyboard while shown, without making this process the active one: `keys` gets every
    /// key, and `left` is called when another window takes it.
    ///
    /// Chromium passes a key on to the page even when the input method keeps it, so a Return meant for
    /// the panel would send the message, or type over the selected text in Google Docs.
    func takeKeys(_ keys: @escaping (NSEvent) -> Void, left: @escaping () -> Void) {
        (panel.keys, panel.left) = (keys, left)
        panel.makeKey()
    }

    var hasKeys: Bool { panel.isKeyWindow }
    var isShown: Bool { panel.isVisible && motion.isShown }

    /// Shows `content` just below `point`, whatever is there, or above it at the bottom of the screen.
    func show(_ content: Content? = nil, at point: CGPoint, lineHeight: CGFloat) {
        if let content { set(content) }
        let size = host.fittingSize
        let area = PanelSide.area(of: CGRect(origin: point, size: CGSize(width: 1, height: 1)))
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

    /// Shows `content` by `rect` as the menu stands by it (`PanelSide`).
    ///
    /// - Parameter margin: around what is drawn, for its shadow.
    func show(_ content: Content, by rect: CGRect, margin: CGFloat) {
        set(content)
        let size = host.fittingSize
        let area = PanelSide.area(of: rect)
        let x = max(
            area.minX - margin,
            min(rect.minX - PanelSide.inset - margin, area.maxX - size.width + margin))
        let below = PanelSide.isBelow(rect, in: area)
        let y = below ? rect.minY - 8 + margin - size.height : rect.maxY + 8 - margin
        appear(
            in: CGRect(origin: CGPoint(x: x, y: y), size: size),
            from: below ? .topLeading : .bottomLeading)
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
        let hadKeys = panel.keys != nil
        (panel.keys, panel.left) = (nil, nil)
        motion.number += 1
        let number = motion.number
        // The app has the keyboard back only once the panel is gone.
        guard !atOnce, !hadKeys else {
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

extension ChosenTypeface {
    static let shared = ChosenTypeface(store: SettingsStore.inputMethod)
}

/// Has the keyboard only while `keys` is set.
private final class KeyPanel: NSPanel {
    var keys: ((NSEvent) -> Void)?
    var left: (() -> Void)?

    override var canBecomeKey: Bool { keys != nil }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, let keys { return keys(event) }
        super.sendEvent(event)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool { keys != nil }

    override func resignKey() {
        super.resignKey()
        left?()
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
            .rootTypeface(ChosenTypeface.shared.typeface)
            .scaleEffect(motion.isShown ? 1 : motion.small, anchor: motion.anchor)
            .opacity(motion.isShown ? 1 : 0)
    }
}
