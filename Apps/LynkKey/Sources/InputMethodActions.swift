import AppKit
import SwiftUI

/// The Settings window's input method actions: the banners' "Turn On Again" and "Reinstall"
/// (N4) and "Uninstall…" (D16). Nil in previews and tests, where "Turn On Again" opens
/// Keyboard settings and "Uninstall…" is disabled.
@MainActor
@Observable
final class InputMethodActions {
    /// What the banner shows after "Turn On Again" (mockup "SettingsBannerStates").
    enum BannerState: Equatable {
        case idle
        /// Waiting for the user's Allow.
        case working
        /// Lynk Key was enabled from the banner.
        case enabled
        /// The wait ended, Lynk Key still off: how to add it by hand.
        case notEnabled
        /// An install error, shown like `notEnabled`.
        case failed
    }

    private(set) var banner: BannerState = .idle
    private(set) var isUninstalling = false
    #if DEBUG
        /// Captures fix `installedTampered` (`forceTampered`).
        @ObservationIgnored private var tamperedPinned = false
    #endif

    /// The installed input method is not genuine (`InputMethodInstaller.installedIsGenuine`).
    private(set) var installedTampered = false
    enum ReinstallState: Equatable { case idle, working, failed }
    private(set) var reinstall: ReinstallState = .idle
    /// Counts the checks of the installed copy, so views that show what is installed read
    /// it again.
    private(set) var installedChecks = 0

    /// Read when Lynk Key got enabled from the banner, whose confirmation names the real shortcut
    /// (N5).
    private(set) var shortcut: InputSourceShortcut.Reading = .unknown
    private(set) var englishLayout: String?

    @ObservationIgnored let installer: InputMethodInstaller
    @ObservationIgnored private let openKeyboardSettings: () -> Void
    @ObservationIgnored private let readShortcut: () -> InputSourceShortcut.Reading
    @ObservationIgnored private let readEnglishLayout: () -> String?
    @ObservationIgnored private var bannerTask: Task<EnableOutcome, Error>?
    @ObservationIgnored private var bannerAttempt = 0
    @ObservationIgnored private var launchReconcile: Task<Void, Never>?

    init(
        installer: InputMethodInstaller,
        openKeyboardSettings: @escaping () -> Void = SystemSettings.openKeyboard,
        shortcut: @escaping () -> InputSourceShortcut.Reading = InputSourceShortcut.read,
        englishLayout: @escaping () -> String? = InputSourceStatus.englishLayoutName
    ) {
        self.installer = installer
        self.openKeyboardSettings = openKeyboardSettings
        self.readShortcut = shortcut
        self.readEnglishLayout = englishLayout
    }

    /// "Turn On Again" and "Try Again", cancelling a run still waiting. True when the
    /// onboarding window should take over: not installed, or not listed yet.
    func enableFromBanner() async -> Bool {
        bannerTask?.cancel()
        bannerAttempt += 1
        let mine = bannerAttempt
        banner = .working
        switch installer.status() {
        case .notInstalled:
            banner = .idle
            return true
        case .unknown:
            // No input method inside the app: only guide (N4).
            banner = .idle
            openKeyboardSettings()
            return false
        case .enabled, .selected:
            banner = .idle
            return false
        case .installed:
            break
        }
        let installer = self.installer
        let task = Task { @MainActor in try await installer.enable() }
        bannerTask = task
        let result = await task.result
        guard mine == bannerAttempt else { return false }  // replaced by a newer run
        bannerTask = nil
        switch result {
        case .success(.enabled):
            shortcut = readShortcut()
            englishLayout = readEnglishLayout()
            banner = .enabled
        case .success(.notEnabled):
            banner = .notEnabled
        case .success(.notListed):
            banner = .idle
            return true
        case .success(.needsReinstall):
            // D37: the "Reinstall" banner shows above this one.
            installedTampered = true
            banner = .idle
        case .failure(let error):
            installLogger.error(
                "event=banner-enable-failed \(LoggedError.words(error), privacy: .public)")
            banner = .failed
        }
        return false
    }

    /// "Hide" on the confirmation, for this session.
    func dismissBanner() {
        guard banner == .enabled else { return }
        banner = .idle
    }

