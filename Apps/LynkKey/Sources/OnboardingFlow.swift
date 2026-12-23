import Foundation
import Observation

/// The onboarding window's state (D14; the steps and screens are in docs/internal/UI.md,
/// "Onboarding"): which step shows, what was detected, Lynk Key's status and the result of the
/// last action. Views only read it and call its actions; services come in through protocols
/// so tests drive it with fakes.
@MainActor
@Observable
final class OnboardingFlow {
    enum Step: Int, CaseIterable, Sendable {
        case oldInputMethods = 1
        case enable, typing
    }

    enum StepState: Equatable, Sendable {
        case done, current, pending
    }

    private(set) var step: Step = .enable
    /// Other input methods running now (installed but not running ones do not clash).
    private(set) var conflicts: [DetectedInputMethod] = []
    private(set) var status: InputMethodStatus = .unknown
    /// This copy is not the owner copy and no input method is installed (D37), so the window
    /// shows "Move Lynk Key to %@" instead of the steps.
    private(set) var needsMoveToApplications = false
    private(set) var shortcut: InputSourceShortcut.Reading = .unknown
    /// Name of the keyboard layout used for English, e.g. "U.S."; nil if unknown.
    private(set) var englishLayout: String?
    /// Other Vietnamese input sources enabled in the system, noted on step 2.
    private(set) var otherSources: [String] = []
    /// `enable()` is running: installing, or waiting for the user to click Allow.
    private(set) var isWorking = false
    /// The installed input method's signature is invalid or by another team (D37), so step 2
    /// shows the install error (`readInstalledTampered`).
    private(set) var installedTampered = false
    /// "Reinstall" is running.
    private(set) var isReinstalling = false
    /// What went wrong with the last action, shown on step 2.
    private(set) var problem: Problem?

    enum Problem: Equatable, Sendable {
        /// An error: the copy, the signature, the registration…
        case failed
        /// Nothing stored as enabled after the wait: no dialog, or the user declined.
        case notEnabled
        /// Text Input Sources does not list Lynk Key (D37).
        case notListed
    }

    /// What step 2 shows.
    enum EnableScreen: Equatable, Sendable {
        /// Before "Turn On Lynk Key".
        case ready
        /// "Turn On Lynk Key" is waiting for the user to click Allow.
        case waiting
        /// Lynk Key is among the enabled input sources.
        case done
        /// `notEnabled` or `notListed`: retry, add by hand, log out.
        case notEnabled
        /// "Couldn’t Install Lynk Key" (artboard OnboardingEnableError), whatever the cause; its
        /// "Reinstall" is `reinstall()`.
        case error
    }

    var enableScreen: EnableScreen {
        if status.isEnabled { return .done }
        if isReinstalling || installedTampered { return .error }
        if isWorking { return .waiting }
        switch problem {
        case .notEnabled?, .notListed?: return .notEnabled
        case .failed?: return .error
        case nil: return .ready
        }
    }

    var failed: Bool { problem != nil }
    /// "Details" on the error screen (N5): the last error's description, else the signature
    /// check's.
    var errorDetail: String? {
        failureDetail
            ?? (installedTampered ? InputMethodInstallerError.invalidSignature.detail : nil)
    }
    /// Set with `problem == .failed`.
    private var failureDetail: String?
    /// Text of the try-it field (step 3).
    var tryText = ""
    /// Step to open at instead of the usual first step, once (debug flag `--onboarding`).
    @ObservationIgnored var forcedStartStep: Step?

    @ObservationIgnored private let detector: OldInputMethodDetector
    @ObservationIgnored private let installer: InputMethodInstaller
    @ObservationIgnored private let readShortcut: () -> InputSourceShortcut.Reading
    @ObservationIgnored private let readEnglishLayout: () -> String?
    @ObservationIgnored private let openKeyboardSettings: () -> Void
    @ObservationIgnored private let applicationsFolderOpener: @MainActor () -> Void
    @ObservationIgnored private let quitter: @MainActor () -> Void
    /// The running `enable()` and its call number: "Try Again" cancels it, and a replaced call
    /// leaves the state alone.
    @ObservationIgnored private var enableTask: Task<EnableOutcome, Error>?
    @ObservationIgnored private var attempt = 0

