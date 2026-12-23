import AppKit
import Carbon
import LynkKeyShared
import os

// Services the onboarding (D14) and Settings windows call through protocols, so previews,
// captures and tests run on fakes.

// MARK: - Other Vietnamese input methods (step 1)

/// Another Vietnamese input method found on this Mac.
struct DetectedInputMethod: Identifiable, Equatable, Sendable {
    var id: String { bundleID }
    let name: String
    let bundleID: String
    let isRunning: Bool
    /// How to quit it and keep it from starting again, one line per step; Lynk Key only explains
    /// (N4).
    let quitSteps: [String]
}

/// Finds other Vietnamese input methods.
@MainActor
protocol OldInputMethodDetector {
    /// Key-intercepting apps installed or running; only running ones clash with Lynk Key, since
    /// they change keys whatever input source is selected.
    func detect() -> [DetectedInputMethod]
    /// Names of other enabled Vietnamese input sources. They only handle keys while selected,
    /// so step 2 only notes them (D14).
    func otherVietnameseSources() -> [String]
}

/// The key-intercepting input methods step 1 looks for, matched by bundle ID
/// (docs/internal/research/InputMethodInstall.md section 8). XKey's IMK input method is an
/// input source, so `otherVietnameseSources` notes it instead.
enum KnownInputMethods {
    struct Entry: Sendable {
        let name: String
        let bundleIDs: [String]
        /// Steps verified for this app; nil gives the generic steps.
        let steps: [String]?
    }

    static let all: [Entry] = [
        Entry(
            name: "OpenKey", bundleIDs: ["com.tuyenmai.openkey"],
            steps: [
                String(
                    localized: "In OpenKey’s “Bảng điều khiển…”, turn off “Khởi động cùng macOS”"),
                String(localized: "Click the OpenKey icon in the menu bar, then choose “Thoát”"),
                loginItemsStep("OpenKey"),
            ]),
        Entry(name: "EVKey", bundleIDs: ["com.lamquangminh.evkey"], steps: nil),
        Entry(name: "GoTiengViet", bundleIDs: ["com.trankynam.GoTiengViet"], steps: nil),
        Entry(
            name: "XKey", bundleIDs: ["com.codetay.XKey"],
            steps: [
                String(localized: "In XKey’s settings, turn off “Khởi động cùng hệ thống”"),
                String(localized: "Choose “Thoát XKey” from XKey’s menu"),
                loginItemsStep("XKey"),
            ]),
        Entry(
            name: "PHTV", bundleIDs: ["com.phamhungtien.phtv"],
            steps: [
                String(localized: "In PHTV’s settings, turn off “Khởi động cùng macOS”"),
                String(localized: "Quit PHTV"),
                loginItemsStep("PHTV"),
            ]),
        Entry(
            name: "Gõ Nhanh", bundleIDs: ["org.gonhanh.GoNhanh"],
            steps: [
                String(localized: "In Gõ Nhanh’s settings, turn off “Launch at login”"),
                String(localized: "Quit Gõ Nhanh"),
                loginItemsStep("Gõ Nhanh"),
            ]),
        Entry(name: "GoKey", bundleIDs: ["com.goxkey.app"], steps: nil),
    ]

    /// The verified steps for `name`, else generic ones that claim no menu wording (N5).
    static func quitSteps(for name: String) -> [String] {
        all.first { $0.name == name }?.steps ?? [
            String(localized: "Quit \(name)"),
            loginItemsStep(name),
        ]
    }

    /// The login items step, with the System Settings path of `SystemUINames`.
    static func loginItemsStep(_ name: String) -> String {
        String(localized: "In \(SystemUINames.system().loginItemsPath), turn off \(name)")
    }
}

/// The real detector; reads only.
@MainActor
struct WorkspaceInputMethodDetector: OldInputMethodDetector {
    var entries: [KnownInputMethods.Entry] = KnownInputMethods.all

    func detect() -> [DetectedInputMethod] {
        let running = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
        return entries.compactMap { entry in
            let isRunning = entry.bundleIDs.contains(where: running.contains)
            let installedID = entry.bundleIDs.first {
                NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) != nil
            }
            guard let bundleID = entry.bundleIDs.first(where: running.contains) ?? installedID
            else { return nil }
            return DetectedInputMethod(
                name: entry.name, bundleID: bundleID, isRunning: isRunning,
                quitSteps: KnownInputMethods.quitSteps(for: entry.name))
        }
    }

    func otherVietnameseSources() -> [String] {
        InputSourceStatus.otherVietnameseSourceNames()
    }
}

