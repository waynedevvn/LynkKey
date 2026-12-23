import AppKit
import Carbon
import LynkKeyShared
import Security
import os

// The real `InputMethodInstaller` (D14, D16, D37, N4; docs/internal/research/InputMethodInstall.md
// sections 1–6). It reaches the system only through the protocols below, so tests drive
// every failure path with fakes. Lynk Key never selects itself as the input source and never
// switches it off: macOS blocks that from an app.

let installLogger = Logger(
    subsystem: Bundle.main.bundleIdentifier ?? "LynkKey", category: "install")

// MARK: - Interfaces

/// What the installer needs from an input method bundle's Info.plist.
struct InputMethodBundleInfo: Equatable, Sendable {
    let bundleID: String
    /// CFBundleVersion, for the log. Never compared (D37).
    let version: String?
    /// CFBundleShortVersionString, for display.
    let shortVersion: String?
    /// Input mode IDs declared in ComponentInputModeDict.
    let modeIDs: [String]

    /// The Vietnamese mode (D2, D24: "….LynkKey.vi").
    var vietnameseModeID: String {
        modeIDs.first { $0.hasSuffix(".vi") } ?? bundleID + ".vi"
    }

    /// The English mode (D2: "….LynkKey.en").
    var englishModeID: String? { modeIDs.first { $0.hasSuffix(".en") } }
}

@MainActor
protocol InputMethodFiles {
    /// The input method shipped inside the app; nil when missing or unreadable.
    var embedded: InputMethodBundleInfo? { get }
    /// Where the input method is installed (~/Library/Input Methods/LynkKeyInputMethod.app).
    var installedURL: URL { get }
    var isInstalled: Bool { get }
    /// The installed copy's Info.plist, read fresh from disk (no Bundle cache).
    var installed: InputMethodBundleInfo? { get }
    /// False when the installed copy fails `CodeSignature.isLynkKeyInputMethod`; true when
    /// nothing is installed.
    var installedIsGenuine: Bool { get }
    /// The installed copy's code directory hash equals the embedded one's at every
    /// architecture (D37). False when either cannot be read.
    var installedMatchesEmbedded: Bool { get }
    /// Puts the embedded bundle in place in one rename (`InputMethodBundleFiles.stageAndRename`).
    func installEmbedded() throws
    /// The same, but only swapping with a bundle installed at the rename; false, leaving
    /// nothing behind, when there is none.
    func replaceInstalledWithEmbedded() throws -> Bool
    func moveInstalledToTrash() throws
}

/// One input source as Text Input Sources reports it.
struct InputSourceEntry: Equatable, Sendable {
    let id: String
    let bundleID: String?
    /// An input mode (kTISTypeKeyboardInputMode), as opposed to the parent input method.
    let isMode: Bool
    let name: String
}

@MainActor
protocol TextInputSources: AnyObject {
    func register(_ url: URL) -> OSStatus
    /// Sources of `bundleID`; `includeDisabled` false returns the enabled ones only.
    func sources(bundleID: String, includeDisabled: Bool) -> [InputSourceEntry]
    func enable(_ id: String) -> OSStatus
    func current() -> InputSourceEntry?
    /// The IDs of `bundleID` macOS has stored as enabled (`AppleEnabledThirdPartyInputSources`;
    /// the parent's ID is the bundle ID): what the next login enables and the user's "–"
    /// removes. This process's TIS list can disagree with it for a while.
    func storedEnabledIDs(bundleID: String) -> Set<String>
    /// The same with what "–" left behind (`SystemTextInputSources.enabledIDs`).
    func storedEntries(bundleID: String) -> Set<String>
}

@MainActor
protocol InputMethodProcesses: AnyObject {
    func isRunning(bundleID: String) -> Bool
    /// Darwin notification the input method exits on (`InputMethodLifecycle`).
    func requestQuit(bundleID: String)
    /// Last resort when the request is not heard: ends Lynk Key's own input method process only.
    func forceQuit(bundleID: String)
    /// Starts the input method as the system would (`SystemInputMethodProcesses.launch`);
    /// returns once the process runs, the request failed or a short wait ran out.
    func launch(bundleURL: URL, bundleID: String) async -> InputMethodLaunch
}

/// What came of starting the input method after a replace (D37).
enum InputMethodLaunch: Equatable, Sendable {
    case started
    /// `open` failed: its exit status, or the error code when it could not run.
    case failed(code: Int)
    /// No answer within `SystemInputMethodProcesses.launchTimeout`.
    case timedOut

    /// The word for the log (D8).
    var word: String {
        switch self {
        case .started: "started"
        case .failed: "failed"
        case .timedOut: "timeout"
        }
    }
}

/// What "Turn On Lynk Key" and uninstall need from System Settings (D37;
/// docs/internal/research/InputMethodInstall.md sections 2 and 5).
@MainActor
protocol SystemSettingsControl: AnyObject {
    /// Deletes the input source cache of System Settings' Keyboard extension.
    func clearKeyboardCache() -> (removed: Int, failed: Int)
    var isRunning: Bool { get }
    /// Asks to quit, never forces.
    func terminate()
}

/// Counts of one pass over the input source caches, for the log.
struct InputSourceCacheCounts: Equatable, Sendable {
    /// `.kbdx` files read (verification pass only).
    var checked = 0
    /// Caches that do not list the input method (verification pass only).
    var stale = 0
    /// Cache files deleted.
    var removed = 0
    /// Folders, `.kbdx` files or cache files that could not be listed, read or removed;
    /// skipped, never an error of the caller.
    var failed = 0
}

/// The input source list caches of every app (D37; docs/internal/research/InputMethodInstall.md
/// section 3). Each sandboxed app keeps `com.apple.IntlDataCache.le*` in its own subfolder of
/// the user cache folder and uses it as is, even after a relaunch; a missing cache is rebuilt
/// at the next `TISRegisterInputSource`. The shared cache in the root refreshes itself.
@MainActor
protocol InputSourceCaches {
    /// Deletes `com.apple.IntlDataCache.le*` in every immediate subfolder of the user
    /// cache folder.
    func clearAll() -> InputSourceCacheCounts
    /// Reads every subfolder's `com.apple.IntlDataCache.le.kbdx` that is readable and
    /// deletes the caches whose bytes do not contain `marker` (UTF-8).
    func removeCaches(notMentioning marker: String) -> InputSourceCacheCounts
}

/// Code directory hash (cdhash) of each architecture slice of a bundle's main executable,
/// keyed "<cputype>/<cpusubtype>" (a universal bundle has one per slice).
typealias CodeHashes = [String: Data]

/// Whether the running copy of Lynk Key is the owner copy of the installed input method (D37).
@MainActor
protocol OwnerCopyCheck {
    var runningCopyIsOwner: Bool { get }
}

// MARK: - Installer