    init(
        detector: OldInputMethodDetector, installer: InputMethodInstaller,
        shortcut: @escaping () -> InputSourceShortcut.Reading = InputSourceShortcut.read,
        englishLayout: @escaping () -> String? = InputSourceStatus.englishLayoutName,
        openKeyboardSettings: @escaping () -> Void = SystemSettings.openKeyboard,
        openApplicationsFolder: @escaping @MainActor () -> Void = OwnerCopyGuide
            .openApplicationsFolder,
        quit: @escaping @MainActor () -> Void = OwnerCopyGuide.quit
    ) {
        self.detector = detector
        self.installer = installer
        self.readShortcut = shortcut
        self.readEnglishLayout = englishLayout
        self.openKeyboardSettings = openKeyboardSettings
        self.applicationsFolderOpener = openApplicationsFolder
        self.quitter = quit
    }

    /// Starts over: step 1 if another input method is running, else step 2.
    func start() {
        cancelEnable()
        problem = nil
        failureDetail = nil
        readSystem()
        step = conflicts.isEmpty ? .enable : .oldInputMethods
        if let forced = forcedStartStep {
            step = forced
            forcedStartStep = nil
        }
    }

    /// Reads everything again (window became active, input sources changed). On step
    /// 1, moves on by itself once nothing clashes.
    func refresh() {
        readSystem()
        if step == .oldInputMethods && conflicts.isEmpty { step = .enable }
        // The user allowed Lynk Key or added it by hand.
        if status.isEnabled { problem = nil }
    }

    /// Step 1, "Check Again".
    func recheck() { refresh() }

    /// Step 1, "Skip": go on with the other input method still running.
    func skip() {
        guard step == .oldInputMethods, !needsMoveToApplications else { return }
        step = .enable
    }

    /// "Continue": step 2 → 3 once Lynk Key is enabled.
    func next() {
        guard !needsMoveToApplications, step == .enable, status.isEnabled else { return }
        problem = nil
        step = .typing
    }

    /// Step 2, "Turn On Lynk Key" and "Try Again": the owner copy installs first when nothing is
    /// installed (D37), then waits for macOS to store Lynk Key as enabled. A run still waiting is
    /// cancelled, since the new one makes macOS ask again. With a wrong signature nothing is
    /// enabled or replaced; only `reinstall()` replaces it.
    func enable() async {
        guard step == .enable, !status.isEnabled, !needsMoveToApplications, !isReinstalling,
            !installedTampered
        else { return }
        enableTask?.cancel()
        attempt += 1
        let mine = attempt
        isWorking = true
        problem = nil
        failureDetail = nil
        let installer = self.installer
        let install = status == .notInstalled && installer.isOwnerCopy
        let task = Task { @MainActor () throws -> EnableOutcome in
            if install { try await installer.install() }
            return try await installer.enable()
        }
        enableTask = task
        let result = await task.result
        // Replaced by a newer run, or cancelled.
        guard mine == attempt else { return }
        enableTask = nil
        isWorking = false
        switch result {
        case .success(.enabled): break
        case .success(.notEnabled): problem = .notEnabled
        case .success(.notListed): problem = .notListed
        case .success(.needsReinstall): installedTampered = true
        case .failure(let error):
            problem = .failed
            failureDetail = Self.describe(error)
            installLogger.error("event=enable-failed \(LoggedError.words(error), privacy: .public)")
        }
        status = installer.status()
        if status.isEnabled { problem = nil }
    }