/// Fixed answers, for previews, captures and tests.
@MainActor
final class FakeInputMethodDetector: OldInputMethodDetector {
    var found: [DetectedInputMethod]
    var otherSources: [String]
    init(_ found: [DetectedInputMethod] = [], otherSources: [String] = []) {
        self.found = found
        self.otherSources = otherSources
    }
    func detect() -> [DetectedInputMethod] { found }
    func otherVietnameseSources() -> [String] { otherSources }

    static func running(_ name: String, bundleID: String = "com.example.ime") -> DetectedInputMethod
    {
        DetectedInputMethod(
            name: name, bundleID: bundleID, isRunning: true,
            quitSteps: KnownInputMethods.quitSteps(for: name))
    }
}

// MARK: - Lynk Key's own input method (step 2, Settings)

/// Where Lynk Key's input source stands in the system.
enum InputMethodStatus: Equatable, Sendable {
    /// No input method bundle inside the app, so nothing is claimed (N5).
    case unknown
    case notInstalled
    /// Installed but not among the enabled input sources.
    case installed(version: String?)
    /// Among the enabled input sources.
    case enabled
    /// Enabled and the current input source.
    case selected

    var isEnabled: Bool { self == .enabled || self == .selected }
}

enum InputMethodInstallerError: Error, Equatable {
    /// No input method bundle inside the app.
    case unavailable
    /// The input method inside the app is not validly signed by the app's own team.
    case invalidSignature
    case failed(String)
    /// The user has not removed Lynk Key from the input sources yet, so nothing is deleted
    /// (`SystemInputMethodInstaller.finishUninstall`).
    case stillListed
    /// This copy is not the owner copy, which alone copies the input method (D37).
    case notOwnerCopy
}

/// What Text Input Sources reports after "Turn On Lynk Key", read back (N5).
enum EnableOutcome: Equatable, Sendable {
    case enabled
    /// The calls went through but the source is still off
    /// (docs/internal/research/InputMethodInstall.md section 2.1).
    case notEnabled
    /// Text Input Sources does not list Lynk Key; only a logout helps (D37).
    case notListed
    /// The owner copy found the installed input method not genuine; nothing was registered
    /// or enabled (D37).
    case needsReinstall
}

/// What `reconcile` did (D37).
enum ReconcileOutcome: Equatable, Sendable {
    case replaced
    case alreadyCurrent
    /// Nothing installed, or it went away while this ran; reconcile never installs anew.
    case notInstalled
    case notOwnerCopy
    /// Not replaced; the "Reinstall" banner lets the user decide.
    case badSignature
    /// Not replaced: the installed bundle has another bundle ID or cannot be read.
    case skipped(String)
}

extension InputMethodInstallerError {
    /// The "Details" line of the error screen, saying only what the error is (N5); status
    /// codes go to the log.
    var detail: String {
        switch self {
        case .unavailable:
            String(localized: "The input method wasn’t found inside the Lynk Key app.")
        case .invalidSignature:
            String(
                localized:
                    "The input method’s signature isn’t valid, or it isn’t from the same developer as the app."
            )
        case .failed(let message) where message == "not installed":
            String(localized: "The input method hasn’t been copied to this Mac.")
        case .failed:
            String(
                localized: "macOS reported an error while copying or registering the input method.")
        case .stillListed:
            String(localized: "Lynk Key is still in the input sources.")
        case .notOwnerCopy:
            // No screen leads here: such a copy shows "Move Lynk Key to %@" instead.
            String(localized: "The input method hasn’t been copied to this Mac.")
        }
    }
}

/// What the uninstall did (D16), for the result alert.
struct UninstallReport: Equatable, Sendable {
    var movedToTrash = false
    /// One of Lynk Key's sources still reads as enabled afterwards.
    var stillEnabled = false
    var dataDeleted = false
}

