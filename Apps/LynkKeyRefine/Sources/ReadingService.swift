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

    private func open(_ text: String) {
        inUse(true)
        // Windows of a prohibited app do not take the keyboard.
        NSApp.setActivationPolicy(.accessory)
        desk.open(text, in: NSWorkspace.shared.menuBarOwningApplication?.localizedName ?? "")
        panel.open()
    }

    /// Opens Lynk Key, the app this helper is in, at its form for a service.
    private static func addAI() {
        SettingsStore.appGroup()?.askToAddService()
        // LynkKey.app/Contents/Library/Helpers/LynkKeyRefine.app
        let app = (0..<4).reduce(Bundle.main.bundleURL) { url, _ in
            url.deletingLastPathComponent()
        }
        guard app.pathExtension == "app" else { return }
        NSWorkspace.shared.openApplication(at: app, configuration: .init())
    }
}
