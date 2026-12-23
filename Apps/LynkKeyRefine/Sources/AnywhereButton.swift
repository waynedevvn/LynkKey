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
    /// Tells the latest gesture from the checks still waiting for an older one.
    private var generation = 0
    private let open: (String) -> Void

    /// When the app may tell the selection, in seconds after the mouse went up; the late ones are
    /// for an app asked for the first time.
    private static let checks: [TimeInterval] = [0.12, 0.45, 1.2, 2.4]
    /// The button leaves by itself after this long.
    private static let life: TimeInterval = 6
    /// Taller selections are more than one line.
    private static let line: CGFloat = 44

    /// - Parameter open: gets the text once the button is clicked.
    init(open: @escaping (String) -> Void) { self.open = open }

    var isOn: Bool { monitor != nil }

    func start() {
        guard monitor == nil else { return }
        monitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .leftMouseUp, .scrollWheel, .rightMouseDown]
        ) { [weak self] event in
            let (type, clicks) = (event.type, event.clickCount)
            MainActor.assumeIsolated { self?.mouse(type, clicks) }
        }
        followFrontApp()
    }

    /// The first answer of a browser takes seconds: it is asked as soon as the user comes to it.
    private func followFrontApp() {
        if let front = NSWorkspace.shared.frontmostApplication { Self.prepare(front) }
        activations = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { note in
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

    private func mouse(_ type: NSEvent.EventType, _ clicks: Int) {
        let point = NSEvent.mouseLocation
        guard type == .leftMouseUp else {
            hide()
            if type == .leftMouseDown { gesture.mouseDown(at: point) }
            return
        }
        guard gesture.mouseUp(at: point, clickCount: clicks),
            let front = NSWorkspace.shared.frontmostApplication, front != .current
        else { return }
        app = front.processIdentifier
        check(0, at: point, generation)
    }

    private func check(_ index: Int, at pointer: CGPoint, _ number: Int) {
        guard index < Self.checks.count else { return }
        let wait = Self.checks[index] - (index > 0 ? Self.checks[index - 1] : 0)
        Task { [app] in
            try? await Task.sleep(for: .seconds(wait))
            guard number == generation else { return }
            let place = await Task.detached { OtherApp.readOnlySelection(in: app) }.value
            guard number == generation else { return }
            if let place {
                show(beside: place, pointer)
            } else {
                check(index + 1, at: pointer, number)
            }
        }
    }

    private func show(beside place: CGRect, _ pointer: CGPoint) {
        let height = NSScreen.screens.first?.frame.height ?? 0
        let size = SelectionButtonView.size
        let isLine = place.height < Self.line
        var center = CGPoint(x: pointer.x + size * 0.8, y: pointer.y - size * 0.8)
        // A pointer far from the text it selected says less than the text's own end.
        if isLine { center = CGPoint(x: place.maxX + 5 + size / 2, y: height - place.midY) }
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

    private func read() {
        hide()
        Task { [app] in
            let text = await Task.detached { OtherApp.selectedText(in: app) }.value
            if let text, text.contains(where: { !$0.isWhitespace }) { open(text) }
        }
    }

    /// The app in front stays the active one, and the button still works at the first click.
    private final class FirstClickView: NSHostingView<SelectionButtonView> {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }

    private func makePanel() -> NSPanel {
        let view = FirstClickView(
            rootView: SelectionButtonView(title: String(localized: "Translate with Lynk")) {
                [weak self] in self?.read()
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