/// Installs, enables, reconciles and removes Lynk Key's input method. The user starts enable and
/// uninstall (N4); results are read back (N5). macOS blocks `TISDisableInputSource` from an
/// app, so only the user removes Lynk Key, in System Settings, and uninstall waits for that
/// (docs/internal/research/InputMethodInstall.md section 5.2).
@MainActor
protocol InputMethodInstaller: AnyObject {
    func status() -> InputMethodStatus
    /// Whether this copy is the owner copy, which alone copies, replaces or checks the
    /// installed input method (D37).
    var isOwnerCopy: Bool { get }
    /// Copies the embedded input method to ~/Library/Input Methods and registers it; throws
    /// `notOwnerCopy` from another copy.
    func install() async throws
    /// Adds Lynk Key to the user's input sources and waits for the user to allow it; throws
    /// `CancellationError` when cancelled.
    func enable() async throws -> EnableOutcome
    /// Whether the installed input method is validly signed by Lynk Key's team; true when none
    /// is installed. Any process of the user can write ~/Library/Input Methods, and macOS
    /// feeds keys to whatever bundle sits there.
    func installedIsGenuine() -> Bool
    /// Replaces the installed input method when its code differs from the owner copy's
    /// embedded one (D37). Runs at launch and from `LynkKey --reconcile-input-method`.
    func reconcile() async throws -> ReconcileOutcome
    /// Whether one of Lynk Key's entries is stored among the input sources; true when it cannot
    /// tell, so uninstall takes the usual path and reports the error there.
    func isListedInInputSources() -> Bool
    /// Uninstall, step 1 (D16): opens System Settings' Input Sources list, where the user
    /// removes Lynk Key.
    func prepareUninstall() async throws
    /// Uninstall, step 2: returns once the user removed Lynk Key; throws `CancellationError` when
    /// cancelled.
    func waitUntilRemovedFromInputSources() async throws
    /// Uninstall, step 3: moves the input method to the Trash, stops it and deletes the App
    /// Group data when `deleteSettings`; throws `stillListed` before the user removed Lynk Key.
    func finishUninstall(deleteSettings: Bool) async throws -> UninstallReport
}

/// In-memory installer for previews, captures and tests. Records the calls it gets.
@MainActor
final class FakeInputMethodInstaller: InputMethodInstaller {
    var current: InputMethodStatus
    var failure: InputMethodInstallerError?
    /// What the next `enable()` reports.
    var enableOutcome: EnableOutcome = .enabled
    /// `enable()` waits, as for the user's click, until `release` is set or it is cancelled.
    var enableWaits = false
    private(set) var enableWaiting = false
    var release: EnableOutcome?
    var uninstallReport = UninstallReport()
    /// Lynk Key is still among the stored input sources.
    var stillListed = false
    /// What `finishUninstall` throws after the wait.
    var finishFailure: InputMethodInstallerError?
    var genuine = true
    var ownerCopy = true
    /// What `reconcile` reports as the owner copy with a good installed input method.
    var reconcileOutcome: ReconcileOutcome = .alreadyCurrent
    private(set) var calls: [String] = []

    init(_ status: InputMethodStatus = .notInstalled, failure: InputMethodInstallerError? = nil) {
        current = status
        self.failure = failure
    }

    func status() -> InputMethodStatus { current }

    var isOwnerCopy: Bool { ownerCopy }

    func install() async throws {
        calls.append("install")
        guard ownerCopy else { throw InputMethodInstallerError.notOwnerCopy }
        if let failure { throw failure }
        genuine = true
        if current == .notInstalled || current == .unknown { current = .installed(version: nil) }
    }

    func enable() async throws -> EnableOutcome {
        calls.append("enable")
        if let failure { throw failure }
        guard current != .notInstalled else {
            throw InputMethodInstallerError.failed("not installed")
        }
        if ownerCopy, !genuine { return .needsReinstall }
        var outcome = enableOutcome
        if enableWaits {
            enableWaiting = true
            defer { enableWaiting = false }
            release = nil
            while release == nil {
                try Task.checkCancellation()
                try await Task.sleep(for: .milliseconds(5))
            }
            outcome = release ?? outcome
        }
        if outcome == .enabled, !current.isEnabled { current = .enabled }
        return outcome
    }

    func installedIsGenuine() -> Bool { genuine }

    func reconcile() async throws -> ReconcileOutcome {
        calls.append("reconcile")
        if let failure { throw failure }
        guard ownerCopy else { return .notOwnerCopy }
        if current == .notInstalled || current == .unknown { return .notInstalled }
        return genuine ? reconcileOutcome : .badSignature
    }

    func isListedInInputSources() -> Bool { stillListed }