    /// At launch: `reconcile`, then `checkInstalled` (D37).
    func startLaunchReconcile() {
        guard launchReconcile == nil else { return }
        let installer = self.installer
        launchReconcile = Task { @MainActor [weak self] in
            do {
                let outcome = try await installer.reconcile()
                installLogger.notice(
                    "event=launch-reconcile outcome=\(String(describing: outcome), privacy: .public)"
                )
            } catch {
                installLogger.error(
                    "event=launch-reconcile-failed \(LoggedError.words(error), privacy: .public)")
            }
            self?.checkInstalled()
        }
    }

    /// The launch reconcile, when one was started (tests wait for it).
    func launchReconcileFinished() async {
        await launchReconcile?.value
    }

    /// Checks the installed input method's signature, at launch and whenever the app becomes
    /// active; only the owner copy checks (D37).
    func checkInstalled() {
        installedChecks += 1
        #if DEBUG
            if tamperedPinned { return }
        #endif
        guard reinstall != .working else { return }
        guard installer.isOwnerCopy else {
            installedTampered = false
            reinstall = .idle
            return
        }
        installedTampered = !installer.installedIsGenuine()
        if !installedTampered { reinstall = .idle }
    }

    /// "Reinstall" on the tampered banner, which only the owner copy shows (D37).
    func reinstallInputMethod() async {
        guard reinstall != .working, installer.isOwnerCopy else { return }
        #if DEBUG
            // Captures never touch the real copy.
            if tamperedPinned { return }
        #endif
        reinstall = .working
        do {
            try await installer.install()
            reinstall = .idle
        } catch {
            installLogger.error(
                "event=reinstall-failed \(LoggedError.words(error), privacy: .public)")
            reinstall = .failed
        }
        installedTampered = !installer.installedIsGenuine()
        if installedTampered { reinstall = .failed }
        installedChecks += 1
    }

    #if DEBUG
        /// Captures (`--tampered`): shows the banner and keeps it, whatever is installed.
        func forceTampered() {
            tamperedPinned = true
            installedTampered = true
        }
    #endif

    /// Drops the "not enabled" guidance once Lynk Key is on, e.g. added by hand.
    func inputSourcesChanged(isEnabled: Bool?) {
        if isEnabled == true, banner == .notEnabled || banner == .failed { banner = .idle }
    }

    // MARK: Uninstall (D16)

    enum UninstallOutcome: Equatable {
        case done(UninstallReport)
        case failed
    }

    /// "Uninstall…": the confirmation alert, then `uninstall`.
    func confirmUninstall(in window: NSWindow?) {
        guard !isUninstalling else { return }
        let (alert, deleteData) = UninstallAlert.confirmation()
        UninstallAlert.present(alert, in: window) { [weak self] response in
            guard response == .alertFirstButtonReturn, let self else { return }
            let delete = deleteData.state == .on
            Task { await self.uninstall(deleteSettings: delete, window: window) }
        }
    }

    /// Moves LynkKey.app itself to the Trash (D16); false when macOS refuses, e.g. from a disk
    /// image.
    private static func moveAppToTrash(_ app: URL) -> Bool {
        do {
            try FileManager.default.trashItem(at: app, resultingItemURL: nil)
            installLogger.notice("event=uninstall-app-trashed")
            return true
        } catch {
            installLogger.error(
                "event=uninstall-app-not-trashed \(LoggedError.words(error), privacy: .public)")
            return false
        }
    }

    /// The whole removal with its alerts: prepare, wait for the user, finish.
    func uninstall(deleteSettings: Bool, window: NSWindow?) async {
        switch await performUninstall(deleteSettings: deleteSettings) {
        case nil: break
        case .done(let report):
            // Built before the app moves: from the Trash, Bundle.main no longer finds its
            // string tables.
            let app = Bundle.main.bundleURL
            let removed = UninstallAlert.done(report, appMovedToTrash: true)
            let leftBehind = UninstallAlert.done(report, appMovedToTrash: false)
            LoginStart.remove()
            let appMovedToTrash = Self.moveAppToTrash(app)
            UninstallAlert.present(appMovedToTrash ? removed : leftBehind, in: window) { _ in
                if !appMovedToTrash {
                    NSWorkspace.shared.activateFileViewerSelecting([app])
                }
                NSApp.terminate(nil)
            }
        case .failed:
            UninstallAlert.present(UninstallAlert.failed(), in: window) { _ in }
        }
    }

