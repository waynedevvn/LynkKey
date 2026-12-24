import Foundation
import LynkKeyShared
import Sparkle
import os

/// Starts Sparkle's standard updater at launch, on the official build only (D7).
///
/// `SPUStandardUpdaterController` brings Sparkle's own windows, so Lynk Key has no user driver;
/// its settings come from Info.plist (D7, D8). After an update Sparkle relaunches Lynk Key, and
/// `LynkKeyApp.reconcileAtLaunch` replaces the installed input method (D37).
@MainActor
enum SparkleUpdater {
    /// The started updater; nil when this build has no feed and key (`UpdaterConfiguration`).
    static func startIfConfigured() -> UpdatesModel? {
        guard UpdaterConfiguration.isConfiguredForThisApp else {
            Logger.update.notice("event=updater-off reason=not-configured")
            return nil
        }
        // The channel exists before Sparkle starts, so its delegate can always answer.
        let channels = ReleaseChannels(store: DefaultsReleaseChannelStore())
        return UpdatesModel(backend: SparkleUpdaterBackend(channels: channels), channels: channels)
    }
}

/// `UpdaterBackend` on Sparkle's `SPUUpdater`, whose properties the page shows are KVO
/// compliant in Sparkle 2 (SPUUpdater.h).
@MainActor
final class SparkleUpdaterBackend: UpdaterBackend {
    private let controller: SPUStandardUpdaterController
    /// Sparkle holds its delegate weakly.
    private let delegate: SparkleChannelDelegate
    private var observations: [NSKeyValueObservation] = []

    init(channels: ReleaseChannels) {
        delegate = SparkleChannelDelegate(channels: channels)
        controller = SPUStandardUpdaterController(
            startingUpdater: true, updaterDelegate: delegate, userDriverDelegate: nil)
    }

    private var updater: SPUUpdater { controller.updater }

    var canCheckForUpdates: Bool { updater.canCheckForUpdates }
    var lastUpdateCheckDate: Date? { updater.lastUpdateCheckDate }

    var automaticallyChecksForUpdates: Bool {
        get { updater.automaticallyChecksForUpdates }
        set { updater.automaticallyChecksForUpdates = newValue }
    }

    func checkForUpdates() {
        controller.checkForUpdates(nil)
    }

    func observeChanges(_ changed: @escaping @MainActor @Sendable () -> Void) {
        // KVO calls back on the thread that made the change.
        let notify: @Sendable () -> Void = { Task { @MainActor in changed() } }
        observations = [
            updater.observe(\.canCheckForUpdates) { _, _ in notify() },
            updater.observe(\.lastUpdateCheckDate) { _, _ in notify() },
            updater.observe(\.automaticallyChecksForUpdates) { _, _ in notify() },
        ]
    }

    func allowedChannelsChanged() {
        // SPUUpdater.h asks for this after a change of allowed channels; the delay lets a
        // quick change back cancel the new check.
        updater.resetUpdateCycleAfterShortDelay()
    }
}

/// Sparkle's updater delegate for the release channel (`ReleaseChannels`). Both calls come
/// on the main actor: `SPUUpdaterDelegate` is `NS_SWIFT_UI_ACTOR` in Sparkle 2.11.0.
final class SparkleChannelDelegate: NSObject, SPUUpdaterDelegate {
    private let channels: ReleaseChannels

    init(channels: ReleaseChannels) {
        self.channels = channels
    }

    /// Sparkle filters the loaded appcast with this set; the default channel is always in.
    func allowedChannels(for updater: SPUUpdater) -> Set<String> {
        channels.allowedAppcastChannels
    }

    /// Called with every item of the feed, before the channel filter and before Sparkle asks
    /// for the allowed channels in the same pass (SUAppcastDriver.m, 2.11.0).
    func updater(_ updater: SPUUpdater, didFinishLoading appcast: SUAppcast) {
        // Sparkle may go on with a failed signature to report the error later.
        guard appcast.signingValidationStatus != .failed else {
            Logger.update.error("event=appcast-signature-failed")
            return
        }
        let items = appcast.items.filter { $0.isMacOsUpdate && !$0.isDeltaUpdate }
        channels.appcastLoaded(itemChannels: items.map(\.channel))
    }

    /// A version the user skips is no longer announced in the menu bar.
    func updater(
        _ updater: SPUUpdater, userDidMake choice: SPUUserUpdateChoice,
        forUpdate updateItem: SUAppcastItem, state: SPUUserUpdateState
    ) {
        if choice == .skip { SettingsStore.appGroup()?.noteUpdate(nil) }
    }

    /// Every cycle that ends without an update, minus the normal ends: no update found, or
    /// the user cancelled or postponed the authorisation (SUErrors.h).
    func updater(_ updater: SPUUpdater, didAbortWithError error: Error) {
        let ns = error as NSError
        let normalEnds: [SUError] = [
            .noUpdateError, .installationCanceledError, .installationAuthorizeLaterError,
        ]
        guard
            !(ns.domain == SUSparkleErrorDomain
                && normalEnds.contains { Int($0.rawValue) == ns.code })
        else { return }
        Logger.update.error("event=update-aborted \(LoggedError.words(error), privacy: .public)")
    }
}
