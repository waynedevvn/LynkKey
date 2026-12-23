import SwiftUI

enum SettingsScene {
    static let id = "settings"
    static let defaultSize = CGSize(width: MainWindow.width, height: 660)
}

extension EnvironmentValues {
    /// The Settings scene's `openWindow` inside the window's hosting controllers; nil
    /// outside the Settings window, where `openWindow` works.
    @Entry var settingsOpenWindow: OpenWindowAction?
}
