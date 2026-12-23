import AppKit
import LynkKeyShared
import Observation

/// What the user set in the problem report window.
struct ReportFields: Equatable {
    var appID: String?
    var website = ""
    var kind: ProblemReport.Kind = .missingText
    var keys = ""
    var got = ""
    var expected = ""
    var sendsFaults = true
    var sendsCrashes = true

    /// Whether a text field holds something the user typed, which closing would lose.
    var hasUserText: Bool {
        [website, keys, got, expected].contains {
            !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }
}

/// Whether closing the report window asks first (HIG, Modality).
enum ReportCloseDecision: Equatable {
    case close
    /// "Discard this report?"
    case askToDiscard
}

/// The report's fields and whether they were opened on GitHub since their last change: the
/// window's opened state and its close rule.
struct ReportDraftState: Equatable {
    var fields = ReportFields() {
        didSet { if fields != oldValue { isOpenedOnGitHub = false } }
    }

    /// "Open on GitHub" ran since the last change; any change returns the window to its
    /// normal state.
    private(set) var isOpenedOnGitHub = false

    mutating func markOpenedOnGitHub() {
        isOpenedOnGitHub = true
    }

    /// Asks only when closing would lose typed text not yet opened on GitHub: Lynk Key cannot
    /// know whether the issue was sent there.
    var closeDecision: ReportCloseDecision {
        fields.hasUserText && !isOpenedOnGitHub ? .askToDiscard : .close
    }
}

/// The open report: its fields, the app list and Lynk Key's errors on this Mac. Owned by
/// `ReportWindowController` for as long as the window is open, so closing Settings keeps
/// it; kept in memory only (D8).
@MainActor @Observable
final class ReportDraft {
    var state = ReportDraftState()
    private(set) var choices: [ReportedApp] = []
    /// Nil while reading (`readDiagnostics`).
    var diagnostics: ReportDiagnostics?
    /// `ProblemReport.maxURLLength`; lowered only by the window captures.
    var maxURLLength = ProblemReport.maxURLLength

    @ObservationIgnored private var reading: Task<Void, Never>?

    var chosen: ReportedApp? { choices.first { $0.bundleID == state.fields.appID } }

    /// The report the window shows, with the typing method and underline rule of `settings`.
    func report(settings: LynkKeySettings) -> ProblemReport {
        let fields = state.fields
        let chosen = chosen
        return ProblemReport(
            app: chosen?.name ?? "",
            website: fields.website,
            kind: fields.kind,
            keys: fields.keys,
            got: fields.got,
            expected: fields.expected,
            macOS: ProblemReport.macOSName(),
            lynkKeyVersion: AppVersion.reportVersion,
            typingMethod: settings.typingMethod.title,
            underline: ProblemReport.underlineName(settings, bundleID: chosen?.bundleID),
            appVersion: chosen?.version,
            lynkKeyFaults: diagnostics?.logField(sendsLines: fields.sendsFaults),
            inputMethodCrashes: diagnostics?.crashField(sends: fields.sendsCrashes))
    }

    /// Lists the apps and reads Lynk Key's errors.
    func start() {
        #if DEBUG
            if DebugCapture.reportDirectory != nil {
                // Never the user's apps, log or crash reports.
                DebugCapture.fillReportSample(self)
                return
            }
        #endif
        loadApps()
        readDiagnostics()
    }

    /// Reads Lynk Key's errors again, as "Read Again" asks.
    func readDiagnostics() {
        reading?.cancel()
        diagnostics = nil
        reading = Task { [weak self] in
            let read = await ReportDiagnostics.read()
            guard !Task.isCancelled else { return }
            self?.diagnostics = read
        }
    }

    /// Stops a read in progress: the window closed.
    func stopReading() {
        reading?.cancel()
        reading = nil
    }

    /// For `DebugCapture`.
    func setChoices(_ apps: [ReportedApp]) {
        choices = apps
    }

    /// The running apps, the one used right before Lynk Key chosen (`PreviousAppTracker`).
    private func loadApps() {
        let own = Bundle.main.bundleIdentifier
        let running = NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap { ReportedApp($0) }
        let previous = PreviousAppTracker.shared.previous
        choices = ReportedApp.choices(running: running, previous: previous, own: own)
        state.fields.appID = previous?.bundleID ?? choices.first?.bundleID
    }
}