@MainActor
final class SystemInputMethodInstaller: InputMethodInstaller {
    private let files: InputMethodFiles
    private let owner: OwnerCopyCheck
    private let sources: TextInputSources
    private let processes: InputMethodProcesses
    private let settings: SystemSettingsControl
    private let caches: InputSourceCaches
    /// Deletes the App Group data (settings, app rules); true on success.
    private let deleteSharedData: @MainActor () -> Bool
    private let giveBackInputMenu: @MainActor () -> Void
    /// Puts Lynk Key in front again, after System Settings.
    private let comeBack: @MainActor () -> Void
    private let pause: @MainActor (Duration) async -> Void
    private let openInputSources: @MainActor () -> Void

    /// How long `enable()` waits for the user to read and click the "Allow" dialog.
    var enableTimeout: Duration = .seconds(60)
    /// How long System Settings has to quit on request before `enable()` goes on.
    var settingsQuitTimeout: Duration = .seconds(5)
    /// How long the input method has to quit on request before it is ended.
    var quitTimeout: Duration = .seconds(2)
    // Polls, not `kTISNotifyEnabledKeyboardInputSourcesChanged`: whether it arrives after the
    // stored list is readable is unknown. The intervals are not measured.
    /// How often uninstall looks for the user to have removed Lynk Key from the input sources.
    var removalPollInterval: Duration = .milliseconds(500)
    /// Interval of the `isRunning` polls in `quitSystemSettings` and `stopInputMethod`.
    private let pollInterval: Duration = .milliseconds(100)
    /// Interval of the stored-entry poll in `enable()`.
    private let enablePollInterval: Duration = .milliseconds(250)

    init(
        files: InputMethodFiles, owner: OwnerCopyCheck, sources: TextInputSources,
        processes: InputMethodProcesses,
        settings: SystemSettingsControl, caches: InputSourceCaches,
        deleteSharedData: @escaping @MainActor () -> Bool,
        giveBackInputMenu: @escaping @MainActor () -> Void = {},
        comeBack: @escaping @MainActor () -> Void = {},
        openInputSources: @escaping @MainActor () -> Void = { SystemSettings.openInputSources() },
        pause: @escaping @MainActor (Duration) async -> Void = { try? await Task.sleep(for: $0) }
    ) {
        self.files = files
        self.owner = owner
        self.sources = sources
        self.processes = processes
        self.settings = settings
        self.caches = caches
        self.deleteSharedData = deleteSharedData
        self.giveBackInputMenu = giveBackInputMenu
        self.comeBack = comeBack
        self.openInputSources = openInputSources
        self.pause = pause
    }

    /// The installer on the real system.
    static func standard() -> SystemInputMethodInstaller {
        SystemInputMethodInstaller(
            files: InputMethodBundleFiles.standard(),
            owner: ApplicationsOwnerCopy.standard(),
            sources: SystemTextInputSources(),
            processes: SystemInputMethodProcesses(),
            settings: SystemSettingsProcess(),
            caches: UserInputSourceCaches.standard(),
            deleteSharedData: SharedData.delete,
            giveBackInputMenu: SharedData.giveBackInputMenu,
            comeBack: { NSApp.activate(ignoringOtherApps: true) })
    }

    func status() -> InputMethodStatus {
        guard let embedded = files.embedded else { return .unknown }
        guard files.isInstalled else { return .notInstalled }
        let mode = embedded.vietnameseModeID
        guard isEnabled(mode, of: embedded.bundleID) else {
            return .installed(version: files.installed?.shortVersion)
        }
        return sources.current()?.id == mode ? .selected : .enabled
    }

    var isOwnerCopy: Bool { owner.runningCopyIsOwner }

    func install() async throws {
        // D37: only the owner copy copies the input method.
        guard owner.runningCopyIsOwner else {
            installLogger.notice("event=install-refused reason=not-owner-copy")
            throw InputMethodInstallerError.notOwnerCopy
        }
        guard let embedded = files.embedded else { throw InputMethodInstallerError.unavailable }
        try files.installEmbedded()
        installLogger.notice("event=installed version=\(embedded.version ?? "?", privacy: .public)")
        // A process still running from an older copy keeps the old code until it exits.
        let stop = await stopInputMethod(embedded.bundleID)
        let status = sources.register(files.installedURL)
        installLogger.notice("event=register status=\(status)")
        guard status == noErr else {
            throw InputMethodInstallerError.failed("TISRegisterInputSource \(status)")
        }
        if let launch = await startReplacement(after: stop, bundleID: embedded.bundleID) {
            installLogger.notice("event=install-launch result=\(launch.word, privacy: .public)")
        }
    }

    func enable() async throws -> EnableOutcome {
        guard let embedded = files.embedded else { throw InputMethodInstallerError.unavailable }
        guard files.isInstalled else { throw InputMethodInstallerError.failed("not installed") }
        // D37: never turn on an input method known not to be Lynk Key's own; only the owner copy
        // checks.
        if owner.runningCopyIsOwner, !files.installedIsGenuine {
            installLogger.error("event=enable-refused reason=bad-signature")
            return .needsReinstall
        }
        let bundleID = embedded.bundleID
        let mode = embedded.vietnameseModeID

        // Right before registering, which rebuilds the caches (`InputSourceCaches`): an app may
        // rebuild one in between (`refreshStaleCaches`).
        let cleared = caches.clearAll()
        installLogger.notice(
            "event=enable-caches-cleared removed=\(cleared.removed) failed=\(cleared.failed)")

        // Registering makes TIS list a bundle installed in this session (D37).
        let registered = sources.register(files.installedURL)
        installLogger.notice("event=enable-register status=\(registered)")
        guard !sources.sources(bundleID: bundleID, includeDisabled: true).isEmpty else {
            installLogger.notice("event=enable-not-listed")
            return .notListed
        }

        if isEnabled(mode, of: bundleID) {
            installLogger.notice("event=enable-already-stored")
            enableEnglish(embedded)
            refreshStaleCaches()
            return .enabled
        }

        // System Settings handles the enable request only when it builds the Keyboard
        // extension afresh (InputMethodInstall.md section 2.1).
        await quitSystemSettings()

        // Asking for the parent stores it with the modes that are on by default, which are both.
        // When an entry of one mode was left behind (`enabledIDs(of:in:)`), macOS brings back that
        // mode alone, so the Vietnamese one is asked for. Each request opens System Settings, so a
        // second one is made only when the first did a part.
        let before = sources.storedEntries(bundleID: bundleID)
        var requests = before.isEmpty ? [bundleID, mode] : [mode, bundleID]
        func ask() {
            let id = requests.removeFirst()
            let status = sources.enable(id)
            installLogger.notice("event=enable id=\(id, privacy: .public) status=\(status)")
        }
        ask()
        var readsOfAPart = 0

        // TISEnableInputSource returns 0 whatever the user does: wait for the stored entry
        // (N5). "Try Again" cancels the wait.
        var waited: Duration = .zero
        while true {
            try Task.checkCancellation()
            if isEnabled(mode, of: bundleID) {
                installLogger.notice("event=enable-stored waited=\(waited.components.seconds)s")
                enableEnglish(embedded)
                refreshStaleCaches()
                // It was opened for the question only, and stands in front of Lynk Key.
                if settings.isRunning { settings.terminate() }
                comeBack()
                return .enabled
            }
            // The parent and its modes may be stored one after the other.
            if !requests.isEmpty, sources.storedEntries(bundleID: bundleID) != before {
                readsOfAPart += 1
            }
            if readsOfAPart > 2 {
                (readsOfAPart, waited) = (0, .zero)
                await quitSystemSettings()
                ask()
                continue
            }
            if waited >= enableTimeout { break }
            await pause(enablePollInterval)
            waited += enablePollInterval
        }
        installLogger.notice("event=enable-timeout waited=\(waited.components.seconds)s")
        return .notEnabled
    }

