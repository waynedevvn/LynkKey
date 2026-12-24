import AppKit
import ApplicationServices
import LynkKeyShared

/// Tells the input method whether the page in front in a browser hides its text (D13), so that it need
/// not underline the first word of a field to be safe. The address is read and compared here only.
@MainActor
final class PageWatch {
    private let tell: (RefineMessage) -> Void
    private var watch: Task<Void, Never>?
    private var activations: NSObjectProtocol?
    private var titles: TitleObserver?
    private var last: (app: String, hidesText: Bool, at: TimeInterval)?

    /// How often the address is read while a browser is in front, for a change it does not tell.
    private static let step = Duration.seconds(1)

    init(tell: @escaping (RefineMessage) -> Void) { self.tell = tell }

    func start() {
        guard activations == nil else { return }
        activations = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in MainActor.assumeIsolated { self?.follow() } }
        follow()
    }

    func stop() {
        if let activations { NSWorkspace.shared.notificationCenter.removeObserver(activations) }
        activations = nil
        watch?.cancel()
        titles?.stop()
        titles = nil
    }

    /// The input method has just started and knows nothing yet.
    func tellAgain() { if activations != nil { follow() } }

    private func follow() {
        watch?.cancel()
        titles?.stop()
        titles = nil
        last = nil
        guard let front = NSWorkspace.shared.frontmostApplication,
            let app = front.bundleIdentifier, BrowserPages.isBrowser(app)
        else { return }
        let pid = front.processIdentifier
        // Another tab or page has another title.
        titles = TitleObserver(pid) { [weak self] in Task { await self?.check(app, pid) } }
        watch = Task { [weak self] in
            while !Task.isCancelled {
                await self?.check(app, pid)
                try? await Task.sleep(for: Self.step)
            }
        }
    }

    private func check(_ app: String, _ pid: pid_t) async {
        let address = await Task.detached { OtherApp.pageAddress(in: pid) }.value
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { return }
        // No answer, as from a browser that is busy, says nothing about the page.
        guard let hides = address.map(BrowserPages.hidesText) else { return }
        let now = ProcessInfo.processInfo.systemUptime
        if let last, last.app == app, last.hidesText == hides,
            now - last.at < BrowserPages.tellTime
        {
            return
        }
        last = (app, hides, now)
        tell(.page(app: app, hidesText: hides))
    }
}

/// Calls back when a window of an app gets another title, or another window is in use.
@MainActor
private final class TitleObserver {
    private var observer: AXObserver?
    private let changed: @MainActor () -> Void

    init(_ pid: pid_t, changed: @escaping @MainActor () -> Void) {
        self.changed = changed
        let created = AXObserverCreate(
            pid,
            { _, _, _, info in
                guard let info else { return }
                let owner = Unmanaged<TitleObserver>.fromOpaque(info).takeUnretainedValue()
                // Its source is on the main run loop.
                MainActor.assumeIsolated { owner.changed() }
            }, &observer)
        guard created == .success, let observer else { return }
        let app = AXUIElementCreateApplication(pid)
        // On the main thread: a browser that hangs must not hold the helper back.
        AXUIElementSetMessagingTimeout(app, 0.2)
        let info = Unmanaged.passUnretained(self).toOpaque()
        for name in [kAXTitleChangedNotification, kAXFocusedWindowChangedNotification] {
            AXObserverAddNotification(observer, app, name as CFString, info)
        }
        CFRunLoopAddSource(
            CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
    }

    /// Before the last reference to it goes: the observer keeps none.
    func stop() {
        guard let observer else { return }
        self.observer = nil
        CFRunLoopRemoveSource(
            CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
    }
}
