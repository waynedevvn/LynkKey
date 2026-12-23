import Foundation
import LynkKeyShared
import os

/// Logger for settings and per-app rule events: fixed event names and settings values only.
/// Events per activation or per key, and the client's bundle ID, are typing metadata and
/// logged in Debug builds only (D8).
let settingsLogger = Logger(
    subsystem: Bundle.main.bundleIdentifier ?? "LynkKeyInputMethod",
    category: "settings")

extension SettingsStore {
    /// The store the input method reads and the input menu writes, opened once per process.
    ///
    /// Normally the App Group suite shared with the Settings app. Without one, the input
    /// method falls back to its own defaults, as the Settings app does: typing keeps working,
    /// but the two apps do not see each other's changes. An ad-hoc signed build may get a
    /// suite that opens but is not shared; only `scripts/selftest/app-group.sh` can tell.
    static var inputMethod: SettingsStore { inputMethodChoice.store }

    /// Which suite `inputMethod` uses, for diagnostics.
    enum InputMethodStoreKind: String {
        case appGroup
        case standard
    }

    /// A `static let`, so the choice is made and logged once.
    static let inputMethodChoice: (store: SettingsStore, kind: InputMethodStoreKind) = {
        if let store = SettingsStore.appGroup() {
            settingsLogger.notice("store=appGroup")
            return (store, .appGroup)
        }
        settingsLogger.error(
            "store=standard reason=no-app-group (Settings app changes will not reach the input method)"
        )
        let store = SettingsStore(
            defaults: .standard,
            suiteName: Bundle.main.bundleIdentifier ?? "LynkKeyInputMethod")
        return (store, .standard)
    }()
}

#if DEBUG
    /// Debug only: one log line per settings load, so `scripts/selftest/app-group.sh` can check
    /// without typing that a change saved by the Settings app reaches this process.
    ///
    /// Process-wide, because controllers observe changes only while a client is active.
    enum SettingsReloadLog {
        /// Logs the settings at launch and returns the observer that logs every reload.
        /// Keep the result alive for the life of the process.
        static func start() -> SettingsChangeObserver? {
            log(event: "settings-loaded")
            let observer = SettingsStore.inputMethod.observeChanges(on: .main) {
                SettingsReloadLog.log(event: "settings-reloaded")
            }
            if observer == nil {
                settingsLogger.error("event=reload-log-observe-failed")
            }
            return observer
        }

        private static func log(event: String) {
            let choice = SettingsStore.inputMethodChoice
            let settings = choice.store.load()
            settingsLogger.notice(
                """
                event=\(event, privacy: .public) store=\(choice.kind.rawValue, privacy: .public) \
                typingMethod=\(settings.typingMethod.rawValue, privacy: .public) \
                tonePlacement=\(settings.tonePlacement.rawValue, privacy: .public)
                """)
        }
    }
#endif
