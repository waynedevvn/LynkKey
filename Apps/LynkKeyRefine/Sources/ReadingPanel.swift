import AppKit
import LynkKeyShared
import SwiftUI

/// The window of `ReadingView`, by the pointer, over the app the text is in. A click outside closes
/// it, as with the system's popovers; scrolling does not, so the text can be read beside it.
@MainActor
final class ReadingPanel: NSObject, NSWindowDelegate {
    private let panel: Panel
    private let desk: ReadingDesk
    /// The text it is about began near here; the panel grows down from it.
    private var top = CGPoint.zero
    private var clicks: Any?
    /// Called when it closes.
    var onClose: () -> Void = {}

    var isOpen: Bool { panel.isVisible }

    init(desk: ReadingDesk, addAI: @escaping () -> Void) {
        self.desk = desk
        panel = Panel(
            contentRect: .zero,
            styleMask: [.titled, .fullSizeContentView, .nonactivatingPanel], backing: .buffered,
            defer: true)
        super.init()
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            panel.standardWindowButton(button)?.isHidden = true
        }
        panel.level = .floating
        // By the header alone (`PanelHandle`): macOS would take a click on a button in which the
        // hand moves a little for the start of a drag, in the hidden title bar too.
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.delegate = self
        let host = NSHostingController(
            rootView: ReadingView(
                desk: desk, close: { [weak self] in self?.close() },
                addAI: { [weak self] in
                    self?.close()
                    addAI()
                }
            ).followsTypeface())
        host.sizingOptions = .preferredContentSize
        // The hidden title bar would add its height.
        host.safeAreaRegions = []
        panel.contentViewController = host
    }

    func open(at pointer: CGPoint = NSEvent.mouseLocation) {
        open(from: CGPoint(x: pointer.x - 60, y: pointer.y - 18))
    }

    /// - Parameter middle: of its top edge.
    func open(under middle: CGPoint) {
        open(from: CGPoint(x: middle.x - ReadingView.width / 2, y: middle.y))
    }

    private func open(from corner: CGPoint) {
        top = corner
        panel.layoutIfNeeded()
        place()
        panel.makeKeyAndOrderFront(nil)
        followClicks()
    }

    /// Clicks in other apps only: those in the panel are this process's own.
    private func followClicks() {
        guard clicks == nil else { return }
        clicks = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                // macOS asks about the languages in a window of its own.
                guard let self, self.desk.state != .needsLanguages else { return }
                self.close()
            }
        }
    }

    func close() {
        if let clicks { NSEvent.removeMonitor(clicks) }
        clicks = nil
        guard panel.isVisible else { return }
        panel.orderOut(nil)
        desk.close()
        onClose()
    }

    /// Its content grows and shrinks: the top stays where it is, unless the screen ends below.
    /// Moved after this pass of the layout, within which AppKit takes no other frame.
    func windowDidResize(_ notification: Notification) {
        DispatchQueue.main.async { MainActor.assumeIsolated { self.place() } }
    }

    func windowDidMove(_ notification: Notification) {
        guard NSEvent.pressedMouseButtons != 0 else { return }
        top = CGPoint(x: panel.frame.minX, y: panel.frame.maxY)
    }

    private func place() {
        let screen = NSScreen.screens.first { $0.frame.contains(top) } ?? NSScreen.main
        guard let area = screen?.visibleFrame.insetBy(dx: 10, dy: 6) else { return }
        let size = panel.frame.size
        panel.setFrameOrigin(
            CGPoint(
                x: min(max(top.x, area.minX), area.maxX - size.width),
                y: max(min(top.y, area.maxY) - size.height, area.minY)))
    }

    /// Takes the keyboard, for Esc and the answer, while the app in front stays the active one.
    private final class Panel: NSPanel {
        override var canBecomeKey: Bool { true }
        override func cancelOperation(_ sender: Any?) {
            (delegate as? ReadingPanel)?.close()
        }
    }
}

/// Moves the window it is in along with the pointer. The buttons over it keep their clicks.
struct PanelHandle: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { Handle() }
    func updateNSView(_ view: NSView, context: Context) {}

    private final class Handle: NSView {
        /// From the pointer to the corner of the window.
        private var hold = CGVector.zero

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func mouseDown(with event: NSEvent) {
            guard let window else { return }
            let (corner, pointer) = (window.frame.origin, NSEvent.mouseLocation)
            hold = CGVector(dx: corner.x - pointer.x, dy: corner.y - pointer.y)
        }

        override func mouseDragged(with event: NSEvent) {
            let pointer = NSEvent.mouseLocation
            window?.setFrameOrigin(CGPoint(x: pointer.x + hold.dx, y: pointer.y + hold.dy))
        }
    }
}

extension ChosenTypeface {
    fileprivate static let shared = ChosenTypeface(store: SettingsStore.appGroup())
}

extension View {
    /// The typeface chosen in the settings, where a window of this process begins.
    func followsTypeface() -> some View { modifier(FollowsTypeface()) }
}

private struct FollowsTypeface: ViewModifier {
    func body(content: Content) -> some View {
        content.rootTypeface(ChosenTypeface.shared.typeface)
    }
}