    /// English comes with Vietnamese (D2): macOS calls Lynk Key only while a source of its own is
    /// selected, so with ABC there is no help with English. Off here means the user had only
    /// Vietnamese turned on.
    private func enableEnglish(_ embedded: InputMethodBundleInfo) {
        guard let mode = embedded.englishModeID, !isEnabled(mode, of: embedded.bundleID) else {
            return
        }
        let status = sources.enable(mode)
        installLogger.notice("event=enable-english status=\(status)")
    }

    func installedIsGenuine() -> Bool {
        let genuine = files.installedIsGenuine
        if !genuine { installLogger.error("event=installed-not-genuine") }
        return genuine
    }

    func reconcile() async throws -> ReconcileOutcome {
        guard owner.runningCopyIsOwner else { return .notOwnerCopy }
        guard let embedded = files.embedded else { throw InputMethodInstallerError.unavailable }
        guard files.isInstalled else { return .notInstalled }
        guard let installed = files.installed else {
            return .skipped("installed bundle unreadable")
        }
        guard installed.bundleID == embedded.bundleID else {
            // D37: IDs never change between versions, so this is another install.
            return .skipped("bundle ID \(installed.bundleID)")
        }
        // D37: never replaced silently; the "Reinstall" banner lets the user decide.
        guard files.installedIsGenuine else {
            installLogger.error("event=reconcile-bad-signature")
            return .badSignature
        }
        guard !files.installedMatchesEmbedded else { return .alreadyCurrent }
        // Swap only: an uninstall since the checks above must not be undone (D16, D37).
        guard try files.replaceInstalledWithEmbedded() else {
            installLogger.notice("event=reconcile-gone")
            return .notInstalled
        }
        // The old process keeps the old code mapped until it quits.
        let stop = await stopInputMethod(embedded.bundleID)
        let status = sources.register(files.installedURL)
        let launch = await startReplacement(after: stop, bundleID: embedded.bundleID)
        installLogger.notice(
            "event=reconcile-replaced from=\(installed.version ?? "?", privacy: .public) to=\(embedded.version ?? "?", privacy: .public) register=\(status) launch=\(launch?.word ?? "none", privacy: .public)"
        )
        return .replaced
    }

    func isListedInInputSources() -> Bool {
        guard let embedded = files.embedded else { return true }
        return !sources.storedEnabledIDs(bundleID: embedded.bundleID).isEmpty
    }

    func prepareUninstall() async throws {
        guard files.embedded != nil else { throw InputMethodInstallerError.unavailable }
        // Only opens the list: "–" works for the selected source too, and macOS then selects
        // a keyboard itself (macOS 27.2).
        openInputSources()
        installLogger.notice("event=uninstall-prepared")
    }

    func waitUntilRemovedFromInputSources() async throws {
        guard let embedded = files.embedded else { throw InputMethodInstallerError.unavailable }
        while true {
            try Task.checkCancellation()
            if sources.storedEnabledIDs(bundleID: embedded.bundleID).isEmpty { return }
            await pause(removalPollInterval)
        }
    }

    func finishUninstall(deleteSettings: Bool) async throws -> UninstallReport {
        guard let embedded = files.embedded else { throw InputMethodInstallerError.unavailable }
        let bundleID = embedded.bundleID
        // A bundle gone before the user removed Lynk Key leaves an entry nobody can remove (D16).
        let stored = sources.storedEnabledIDs(bundleID: bundleID)
        guard stored.isEmpty else {
            installLogger.error(
                "event=uninstall-still-stored ids=\(stored.sorted(), privacy: .public)")
            throw InputMethodInstallerError.stillListed
        }
        var report = UninstallReport()

        // Trash first: the input method quits only once its bundle is gone
        // (`InputMethodLifecycle`).
        if files.isInstalled {
            try files.moveInstalledToTrash()
            report.movedToTrash = true
        }
        await stopInputMethod(bundleID)

        // Otherwise System Settings' "+" list keeps a nameless row until a logout (D37;
        // docs/internal/research/InputMethodInstall.md section 5.1).
        let cache = settings.clearKeyboardCache()
        installLogger.notice(
            "event=uninstall-cache-cleared removed=\(cache.removed) failed=\(cache.failed)")

        giveBackInputMenu()
        if deleteSettings {
            report.dataDeleted = deleteSharedData()
        }
        report.stillEnabled = !sources.storedEnabledIDs(bundleID: bundleID).isEmpty
        installLogger.notice(
            "event=uninstalled stillEnabled=\(report.stillEnabled) dataDeleted=\(report.dataDeleted)"
        )
        return report
    }

    // MARK: Helpers

    /// The mode is among the entries macOS stored as enabled. Not TIS's flag: it is true
    /// right after `TISRegisterInputSource` and can stay true after the source is gone
    /// (InputMethodInstall.md section 4).
    private func isEnabled(_ mode: String, of bundleID: String) -> Bool {
        sources.storedEnabledIDs(bundleID: bundleID).contains(mode)
    }

    /// Once Lynk Key is enabled, removes caches an app rebuilt without Lynk Key between the clearing and
    /// the register, and registers once more so they are rebuilt (D37). Never changes the
    /// outcome of `enable()`.
    ///
    /// Heuristic on an undocumented format: a cache that lists the input method contains its
    /// path ".../Input Methods/LynkKeyInputMethod.app" as UTF-8 (InputMethodInstall.md section 3.2).
    private func refreshStaleCaches() {
        let url = files.installedURL
        let marker = url.deletingLastPathComponent().lastPathComponent + "/" + url.lastPathComponent
        let pass = caches.removeCaches(notMentioning: marker)
        installLogger.notice(
            "event=enable-caches-checked checked=\(pass.checked) stale=\(pass.stale) removed=\(pass.removed) failed=\(pass.failed)"
        )
        guard pass.stale > 0 else { return }
        let status = sources.register(url)
        installLogger.notice("event=enable-register-again status=\(status)")
    }

