import AppKit
import LynkKeyShared
import SwiftUI

/// The button beside text the user selects where they can only read (D48). The text itself is read
/// once the button is clicked; until then the app is asked only where the selection is.
@MainActor
final class AnywhereButton {
    private var monitor: Any?
    private var activations: NSObjectProtocol?
    private var gesture = SelectionGesture()
    private var panel: NSPanel?
    private var app: pid_t = 0
    private var isTerminal = false
    /// What `NSPasteboard.changeCount` was when the mouse went down.
    private(set) var copies = NSPasteboard.general.changeCount
    /// Where the mouse went down, and whether its pointer was the one for text, there or at the end.
    private var press = (place: CGPoint.zero, isOverText: false)
    /// Since the text was selected, in points.
    private var scrolled: CGFloat = 0
    /// Tells the latest gesture from the checks still waiting for an older one.
    private var generation = 0
    private let read: () -> Void

    /// When the app may tell the selection, in seconds after the mouse went up; the late ones are
    /// for an app asked for the first time.
    private static let checks: [TimeInterval] = [0.05, 0.12, 0.45, 1.2, 2.4]
    /// The check from which a place told is the new one: an app may still tell the last at first.
    private static let settled = 1
    /// A finger resting on the trackpad scrolls a little; the text has moved away after this much,
    /// in points.
    private static let mostScroll: CGFloat = 12
    /// The button leaves by itself after this long.
    private static let life: TimeInterval = 6
    /// Taller selections are more than one line.
    private static let line: CGFloat = 44

    /// - Parameter read: reads what is selected in the app in front, once the button is clicked.
    init(read: @escaping () -> Void) { self.read = read }

    var isOn: Bool { monitor != nil }

    func start() {
        guard monitor == nil else { return }
        monitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .leftMouseUp, .scrollWheel, .rightMouseDown]
        ) { [weak self] event in
            let type = event.type
            if type == .scrollWheel {
                // A wheel counts lines.
                let scale: CGFloat = event.hasPreciseScrollingDeltas ? 1 : 12
                let way = (abs(event.scrollingDeltaX) + abs(event.scrollingDeltaY)) * scale
                MainActor.assumeIsolated { self?.scroll(way) }
            } else {
                let clicks = event.clickCount
                MainActor.assumeIsolated { self?.mouse(type, clicks) }
            }
        }
        followFrontApp()
    }

    /// The first answer of a browser takes seconds: it is asked as soon as the user comes to it.
    private func followFrontApp() {
        if let front = NSWorkspace.shared.frontmostApplication { Self.prepare(front) }
        activations = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            // The button is for the app in front.
            MainActor.assumeIsolated { self?.hide() }
            let key = NSWorkspace.applicationUserInfoKey
            guard let app = note.userInfo?[key] as? NSRunningApplication else { return }
            Self.prepare(app)
        }
    }

    private nonisolated static func prepare(_ app: NSRunningApplication) {
        let pid = app.processIdentifier
        guard app != .current else { return }
        Task.detached { OtherApp.prepare(pid) }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        if let activations { NSWorkspace.shared.notificationCenter.removeObserver(activations) }
        activations = nil
        hide()
    }

    private func scroll(_ way: CGFloat) {
        scrolled += way
        if scrolled > Self.mostScroll { hide() }
    }

    private func mouse(_ type: NSEvent.EventType, _ clicks: Int) {
        let point = NSEvent.mouseLocation
        guard type == .leftMouseUp else {
            hide()
            if type == .leftMouseDown {
                gesture.mouseDown(at: point)
                copies = NSPasteboard.general.changeCount
                press = (
                    CGPoint(x: point.x, y: Self.screenHeight - point.y), Self.isPointerForText
                )
            }
            return
        }
        guard gesture.mouseUp(at: point, clickCount: clicks),
            let front = NSWorkspace.shared.frontmostApplication, front != .current
        else { return }
        app = front.processIdentifier
        isTerminal = TerminalApps.known.contains(front.bundleIdentifier ?? "")
        scrolled = 0
        // A drag may begin beside the text.
        if !press.isOverText { press.isOverText = Self.isPointerForText }
        check(0, at: point, generation)
    }

    private func check(_ index: Int, at pointer: CGPoint, _ number: Int) {
        guard index < Self.checks.count else { return }
        let wait = Self.checks[index] - (index > 0 ? Self.checks[index - 1] : 0)
        Task { [app, isTerminal, press] in
            try? await Task.sleep(for: .seconds(wait))
            guard number == generation else { return }
            let found = await Task.detached {
                OtherApp.readOnlySelection(
                    in: app, from: press.place, isTerminal: isTerminal)
            }.value
            guard number == generation else { return }
            switch found {
            case .at(let place) where index >= Self.settled: show(beside: place, pointer)
            case .untold where press.isOverText || isTerminal: show(beside: nil, pointer)
            case .at, .untold, .none: check(index + 1, at: pointer, number)
            }
        }
    }

    private static var screenHeight: CGFloat { NSScreen.screens.first?.frame.height ?? 0 }

    /// The pointer of the app in front stands between letters: a drag selects text there and moves
    /// nothing.
    private static var isPointerForText: Bool {
        guard let now = NSCursor.currentSystem else { return false }
        let text = NSCursor.iBeam
        return now.image.size == text.image.size && now.hotSpot == text.hotSpot
            && now.image.tiffRepresentation == text.image.tiffRepresentation
    }

    /// - Parameter place: nil when the app does not tell it.
    private func show(beside place: CGRect?, _ pointer: CGPoint) {
        let size = SelectionButtonView.size
        var center = CGPoint(x: pointer.x + size * 0.8, y: pointer.y - size * 0.8)
        // A pointer far from the text it selected says less than the text's own end.
        if let place, place.height < Self.line {
            center = CGPoint(x: place.maxX + 5 + size / 2, y: Self.screenHeight - place.midY)
        }
        let area = NSScreen.screens.first { $0.frame.contains(pointer) }?.visibleFrame ?? .infinite
        center.x = min(max(center.x, area.minX + size), area.maxX - size)
        center.y = min(max(center.y, area.minY + size), area.maxY - size)
        let panel = panel ?? makePanel()
        self.panel = panel
        panel.setFrameOrigin(
            CGPoint(x: center.x - panel.frame.width / 2, y: center.y - panel.frame.height / 2))
        panel.orderFrontRegardless()
        let number = generation
        Task {
            try? await Task.sleep(for: .seconds(Self.life))
            if number == generation { hide() }
        }
    }

    private func hide() {
        generation += 1
        panel?.orderOut(nil)
    }

    /// The app in front stays the active one, and the button still works at the first click.
    private final class FirstClickView: NSHostingView<SelectionButtonView> {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }

    private func makePanel() -> NSPanel {
        let view = FirstClickView(
            rootView: SelectionButtonView(title: String(localized: "Translate with Lynk")) {
                [weak self] in
                self?.hide()
                self?.read()
            })
        view.setFrameSize(view.fittingSize)
        let panel = NSPanel(
            contentRect: view.frame, styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: true)
        panel.contentView = view
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .popUpMenu
        panel.hidesOnDeactivate = false
        panel.canHide = false
        panel.isReleasedWhenClosed = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        return panel
    }
}
