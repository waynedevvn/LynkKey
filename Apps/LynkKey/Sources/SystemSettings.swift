import AppKit
import os

/// Opens panes of System Settings; Lynk Key never changes system settings itself (N4).
enum SystemSettings {
    static func openKeyboard() {
        open("x-apple.systempreferences:com.apple.Keyboard-Settings.extension", pane: "keyboard")
    }

    /// Keyboard settings with the Input Sources "Edit…" sheet open (the `?InputSources` query,
    /// macOS 27.2), where the user removes Lynk Key in the uninstall.
    static func openInputSources() {
        open(
            "x-apple.systempreferences:com.apple.Keyboard-Settings.extension?InputSources",
            pane: "input-sources")
    }

    static func openAppleIntelligence() {
        open("x-apple.systempreferences:com.apple.Siri-Settings.extension", pane: "siri")
    }

    /// `pane`: the fixed word the log names the URL by.
    private static func open(_ address: String, pane: String) {
        guard let url = URL(string: address), NSWorkspace.shared.open(url) else {
            Logger.app.error("event=settings-open-failed pane=\(pane, privacy: .public)")
            return
        }
    }
}