    /// Asks System Settings to quit (never forced) and waits up to `settingsQuitTimeout`.
    private func quitSystemSettings() async {
        guard settings.isRunning else {
            installLogger.notice("event=enable-settings-not-running")
            return
        }
        settings.terminate()
        var waited: Duration = .zero
        while settings.isRunning, waited < settingsQuitTimeout {
            await pause(pollInterval)
            waited += pollInterval
        }
        if settings.isRunning {
            installLogger.notice("event=enable-settings-still-running")
        } else {
            installLogger.notice("event=enable-settings-quit")
        }
    }

    /// What `stopInputMethod` found and did.
    private enum InputMethodStop {
        case notRunning
        case stopped
        case stillRunning
    }

    /// Asks the input method to quit, waits up to `quitTimeout`, then ends it.
    @discardableResult
    private func stopInputMethod(_ bundleID: String) async -> InputMethodStop {
        guard processes.isRunning(bundleID: bundleID) else { return .notRunning }
        processes.requestQuit(bundleID: bundleID)
        var waited: Duration = .zero
        while waited < quitTimeout {
            await pause(pollInterval)
            waited += pollInterval
            if !processes.isRunning(bundleID: bundleID) { return .stopped }
        }
        installLogger.notice("event=quit-timeout, ending the input method")
        processes.forceQuit(bundleID: bundleID)
        for _ in 0..<10 {
            await pause(pollInterval)
            if !processes.isRunning(bundleID: bundleID) { return .stopped }
        }
        installLogger.error("event=still-running")
        return .stillRunning
    }

    /// Starts the replaced input method when a process of the old one was stopped; nil when
    /// nothing was started. Otherwise macOS starts it at the next key, and the keys typed
    /// meanwhile reach the app raw (docs/internal/research/IMKCapabilities.md section 4.5).
    private func startReplacement(after stop: InputMethodStop, bundleID: String) async
        -> InputMethodLaunch?
    {
        guard stop == .stopped else { return nil }
        let launch = await processes.launch(bundleURL: files.installedURL, bundleID: bundleID)
        if case .failed(let code) = launch {
            installLogger.error("event=launch-failed code=\(code)")
        }
        return launch
    }
}

// MARK: - Files

/// The real bundle files. Directories are parameters so tests run on a temp folder.
struct InputMethodBundleFiles: InputMethodFiles {
    let embeddedURL: URL
    let directory: URL
    var verifySignature: (URL) -> Bool = CodeSignature.isLynkKeyInputMethod
    var codeHashes: (URL) -> CodeHashes? = CodeSignature.codeHashes
    var trash: (URL) throws -> Void = {
        try FileManager.default.trashItem(at: $0, resultingItemURL: nil)
    }

    nonisolated static let standardEmbeddedURL = Bundle.main.bundleURL.appendingPathComponent(
        "Contents/Library/Input Methods/LynkKeyInputMethod.app")
    nonisolated static let standardDirectory = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Input Methods")

    static func standard() -> InputMethodBundleFiles {
        InputMethodBundleFiles(embeddedURL: standardEmbeddedURL, directory: standardDirectory)
    }

    /// Same file name as inside the app (D37: never changes).
    var installedURL: URL { directory.appendingPathComponent(embeddedURL.lastPathComponent) }

    var embedded: InputMethodBundleInfo? {
        let info = Self.info(at: embeddedURL)
        if info == nil, logOnce.firstTime("embedded-unreadable") {
            installLogger.fault("event=embedded-unreadable")
        }
        return info
    }
    var installed: InputMethodBundleInfo? { Self.info(at: installedURL) }
    var isInstalled: Bool {
        (try? installedURL.checkResourceIsReachable()) == true
    }
    var installedIsGenuine: Bool { !isInstalled || verifySignature(installedURL) }
    var installedMatchesEmbedded: Bool {
        guard let installed = codeHashes(installedURL), let embedded = codeHashes(embeddedURL)
        else { return false }
        return CodeSignature.sameCode(installed, embedded)
    }

    nonisolated static func info(at url: URL) -> InputMethodBundleInfo? {
        let plist = url.appendingPathComponent("Contents/Info.plist")
        guard let data = try? Data(contentsOf: plist),
            let dict = try? PropertyListSerialization.propertyList(from: data, format: nil)
                as? [String: Any],
            let bundleID = dict["CFBundleIdentifier"] as? String, !bundleID.isEmpty
        else { return nil }
        let modes =
            (dict["ComponentInputModeDict"] as? [String: Any])?["tsInputModeListKey"]
            as? [String: Any]
        return InputMethodBundleInfo(
            bundleID: bundleID,
            version: dict["CFBundleVersion"] as? String,
            shortVersion: dict["CFBundleShortVersionString"] as? String,
            modeIDs: modes.map { $0.keys.sorted() } ?? [])
    }

    func installEmbedded() throws {
        _ = try stageAndRename(swapOnly: false)
    }

    func replaceInstalledWithEmbedded() throws -> Bool {
        try stageAndRename(swapOnly: true)
    }

    /// Copies the embedded bundle to a hidden staging folder, clears quarantine, checks the
    /// signature and renames it to `installedURL`. True when the embedded bundle is in place;
    /// with `swapOnly`, false when no bundle was there to swap with.
    private func stageAndRename(swapOnly: Bool) throws -> Bool {
        let fm = FileManager.default
        guard (try? embeddedURL.checkResourceIsReachable()) == true else {
            installLogger.fault("event=install-embedded-missing")
            throw InputMethodInstallerError.unavailable
        }
        if swapOnly {
            // Nothing to swap with: no folder made, nothing staged.
            guard isInstalled else { return false }
        } else {
            try logged("install-folder-failed") {
                try fm.createDirectory(at: directory, withIntermediateDirectories: true)
            }
        }
        // Hidden, no ".app": Text Input Sources does not pick up the staging copy.
        let staging = directory.appendingPathComponent(
            ".LynkKeyInputMethod-staging-\(UUID().uuidString)")
        defer { removeStaging(staging) }
        try logged("install-copy-failed") { try fm.copyItem(at: embeddedURL, to: staging) }
        Quarantine.clear(staging)
        guard verifySignature(staging) else {
            installLogger.error("event=install-staged-bad-signature")
            throw InputMethodInstallerError.invalidSignature
        }
        // One atomic swap, so the running process never sees half a bundle; the old bundle
        // lands at `staging`. The rename itself tells whether the destination exists
        // (ENOENT), so nothing slips in between a check and the rename.
        if renamex_np(staging.path, installedURL.path, UInt32(RENAME_SWAP)) == 0 { return true }
        let swapError = errno
        guard swapError == ENOENT else {
            installLogger.error("event=install-swap-failed errno=\(swapError)")
            throw InputMethodInstallerError.failed("swap errno \(swapError)")
        }
        guard !swapOnly else { return false }
        guard renamex_np(staging.path, installedURL.path, UInt32(RENAME_EXCL)) == 0 else {
            let renameError = errno
            installLogger.error("event=install-rename-failed errno=\(renameError)")
            throw InputMethodInstallerError.failed("rename errno \(renameError)")
        }
        return true
    }

