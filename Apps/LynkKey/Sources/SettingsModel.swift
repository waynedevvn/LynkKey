import Foundation
import LynkKeyShared
import Observation
import os

/// The host app's view of the shared settings: every change is saved at once to the App
/// Group (`SettingsStore`), and changes made elsewhere, such as the input method's menu, are
/// reloaded.
@MainActor
@Observable
final class SettingsModel {
    var settings: LynkKeySettings {
        didSet {
            guard settings != oldValue, !isReloading else { return }
            store.save(settings)
        }
    }

    /// Apps labelled "Suggested" on the Apps page (D13).
    @ObservationIgnored let compatibility: CompatibilityList
    @ObservationIgnored private let store: SettingsStore
    @ObservationIgnored private var observer: SettingsChangeObserver?
    @ObservationIgnored private var isReloading = false

    init(store: SettingsStore, compatibility: CompatibilityList = .bundled()) {
        self.store = store
        self.compatibility = compatibility
        self.settings = store.load()
        observer = store.observeChanges { [weak self] in
            // Delivered on the main queue (observeChanges default).
            MainActor.assumeIsolated { self?.reload() }
        }
        if observer == nil {
            Logger.settings.error("event=settings-observe-refused")
        }
    }

    /// The App Group store; else the app's own defaults, which keep Settings usable though
    /// the input method never sees them.
    static func appGroup() -> SettingsModel {
        if let store = SettingsStore.appGroup() {
            return SettingsModel(store: store)
        }
        Logger.settings.fault("event=settings-no-app-group")
        return SettingsModel(
            store: SettingsStore(
                defaults: .standard, suiteName: Bundle.main.bundleIdentifier ?? "LynkKey"))
    }

    private func reload() {
        let loaded = store.load()
        guard loaded != settings else { return }
        isReloading = true
        settings = loaded
        isReloading = false
    }
}

extension Logger {
    static let settings = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "LynkKey", category: "settings")
}