    func prepareUninstall() async throws {
        calls.append("prepareUninstall")
        if let failure { throw failure }
    }

    func waitUntilRemovedFromInputSources() async throws {
        calls.append("wait")
        while stillListed {
            try Task.checkCancellation()
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    func finishUninstall(deleteSettings: Bool) async throws -> UninstallReport {
        calls.append(deleteSettings ? "finish+data" : "finish")
        if let failure { throw failure }
        if let finishFailure { throw finishFailure }
        if stillListed { throw InputMethodInstallerError.stillListed }
        current = .notInstalled
        return uninstallReport
    }
}

// MARK: - "Move Lynk Key to Applications" (D37)

/// The buttons of "Move Lynk Key to %@"; Lynk Key only guides and never moves itself (N4).
@MainActor
enum OwnerCopyGuide {
    static func openApplicationsFolder() {
        if !NSWorkspace.shared.open(ApplicationsOwnerCopy.standardDirectories[0]) {
            Logger.app.error("event=applications-open-failed")
        }
    }

    static func quit() {
        NSApp.terminate(nil)
    }
}

// MARK: - Text Input Sources, read only

extension InputSourceStatus {
    /// The name of the enabled keyboard layout the user switches to for English (D2), e.g.
    /// "U.S.", as the menu bar shows it; nil when there is none.
    nonisolated static func englishLayoutName() -> String? {
        let filter =
            [
                kTISPropertyInputSourceType as String: kTISTypeKeyboardLayout as String,
                kTISPropertyInputSourceIsSelectCapable as String: true,
            ] as CFDictionary
        guard
            let list = TISCreateInputSourceList(filter, false)?.takeRetainedValue()
                as? [TISInputSource]
        else {
            logEmptySourceList(query: "keyboard-layouts")
            return nil
        }
        func string(_ source: TISInputSource, _ key: CFString) -> String? {
            TISGetInputSourceProperty(source, key).map {
                Unmanaged<CFString>.fromOpaque($0).takeUnretainedValue() as String
            }
        }
        func isEnglish(_ source: TISInputSource) -> Bool {
            guard let raw = TISGetInputSourceProperty(source, kTISPropertyInputSourceLanguages)
            else { return false }
            let languages =
                Unmanaged<CFArray>.fromOpaque(raw).takeUnretainedValue() as? [String] ?? []
            return languages.first == "en"
        }
        let ordered = list.filter(isEnglish) + list.filter { !isEnglish($0) }
        let names = LayoutNames.system()
        return ordered.lazy.compactMap { source -> String? in
            guard let tisName = string(source, kTISPropertyLocalizedName), !tisName.isEmpty else {
                return nil
            }
            return names.displayName(
                sourceID: string(source, kTISPropertyInputSourceID) ?? "", fallback: tisName)
        }.first
    }

    /// Every user has at least one enabled keyboard layout, so no list at all is a fault.
    private nonisolated static func logEmptySourceList(query: String) {
        guard logOnce.firstTime("tis-list-empty-\(query)") else { return }
        Logger.app.error("event=tis-list-empty query=\(query, privacy: .public)")
    }

    /// Names of enabled Vietnamese input sources that are not Lynk Key's, for step 2's note.
    nonisolated static func otherVietnameseSourceNames() -> [String] {
        let filter = [kTISPropertyInputSourceIsSelectCapable as String: true] as CFDictionary
        guard
            let list = TISCreateInputSourceList(filter, false)?.takeRetainedValue()
                as? [TISInputSource]
        else {
            logEmptySourceList(query: "selectable-sources")
            return []
        }
        func string(_ source: TISInputSource, _ key: CFString) -> String? {
            TISGetInputSourceProperty(source, key).map {
                Unmanaged<CFString>.fromOpaque($0).takeUnretainedValue() as String
            }
        }
        return list.compactMap { source in
            guard let raw = TISGetInputSourceProperty(source, kTISPropertyInputSourceLanguages),
                (Unmanaged<CFArray>.fromOpaque(raw).takeUnretainedValue() as? [String])?.first
                    == "vi",
                string(source, kTISPropertyBundleID) != inputMethodBundleID,
                let type = string(source, kTISPropertyInputSourceType),
                type == (kTISTypeKeyboardInputMode as String)
                    || type == (kTISTypeKeyboardInputMethodWithoutModes as String)
            else { return nil }
            return string(source, kTISPropertyLocalizedName)
        }
    }
}