    /// Runs `step`, logging its error as `event` before rethrowing it.
    private func logged(_ event: String, _ step: () throws -> Void) throws {
        do {
            try step()
        } catch {
            installLogger.error(
                "event=\(event, privacy: .public) \(LoggedError.words(error), privacy: .public)")
            throw error
        }
    }

    /// Deletes the staging folder, which holds the replaced bundle after a swap and is gone
    /// after a first install.
    private func removeStaging(_ staging: URL) {
        let fm = FileManager.default
        guard fm.fileExists(atPath: staging.path) else { return }
        do {
            try fm.removeItem(at: staging)
        } catch {
            installLogger.error(
                "event=install-staging-left \(LoggedError.words(error), privacy: .public)")
        }
    }

    func moveInstalledToTrash() throws {
        try trash(installedURL)
    }
}

/// `com.apple.quarantine` on files the app copies (D37: an unsandboxed app may clear it).
enum Quarantine {
    static let attribute = "com.apple.quarantine"

    /// Removes the attribute from `url` and everything inside it.
    static func clear(_ url: URL) {
        var failed = 0
        var lastErrno: Int32 = 0
        func remove(_ item: URL) {
            // ENOATTR: the item had no quarantine to clear.
            guard removexattr(item.path, attribute, XATTR_NOFOLLOW) != 0, errno != ENOATTR else {
                return
            }
            failed += 1
            lastErrno = errno
        }
        remove(url)
        if let items = FileManager.default.enumerator(at: url, includingPropertiesForKeys: nil) {
            for case let item as URL in items { remove(item) }
        } else {
            installLogger.error("event=quarantine-unlisted")
        }
        if failed > 0 {
            installLogger.error("event=quarantine-clear-failed failed=\(failed) errno=\(lastErrno)")
        }
    }

    static func isSet(_ url: URL) -> Bool {
        getxattr(url.path, attribute, nil, 0, 0, XATTR_NOFOLLOW) >= 0
    }
}

/// Code signature checks of the input method, staged or installed.
enum CodeSignature {
    /// Valid signature chaining to Apple, by this app's team, with the input method's
    /// identifier (D37). A requirement rather than a Team ID comparison: two ad-hoc signatures
    /// both lack a Team ID.
    static func isLynkKeyInputMethod(_ url: URL) -> Bool {
        guard let host = hostTeamID(),
            let identifier = InputMethodBundleFiles.info(
                at: InputMethodBundleFiles.standardEmbeddedURL)?.bundleID
        else {
            if logOnce.firstTime("signature-no-host-identity") {
                installLogger.fault("event=signature-no-host-identity")
            }
            return false
        }
        return isValid(url, requirement: requirementText(identifier: identifier, teamID: host))
    }

    /// The code requirement text; nil when a value is empty or cannot be quoted safely.
    static func requirementText(identifier: String, teamID: String) -> String? {
        let allowed = Set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-_")
        func quotable(_ value: String) -> Bool {
            !value.isEmpty && value.allSatisfy(allowed.contains)
        }
        guard quotable(identifier), quotable(teamID) else { return nil }
        return
            "anchor apple generic and identifier \"\(identifier)\" and certificate leaf[subject.OU] = \"\(teamID)\""
    }

    /// Whether the bundle at `url` is signed with get-task-allow, i.e. a Debug build (D8);
    /// nil when the signature is unreadable (N5). Not validated.
    static func hasGetTaskAllow(_ url: URL) -> Bool? {
        var code: SecStaticCode?
        var raw: CFDictionary?
        guard SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess, let code,
            SecCodeCopySigningInformation(
                code, SecCSFlags(rawValue: kSecCSSigningInformation), &raw) == errSecSuccess,
            let info = raw as? [String: Any], info[kSecCodeInfoIdentifier as String] != nil
        else { return nil }
        let entitlements = info[kSecCodeInfoEntitlementsDict as String] as? [String: Any]
        return entitlements?["com.apple.security.get-task-allow"] as? Bool == true
    }

    /// `url` is validly signed and meets `requirement`; false when there is no requirement.
    static func isValid(_ url: URL, requirement text: String?) -> Bool {
        var code: SecStaticCode?
        var requirement: SecRequirement?
        guard let text else {
            if logOnce.firstTime("signature-no-requirement") {
                installLogger.fault("event=signature-no-requirement")
            }
            return false
        }
        let requirementStatus = SecRequirementCreateWithString(text as CFString, [], &requirement)
        guard requirementStatus == errSecSuccess, let requirement else {
            if logOnce.firstTime("signature-requirement-failed") {
                installLogger.fault(
                    "event=signature-requirement-failed status=\(requirementStatus)")
            }
            return false
        }
        let codeStatus = SecStaticCodeCreateWithPath(url as CFURL, [], &code)
        guard codeStatus == errSecSuccess, let code else {
            if logOnce.firstTime("signature-unreadable") {
                installLogger.error("event=signature-unreadable status=\(codeStatus)")
            }
            return false
        }
        let flags = SecCSFlags(
            rawValue: SecCSFlags.RawValue(
                kSecCSCheckAllArchitectures | kSecCSCheckNestedCode | kSecCSStrictValidate))
        let status = SecStaticCodeCheckValidity(code, flags, requirement)
        if status != errSecSuccess {
            let theirs = teamID(of: code)
            installLogger.error(
                "event=signature-invalid status=\(status) theirs=\(theirs ?? "-", privacy: .public)"
            )
        }
        return status == errSecSuccess
    }

    /// The cdhash of every architecture slice of the bundle at `url` (D37); nil when any of
    /// them cannot be read. Not validated.
    static func codeHashes(of url: URL) -> CodeHashes? {
        guard let slices = MachOSlices.read(bundle: url), !slices.isEmpty else {
            logUnreadableHashes(step: "slices")
            return nil
        }
        var hashes: CodeHashes = [:]
        for slice in slices {
            // Both the type and the subtype: a file may hold two slices of one type
            // (arm64 and arm64e).
            let attributes =
                [
                    kSecCodeAttributeArchitecture: NSNumber(value: slice.cpuType),
                    kSecCodeAttributeSubarchitecture: NSNumber(value: slice.cpuSubtype),
                ] as CFDictionary
            var code: SecStaticCode?
            var info: CFDictionary?
            guard
                SecStaticCodeCreateWithPathAndAttributes(url as CFURL, [], attributes, &code)
                    == errSecSuccess, let code,
                SecCodeCopySigningInformation(code, [], &info) == errSecSuccess,
                let hash = (info as? [String: Any])?[kSecCodeInfoUnique as String] as? Data,
                !hash.isEmpty
            else {
                logUnreadableHashes(step: "signing")
                return nil
            }
            hashes["\(slice.cpuType)/\(slice.cpuSubtype)"] = hash
        }
        return hashes
    }

