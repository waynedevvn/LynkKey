import SwiftUI

/// Lynk Key's own items in the menu bar (docs/internal/UI.md, "Thanh menu của app"); the rest are
/// the system's.
struct AppCommands: Commands {
    @Environment(\.openWindow) private var openWindow
    let model: SettingsModel
    /// Nil on every build but the official one (D7).
    let updates: UpdatesModel?

    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button("About Lynk Key") { AboutPanel.show() }
            if let updates {
                CheckForUpdatesItem(updates: updates)
            }
        }
        CommandGroup(replacing: .appSettings) {
            Button("Settings…") { openWindow(id: SettingsScene.id) }
                .keyboardShortcut(",", modifiers: .command)
        }
        // The system would list the Settings window here by title, a second name for "Settings…".
        CommandGroup(replacing: .singleWindowList) {}
        // Lynk Key has no help book: the Help menu holds the setup guide instead.
        CommandGroup(replacing: .help) {
            Button("Setup Guide…") { openWindow(id: OnboardingScene.id) }
            Divider()
            Button("Report a Problem…") { ReportWindowController.show(model: model) }
        }
    }
}

/// A view of its own, so the item follows `canCheck`: Sparkle allows one check at a time.
private struct CheckForUpdatesItem: View {
    let updates: UpdatesModel

    var body: some View {
        Button("Check for Updates…") { updates.checkForUpdates() }
            .disabled(!updates.canCheck)
    }
}
