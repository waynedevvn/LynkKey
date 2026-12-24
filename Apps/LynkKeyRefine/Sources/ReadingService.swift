import AppKit
import LynkKeyRefine
import LynkKeyShared

/// Receives the text selected in any app from macOS's Services (Info.plist, NSServices).
@MainActor
final class ReadingService: NSObject {
    private let desk: ReadingDesk
    private let panel: ReadingPanel
    /// Tells that the helper is in use, and again when it is not.
    private let inUse: (Bool) -> Void

    var isOpen: Bool { panel.isOpen }

    init(reader: @escaping () -> ReadingDesk.Reader, inUse: @escaping (Bool) -> Void) {
        desk = ReadingDesk(reader: reader)
        panel = ReadingPanel(desk: desk) { Self.addAI() }
        self.inUse = inUse
        super.init()
        panel.onClose = { [weak self] in
            NSApp.setActivationPolicy(.prohibited)
            self?.inUse(false)
        }
        NSApp.servicesProvider = self
    }

    /// The name is the NSMessage of the service.
    @objc func readSelection(
        _ pasteboard: NSPasteboard, userData: String,
        error: AutoreleasingUnsafeMutablePointer<NSString>
    ) {
        guard let text = pasteboard.string(forType: .string),
            text.contains(where: { !$0.isWhitespace })
        else { return }
        open(text)
    }

    /// The same for a picture, and for a file of one in Finder.
    @objc func readPicture(
        _ pasteboard: NSPasteboard, userData: String,
        error: AutoreleasingUnsafeMutablePointer<NSString>
    ) {
        if let picture = Self.picture(on: pasteboard) { open(picture) }
    }

    /// The user copied a text or a picture and asks for it in Lynk Key's panel.
    ///
    /// - Parameter top: the middle of the top edge of that panel; the answer takes its place.
    func readCopied(under top: CGPoint?) {
        let pasteboard = NSPasteboard.general
        if let text = pasteboard.string(forType: .string),
            text.contains(where: { !$0.isWhitespace })
        {
            open(text, under: top)
        } else if let picture = Self.picture(on: pasteboard) {
            open(picture, under: top)
        } else {
            show(under: top) { desk.openEmpty(.copied) }
        }
    }

    /// The shortcut or the button: what is selected in the app in front. Asks for the permission when it is
    /// missing, as the menu of services, which needs none, was not used.
    ///
    /// - Parameter copies: `NSPasteboard.changeCount` when the mouse last went down. A program in a
    ///   terminal may have copied what it let the user select.
    func readSelection(copies: Int?) {
        guard let front = NSWorkspace.shared.frontmostApplication, front != .current else { return }
        let app = front.processIdentifier
        inUse(true)
        Task {
            guard await Permission.selection.isGranted() else {
                return lead(through: .selection) { _ in }
            }
            var text = await Task.detached { OtherApp.selectedText(in: app) }.value
            if text == nil, let copies, TerminalApps.known.contains(front.bundleIdentifier ?? "") {
                text = CopyKey.copied(since: copies)
            }
            if text == nil { text = await CopyKey.selectedText() }
            if let text, text.contains(where: { !$0.isWhitespace }) {
                open(text)
            } else {
                show { desk.openEmpty(.selected) }
            }
        }
    }

    /// The user draws an area of the screen; led through the permission first when it is missing.
    func readScreen() {
        guard guide == nil, !isPicking else { return }
        isPicking = true
        inUse(true)
        Task {
            if await Permission.screen.isGranted() { return await pickArea() }
            lead(through: .screen) { [weak self] isGranted in
                Task { isGranted ? await self?.pickArea() : self?.stopPicking() }
            }
        }
    }

    /// Shows the user how to turn `permission` on, unless a guide is there already.
    ///
    /// - Parameter atOnce: opens System Settings too, as the user has just asked for what needs it.
    func lead(
        through permission: Permission, atOnce: Bool = true,
        then finished: @escaping (Bool) -> Void
    ) {
        guard guide == nil else { return }
        inUse(true)
        NSApp.setActivationPolicy(.accessory)
        guide = PermissionGuide(for: permission) { [weak self] isGranted in
            self?.guide = nil
            if self?.panel.isOpen == false, self?.isPicking == false { self?.panel.onClose() }
            finished(isGranted)
        }
        guide?.start(opensSettings: atOnce)
    }

    private func pickArea() async {
        guard let picture = await ScreenArea.pick() else { return stopPicking() }
        isPicking = false
        open(picture)
    }

    private func stopPicking() {
        isPicking = false
        if !panel.isOpen { panel.onClose() }
    }

    private var isPicking = false
    private var guide: PermissionGuide?

    private static func picture(on pasteboard: NSPasteboard) -> CGImage? {
        let files = pasteboard.readObjects(
            forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true])
        if let file = files?.first as? URL, let data = try? Data(contentsOf: file) {
            return ScreenArea.picture(data)
        }
        return [NSPasteboard.PasteboardType.png, .tiff].lazy
            .compactMap { pasteboard.data(forType: $0) }.first.flatMap(ScreenArea.picture)
    }

    func open(_ text: String, under top: CGPoint? = nil) {
        let app = NSWorkspace.shared.menuBarOwningApplication?.localizedName ?? ""
        show(under: top) { desk.open(text, in: app) }
    }

    private func open(_ picture: CGImage, under top: CGPoint? = nil) {
        show(under: top) { desk.open(picture) }
    }

    private func show(under top: CGPoint? = nil, _ content: () -> Void) {
        inUse(true)
        // Windows of a prohibited app do not take the keyboard.
        NSApp.setActivationPolicy(.accessory)
        content()
        if let top { panel.open(under: top) } else { panel.open() }
    }

    /// Opens Lynk Key, the app this helper is in, at its form for a service.
    private static func addAI() {
        SettingsStore.appGroup()?.ask(for: .addService)
        // LynkKey.app/Contents/Library/Helpers/LynkKeyRefine.app
        let app = (0..<4).reduce(Bundle.main.bundleURL) { url, _ in
            url.deletingLastPathComponent()
        }
        guard app.pathExtension == "app" else { return }
        NSWorkspace.shared.openApplication(at: app, configuration: .init())
    }
}