    /// Without hashes the owner copy is never recognised and the installed input method is
    /// never seen as current (D37). The check runs at every activation of the app.
    private static func logUnreadableHashes(step: String) {
        guard logOnce.firstTime("code-hashes-unreadable") else { return }
        installLogger.error("event=code-hashes-unreadable step=\(step, privacy: .public)")
    }

    /// The same slices, each with the same hash; empty is never the same.
    static func sameCode(_ a: CodeHashes, _ b: CodeHashes) -> Bool {
        !a.isEmpty && a == b
    }

    private static func teamID(of code: SecStaticCode) -> String? {
        var info: CFDictionary?
        guard
            SecCodeCopySigningInformation(
                code, SecCSFlags(rawValue: SecCSFlags.RawValue(kSecCSSigningInformation)), &info)
                == errSecSuccess,
            let dict = info as? [String: Any]
        else { return nil }
        return dict[kSecCodeInfoTeamIdentifier as String] as? String
    }

    private static func hostTeamID() -> String? {
        var me: SecCode?
        var staticMe: SecStaticCode?
        guard SecCodeCopySelf([], &me) == errSecSuccess, let me,
            SecCodeCopyStaticCode(me, [], &staticMe) == errSecSuccess, let staticMe
        else { return nil }
        return teamID(of: staticMe)
    }
}

/// The architecture slices of a bundle's main executable, read from the Mach-O headers
/// (<mach-o/fat.h>, <mach-o/loader.h>), fresh from disk (no `Bundle` cache).
enum MachOSlices {
    struct Slice: Equatable, Sendable {
        let cpuType: Int32
        let cpuSubtype: Int32
    }

    /// nil when the bundle has no readable Info.plist or executable.
    static func read(bundle url: URL) -> [Slice]? {
        let plist = url.appendingPathComponent("Contents/Info.plist")
        guard let data = try? Data(contentsOf: plist),
            let dict = try? PropertyListSerialization.propertyList(from: data, format: nil)
                as? [String: Any],
            let name = dict["CFBundleExecutable"] as? String, !name.isEmpty
        else { return nil }
        return read(
            executable: url.appendingPathComponent("Contents/MacOS").appendingPathComponent(name))
    }

    static func read(executable url: URL) -> [Slice]? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        guard let header = try? handle.read(upToCount: 4096) else { return nil }
        return parse(header)
    }

    /// `header`: the first bytes of the file. A universal file lists its slices big-endian
    /// (`fat_header`, then `fat_arch` or `fat_arch_64` entries); a thin one is one slice
    /// (`mach_header`, little-endian on every Mac this runs on).
    static func parse(_ header: Data) -> [Slice]? {
        let bytes = [UInt8](header)
        func word(_ offset: Int, bigEndian: Bool) -> UInt32? {
            guard offset >= 0, offset + 4 <= bytes.count else { return nil }
            let four = bytes[offset..<offset + 4]
            return (bigEndian ? Array(four) : four.reversed()).reduce(0) { $0 << 8 | UInt32($1) }
        }
        guard let magic = word(0, bigEndian: true) else { return nil }
        switch magic {
        case 0xCAFE_BABE, 0xCAFE_BABF:
            let entrySize = magic == 0xCAFE_BABE ? 20 : 32
            guard let count = word(4, bigEndian: true), count > 0, count <= 64 else { return nil }
            var slices: [Slice] = []
            for index in 0..<Int(count) {
                guard let type = word(8 + index * entrySize, bigEndian: true),
                    let subtype = word(12 + index * entrySize, bigEndian: true)
                else { return nil }
                slices.append(
                    Slice(cpuType: Int32(bitPattern: type), cpuSubtype: Int32(bitPattern: subtype)))
            }
            return slices
        case 0xCFFA_EDFE, 0xCEFA_EDFE:  // MH_MAGIC_64, MH_MAGIC as stored little-endian
            guard let type = word(4, bigEndian: false), let subtype = word(8, bigEndian: false)
            else { return nil }
            return [Slice(cpuType: Int32(bitPattern: type), cpuSubtype: Int32(bitPattern: subtype))]
        default:
            return nil
        }
    }
}

// MARK: - Owner copy

/// The owner copy of the installed input method (D37): the bundle with Lynk Key's bundle ID in the
/// first of `directories` that holds one. The running copy is the owner when its code hashes
/// match; its own path is never used, since macOS may run an app from a random path.
struct ApplicationsOwnerCopy: OwnerCopyCheck {
    let bundleID: String
    let directories: [URL]
    /// The running copy's code directory hashes; nil when unreadable.
    let runningHashes: () -> CodeHashes?
    var hashes: (URL) -> CodeHashes? = CodeSignature.codeHashes

    /// /Applications, then Applications in the real home folder (the app is not sandboxed).
    nonisolated static let standardDirectories = [
        URL(fileURLWithPath: "/Applications", isDirectory: true),
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(
            "Applications", isDirectory: true),
    ]

    static func standard() -> ApplicationsOwnerCopy {
        ApplicationsOwnerCopy(
            bundleID: Bundle.main.bundleIdentifier ?? "",
            directories: standardDirectories,
            // Every architecture, read from the bundle on disk.
            runningHashes: { CodeSignature.codeHashes(of: Bundle.main.bundleURL) })
    }

    /// The bundles with `bundleID` directly inside the first directory that has one, sorted
    /// by name.
    func candidates() -> [URL] {
        guard !bundleID.isEmpty else { return [] }
        let fm = FileManager.default
        for (index, directory) in directories.enumerated() {
            let items: [URL]
            do {
                items = try fm.contentsOfDirectory(
                    at: directory, includingPropertiesForKeys: [.isSymbolicLinkKey])
            } catch {
                if !LoggedError.isMissingFile(error),
                    logOnce.firstTime("applications-unlisted-\(index)")
                {
                    installLogger.error(
                        "event=applications-unlisted index=\(index) \(LoggedError.words(error), privacy: .public)"
                    )
                }
                continue
            }
            let found = items.filter { item in
                // The bundle itself, not a link to one elsewhere.
                item.pathExtension == "app"
                    && (try? item.resourceValues(forKeys: [.isSymbolicLinkKey]))?.isSymbolicLink
                        != true
                    && InputMethodBundleFiles.info(at: item)?.bundleID == bundleID
            }.sorted { $0.lastPathComponent < $1.lastPathComponent }
            if !found.isEmpty { return found }
        }
        return []
    }

    var runningCopyIsOwner: Bool {
        let candidates = candidates()
        guard !candidates.isEmpty, let running = runningHashes() else { return false }
        return candidates.contains { url in
            hashes(url).map { CodeSignature.sameCode($0, running) } ?? false
        }
    }
}