    /// The removal without the alerts.
    func performUninstall(deleteSettings: Bool) async -> UninstallOutcome? {
        guard !isUninstalling else { return nil }
        isUninstalling = true
        defer { isUninstalling = false }
        do {
            return .done(try await installer.uninstall(deleteSettings: deleteSettings))
        } catch {
            installLogger.error(
                "event=uninstall-failed \(LoggedError.words(error), privacy: .public)")
            return .failed
        }
    }
}

extension EnvironmentValues {
    @Entry var inputMethodActions: InputMethodActions?
}

/// The uninstall alerts (mockups "ConfirmDialogs", "UninstallDone"), drawn by the system
/// (D9).
@MainActor
enum UninstallAlert {
    /// The confirmation, and its "Also delete settings and app rules" checkbox (off).
    static func confirmation() -> (NSAlert, NSButton) {
        let alert = NSAlert()
        alert.messageText = String(localized: "Uninstall Lynk Key?")
        let ui = SystemUINames.system()
        alert.informativeText = String(
            localized:
                "The app and its input method are moved to \(ui.trash). You’ll type with your other keyboard."
        )
        let remove = alert.addButton(withTitle: String(localized: "Uninstall"))
        remove.hasDestructiveAction = true
        // Return must not remove Lynk Key: no default button; Esc cancels.
        remove.keyEquivalent = ""
        let cancel = alert.addButton(withTitle: String(localized: "Cancel"))
        cancel.keyEquivalent = "\u{1b}"
        alert.showsSuppressionButton = true
        let checkbox = alert.suppressionButton!
        checkbox.title = String(localized: "Also delete settings and app rules")
        checkbox.state = .off
        return (alert, checkbox)
    }

    /// The result. Without `appMovedToTrash` its button reveals the app in Finder.
    static func done(_ report: UninstallReport, appMovedToTrash: Bool) -> NSAlert {
        let alert = NSAlert()
        let ui = SystemUINames.system()
        var lines: [String] = []
        if appMovedToTrash {
            alert.messageText = String(localized: "Lynk was removed")
            lines.append(
                report.movedToTrash
                    ? String(
                        localized: "Lynk’s input method and app were moved to \(ui.trash).")
                    : String(localized: "The Lynk Key app was moved to \(ui.trash)."))
        } else {
            alert.messageText = String(localized: "Lynk’s input method was removed")
            if report.movedToTrash {
                lines.append(String(localized: "The input method was moved to \(ui.trash)."))
            }
        }
        if report.dataDeleted {
            lines.append(String(localized: "Settings and app rules were deleted."))
        }
        if appMovedToTrash {
            alert.addButton(withTitle: String(localized: "Quit Lynk Key"))
        } else {
            lines.append(
                String(
                    localized:
                        "Lynk couldn’t move the app itself, so drag Lynk Key to \(ui.trash) in the Finder window that opens."
                ))
            alert.addButton(withTitle: String(localized: "Show in Finder"))
        }
        alert.informativeText = lines.joined(separator: " ")
        return alert
    }

    static func failed() -> NSAlert {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = String(localized: "Couldn’t Remove Lynk")
        let ui = SystemUINames.system()
        alert.informativeText = String(
            localized:
                "Try again, or drag Lynk Key from \(ui.applications) to \(ui.trash)."
        )
        alert.addButton(withTitle: String(localized: "OK"))
        return alert
    }

    /// App-modal, not a sheet: macOS 26+ draws the mockup's centered alert only app-modal.
    static func present(
        _ alert: NSAlert, in window: NSWindow?,
        then handler: @escaping @MainActor (NSApplication.ModalResponse) -> Void
    ) {
        window?.makeKeyAndOrderFront(nil)
        // After the button's action returns, so SwiftUI is not inside a modal loop.
        DispatchQueue.main.async {
            MainActor.assumeIsolated { handler(alert.runModal()) }
        }
    }
}
