import Foundation
import LynkKeyInputMethodCore
import LynkKeyShared

/// Has the helper look for a new version once a day, as the app is seldom opened (D7). The input
/// method itself has no way online (N2).
@MainActor
enum UpdateWatch {
    /// The daily look is due at some time of the day; without a connection it is tried again.
    private static let interval: TimeInterval = 3600
    private static var timer: Timer?

    /// Nothing on a build that does not update itself.
    static func start() {
        #if LYNKKEY_OFFICIAL
            let timer = Timer(
                fire: .now + 60, interval: interval, repeats: true
            ) { _ in
                guard SettingsStore.inputMethod.isTimeToLook() else { return }
                MainActor.assumeIsolated { RefineLink.ask(.lookForUpdate) }
            }
            timer.tolerance = 60
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
        #endif
    }

    /// Whether the version found is newer than this one, which may have been installed since.
    static var hasUpdate: Bool {
        let own = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
        guard let own = own.flatMap(Int.init), let found = SettingsStore.inputMethod.foundUpdate
        else { return false }
        return found > own
    }

    /// The app has Sparkle show the version and ask before it installs.
    static func open() {
        SettingsStore.inputMethod.ask(for: .update)
        HostApp.open(logger: settingsLogger)
    }
}