/// The App Group data (settings and app rules, `SettingsStore`).
enum SharedData {
    /// Shows the system's input menu again if Lynk Key hid it.
    static func giveBackInputMenu() {
        // Kept by the app itself up to 0.1.0 beta 3.
        SystemInputMenu(defaults: .standard).giveBack()
        if let store = SettingsStore.appGroup() {
            SystemInputMenu(defaults: store.defaults).giveBack()
        }
    }

    /// Deletes the App Group suite, then tells listeners. True on success.
    @MainActor
    static func delete() -> Bool {
        guard let suite = SettingsStore.appGroupIdentifier(),
            let store = SettingsStore.appGroup()
        else {
            installLogger.fault("event=shared-data-no-app-group")
            return false
        }
        store.defaults.removePersistentDomain(forName: suite)
        store.postChange()
        let deleted = store.defaults.data(forKey: SettingsStore.settingsKey) == nil
        if !deleted { installLogger.error("event=shared-data-not-deleted") }
        return deleted
    }
}

// MARK: - Text Input Sources

@MainActor
final class SystemTextInputSources: TextInputSources {
    func register(_ url: URL) -> OSStatus {
        TISRegisterInputSource(url as CFURL)
    }

    func sources(bundleID: String, includeDisabled: Bool) -> [InputSourceEntry] {
        list([kTISPropertyBundleID as String: bundleID], includeDisabled: includeDisabled).map(
            Self.entry)
    }

    func enable(_ id: String) -> OSStatus {
        guard let source = source(id) else { return OSStatus(paramErr) }
        return TISEnableInputSource(source)
    }

    func current() -> InputSourceEntry? {
        TISCopyCurrentKeyboardInputSource().map { Self.entry($0.takeRetainedValue()) }
    }

    func storedEnabledIDs(bundleID: String) -> Set<String> {
        Self.readStoredEnabledIDs(bundleID: bundleID)
    }

    func storedEntries(bundleID: String) -> Set<String> {
        Self.ids(of: bundleID, in: Self.readStored())
    }

    /// Shared with `InputSourceStatus.query`, so every "is Lynk Key on" answer comes from here.
    nonisolated static func readStoredEnabledIDs(bundleID: String) -> Set<String> {
        enabledIDs(of: bundleID, in: readStored())
    }

    nonisolated private static func readStored() -> [[String: Any]] {
        let domain = "com.apple.inputsources" as CFString
        CFPreferencesAppSynchronize(domain)
        return CFPreferencesCopyAppValue("AppleEnabledThirdPartyInputSources" as CFString, domain)
            as? [[String: Any]] ?? []
    }

    /// None without the parent's own entry: "–" on one mode removes the parent and leaves the
    /// other mode's entry behind, which System Settings no longer shows and nobody can remove.
    nonisolated static func enabledIDs(of bundleID: String, in entries: [[String: Any]])
        -> Set<String>
    {
        let ids = ids(of: bundleID, in: entries)
        return ids.contains(bundleID) ? ids : []
    }

    nonisolated private static func ids(of bundleID: String, in entries: [[String: Any]])
        -> Set<String>
    {
        Set(
            entries.filter { $0["Bundle ID"] as? String == bundleID }
                .map { $0["Input Mode"] as? String ?? bundleID })
    }

    private func list(_ filter: [String: Any], includeDisabled: Bool) -> [TISInputSource] {
        TISCreateInputSourceList(filter as CFDictionary, includeDisabled)?.takeRetainedValue()
            as? [TISInputSource] ?? []
    }

    private func source(_ id: String) -> TISInputSource? {
        list([kTISPropertyInputSourceID as String: id], includeDisabled: true).first
    }

    private static func entry(_ source: TISInputSource) -> InputSourceEntry {
        func string(_ key: CFString) -> String? {
            TISGetInputSourceProperty(source, key).map {
                Unmanaged<CFString>.fromOpaque($0).takeUnretainedValue() as String
            }
        }
        let id = string(kTISPropertyInputSourceID) ?? ""
        // A keyboard layout is named as the menu bar names it (`LayoutNames`); TIS's name
        // follows this process's language (Vietnamese), not the system's.
        let name = LayoutNames.system().displayName(
            sourceID: id, fallback: string(kTISPropertyLocalizedName) ?? "")
        return InputSourceEntry(
            id: id,
            bundleID: string(kTISPropertyBundleID),
            isMode: string(kTISPropertyInputSourceType) == (kTISTypeKeyboardInputMode as String),
            name: name)
    }
}

// MARK: - Processes

@MainActor
final class SystemInputMethodProcesses: InputMethodProcesses {
    func isRunning(bundleID: String) -> Bool {
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).contains {
            !$0.isTerminated
        }
    }

    func requestQuit(bundleID: String) {
        InputMethodLifecycle.requestQuit(inputMethodBundleID: bundleID)
    }

    func forceQuit(bundleID: String) {
        for app in NSRunningApplication.runningApplications(withBundleIdentifier: bundleID) {
            app.forceTerminate()
        }
    }

    /// How long `launch(bundleURL:bundleID:)` waits; it keeps `LynkKey --reconcile-input-method`
    /// alive until the input method runs.
    static let launchTimeout: Duration = .seconds(3)

    static let openTool = URL(fileURLWithPath: "/usr/bin/open")

    /// Starts the input method through `open` and answers `.started` once the process shows
    /// in `runningApplications`, since `open` exits before it runs. Through `NSWorkspace`,
    /// macOS 27 would keep LynkKey.app in the Dock as the owner of a background task
    /// (docs/internal/research/InputMethodInstall.md section 6); `open` sends no Apple event,
    /// so the input method takes it for a system launch (`LaunchOrigin`).
    func launch(bundleURL: URL, bundleID: String) async -> InputMethodLaunch {
        let open = Process()
        open.executableURL = Self.openTool
        // -g: leave the frontmost app in front; -j: launch hidden.
        open.arguments = ["-g", "-j", bundleURL.path]
        open.standardInput = FileHandle.nullDevice
        open.standardOutput = FileHandle.nullDevice
        open.standardError = FileHandle.nullDevice
        let requested = ContinuousClock.now
        let answer = FirstAnswer<InputMethodLaunch>()
        var observation: NSKeyValueObservation?
        let launch = await withCheckedContinuation { continuation in
            answer.wait(with: continuation)
            observation = NSWorkspace.shared.observe(\.runningApplications, options: [.initial]) {
                workspace, _ in
                if workspace.runningApplications.contains(where: { $0.bundleIdentifier == bundleID }
                ) {
                    answer.give(.started)
                }
            }
            open.terminationHandler = { finished in
                if finished.terminationStatus != 0 {
                    answer.give(.failed(code: Int(finished.terminationStatus)))
                }
            }
            do {
                try open.run()
            } catch {
                answer.give(.failed(code: (error as NSError).code))
            }
            Task {
                try? await Task.sleep(for: Self.launchTimeout)
                answer.give(.timedOut)
            }
        }
        observation?.invalidate()
        let waited = requested.duration(to: .now).components
        installLogger.notice(
            "event=launch-answer result=\(launch.word, privacy: .public) ms=\(waited.seconds * 1000 + waited.attoseconds / 1_000_000_000_000_000)"
        )
        return launch
    }
}