    /// Step 2, "Reinstall" on the install error, for every cause. The owner copy copies its
    /// embedded input method again and enables nothing; only "Turn On Lynk Key" enables. Another
    /// copy copies nothing (D37): its only possible error is a failed registration or enable,
    /// so it runs `enable()` again.
    func reinstall() async {
        guard step == .enable, !isReinstalling, !status.isEnabled, !needsMoveToApplications,
            installedTampered || problem == .failed
        else { return }
        guard installer.isOwnerCopy else {
            await enable()
            return
        }
        cancelEnable()
        isReinstalling = true
        problem = nil
        failureDetail = nil
        do {
            try await installer.install()
        } catch {
            problem = .failed
            failureDetail = Self.describe(error)
            installLogger.error(
                "event=onboarding-reinstall-failed \(LoggedError.words(error), privacy: .public)")
        }
        isReinstalling = false
        status = installer.status()
        installedTampered = readInstalledTampered()
        if installedTampered, problem == nil {
            // Installed without an error, yet still not Lynk Key's own.
            problem = .failed
            failureDetail = InputMethodInstallerError.invalidSignature.detail
        }
        if status.isEnabled { problem = nil }
    }

    /// What the error screen shows under "Details": the error's description.
    nonisolated static func describe(_ error: Error) -> String {
        if let error = error as? InputMethodInstallerError { return error.detail }
        // A file operation's error text is in the system's language, not Lynk Key's; the log has it.
        return String(
            localized: "Something went wrong while copying or registering the input method.")
    }

    /// "Open %@" on the "Couldn’t Turn On Lynk Key" screen (N4: only opens the pane).
    func openSystemSettings() { openKeyboardSettings() }

    /// "Open %@ Folder" on "Move Lynk Key to %@"; Lynk Key never moves itself.
    func openApplicationsFolder() { applicationsFolderOpener() }

    /// "Quit Lynk Key" on "Move Lynk Key to %@".
    func quit() { quitter() }

    private func cancelEnable() {
        enableTask?.cancel()
        enableTask = nil
        attempt += 1
        isWorking = false
    }

    func state(of step: Step) -> StepState {
        // "Move Lynk Key to %@" comes before step 1: no step has started.
        if needsMoveToApplications { return .pending }
        if step == self.step { return .current }
        switch step {
        case .oldInputMethods:
            // Skipped with an input method still running: not done.
            return conflicts.isEmpty ? .done : .pending
        case .enable:
            return status.isEnabled ? .done : .pending
        case .typing:
            return .pending
        }
    }

    /// Debug captures: show a step as is.
    func show(_ step: Step) {
        self.step = step
    }

    /// Only the owner copy checks, and only an installed input method that is not on yet;
    /// once it is on, the Settings window's banner takes over (D37). Reads `status`.
    private func readInstalledTampered() -> Bool {
        guard case .installed = status, installer.isOwnerCopy else { return false }
        return !installer.installedIsGenuine()
    }

    private func readSystem() {
        conflicts = detector.detect().filter(\.isRunning)
        otherSources = detector.otherVietnameseSources()
        status = installer.status()
        let needsMove = status == .notInstalled && !installer.isOwnerCopy
        if needsMove && !needsMoveToApplications { cancelEnable() }
        needsMoveToApplications = needsMove
        if !isReinstalling {
            let tampered = readInstalledTampered()
            // Nothing is enabled while the install error shows.
            if tampered && !installedTampered { cancelEnable() }
            installedTampered = tampered
        }
        shortcut = readShortcut()
        englishLayout = readEnglishLayout()
    }
}

/// Which window opens at launch: onboarding while Lynk Key is not installed or not enabled,
/// Settings otherwise, including when the status is unknown (N5).
enum LaunchRouter {
    static func opensOnboarding(_ status: InputMethodStatus) -> Bool {
        switch status {
        case .notInstalled, .installed: true
        case .unknown, .enabled, .selected: false
        }
    }
}