/// Resumes one continuation with whichever answer comes first; later answers are dropped.
private final class FirstAnswer<Value: Sendable>: Sendable {
    private let continuation = OSAllocatedUnfairLock<CheckedContinuation<Value, Never>?>(
        initialState: nil)

    func wait(with continuation: CheckedContinuation<Value, Never>) {
        self.continuation.withLock { $0 = continuation }
    }

    func give(_ value: Value) {
        let waiting = continuation.withLock { stored in
            defer { stored = nil }
            return stored
        }
        waiting?.resume(returning: value)
    }
}

// MARK: - System Settings

@MainActor
final class SystemSettingsProcess: SystemSettingsControl {
    static let bundleID = "com.apple.systempreferences"

    var isRunning: Bool {
        NSRunningApplication.runningApplications(withBundleIdentifier: Self.bundleID).contains {
            !$0.isTerminated
        }
    }

    func terminate() {
        for app in NSRunningApplication.runningApplications(withBundleIdentifier: Self.bundleID) {
            app.terminate()
        }
    }

    func clearKeyboardCache() -> (removed: Int, failed: Int) {
        guard let folder = Self.cacheFolder() else {
            installLogger.error("event=cache-folder-unknown")
            return (0, 0)
        }
        let fm = FileManager.default
        let names: [String]
        do {
            names = try fm.contentsOfDirectory(atPath: folder.path)
        } catch {
            // No folder: System Settings has not cached its Keyboard pane.
            guard !LoggedError.isMissingFile(error) else { return (0, 0) }
            installLogger.error(
                "event=settings-cache-unlisted \(LoggedError.words(error), privacy: .public)")
            return (0, 1)
        }
        var removed = 0
        var failed = 0
        for name in names where name.hasPrefix("com.apple.IntlDataCache.le") {
            do {
                try fm.removeItem(at: folder.appendingPathComponent(name))
                removed += 1
            } catch {
                failed += 1
                installLogger.error(
                    "event=cache-remove-failed name=\(name, privacy: .public) \(LoggedError.words(error), privacy: .public)"
                )
            }
        }
        return (removed, failed)
    }

    /// `$(getconf DARWIN_USER_CACHE_DIR)/com.apple.Keyboard-Settings.extension`.
    nonisolated static func cacheFolder() -> URL? {
        UserInputSourceCaches.userCacheFolder()?
            .appendingPathComponent("com.apple.Keyboard-Settings.extension", isDirectory: true)
    }
}

// MARK: - Input source caches

/// The real caches. `root` is a parameter so tests run on a temp folder.
struct UserInputSourceCaches: InputSourceCaches {
    static let prefix = "com.apple.IntlDataCache.le"
    static let index = prefix + ".kbdx"

    /// `$(getconf DARWIN_USER_CACHE_DIR)`; nil when unknown.
    let root: URL?

    static func standard() -> UserInputSourceCaches {
        UserInputSourceCaches(root: userCacheFolder())
    }

    nonisolated static func userCacheFolder() -> URL? {
        var buffer = [CChar](repeating: 0, count: Int(PATH_MAX) + 1)
        guard confstr(_CS_DARWIN_USER_CACHE_DIR, &buffer, buffer.count) > 0 else { return nil }
        let path = String(
            decoding: buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
        return URL(fileURLWithPath: path, isDirectory: true)
    }

    func clearAll() -> InputSourceCacheCounts {
        var counts = InputSourceCacheCounts()
        for folder in subfolders() {
            removeCacheFiles(in: folder, into: &counts)
        }
        return counts
    }

    func removeCaches(notMentioning marker: String) -> InputSourceCacheCounts {
        var counts = InputSourceCacheCounts()
        let needle = Data(marker.utf8)
        let fm = FileManager.default
        for folder in subfolders() {
            let index = folder.appendingPathComponent(Self.index)
            // Missing, or out of reach (some folders are protected): nothing to check.
            guard fm.isReadableFile(atPath: index.path) else { continue }
            let data: Data
            do {
                data = try Data(contentsOf: index, options: .mappedIfSafe)
            } catch {
                counts.failed += 1
                installLogger.error(
                    "event=cache-read-failed folder=\(folder.lastPathComponent, privacy: .private) code=\((error as NSError).code)"
                )
                continue
            }
            counts.checked += 1
            guard data.range(of: needle) == nil else { continue }
            counts.stale += 1
            removeCacheFiles(in: folder, into: &counts)
        }
        return counts
    }

    /// Immediate subfolders of `root`, symbolic links excluded. Files in `root` itself
    /// (the shared cache) are never returned.
    private func subfolders() -> [URL] {
        guard let root else {
            installLogger.error("event=cache-folder-unknown")
            return []
        }
        do {
            return try FileManager.default.contentsOfDirectory(
                at: root, includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey]
            )
            .filter {
                let values = try? $0.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
                return values?.isDirectory == true && values?.isSymbolicLink != true
            }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        } catch {
            installLogger.error("event=cache-root-unlisted code=\((error as NSError).code)")
            return []
        }
    }

    /// Deletes the caches in `folder`, counting what fails. The folder name is an app's
    /// bundle ID, so it is logged as private (D8).
    private func removeCacheFiles(in folder: URL, into counts: inout InputSourceCacheCounts) {
        let fm = FileManager.default
        let names: [String]
        do {
            names = try fm.contentsOfDirectory(atPath: folder.path)
        } catch  where Self.isClosedToLynkKey(error) {
            return
        } catch {
            counts.failed += 1
            installLogger.error(
                "event=cache-folder-unlisted folder=\(folder.lastPathComponent, privacy: .private) code=\((error as NSError).code)"
            )
            return
        }
        for name in names where name.hasPrefix(Self.prefix) {
            do {
                try fm.removeItem(at: folder.appendingPathComponent(name))
                counts.removed += 1
            } catch {
                counts.failed += 1
                installLogger.error(
                    "event=cache-remove-failed folder=\(folder.lastPathComponent, privacy: .private) name=\(name, privacy: .public) code=\((error as NSError).code)"
                )
            }
        }
    }

    /// A folder macOS keeps from other processes, such as the cache of an Apple sandboxed
    /// helper, reads as missing, like a folder that vanished: neither holds anything Lynk Key can
    /// clear. A folder that only refuses permission stays a failure.
    nonisolated static func isClosedToLynkKey(_ error: Error) -> Bool {
        let error = error as NSError
        return error.domain == NSCocoaErrorDomain
            && error.code == NSFileReadNoSuchFileError
    }
}
