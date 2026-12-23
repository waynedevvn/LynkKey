import Foundation

/// `LynkKey --reconcile-input-method`: runs the launch's `InputMethodInstaller.reconcile` (D37)
/// without a window, prints one line and exits with a `Status`. Install scripts call it after
/// putting a new LynkKey.app in place; run the binary directly, not through `open`, so the line
/// and the status reach the caller.
enum ReconcileCommand {
    static let flag = "--reconcile-input-method"

    /// The exit statuses; 2 means an unreadable command line, as in the debug commands.
    enum Status: Int32, CaseIterable, Sendable {
        case alreadyCurrent = 0
        /// An error before or during the swap; a registration that fails after the swap
        /// still reports `replaced`.
        case failed = 1
        case replaced = 3
        case notInstalled = 4
        case notOwnerCopy = 5
        case badSignature = 6
        case skipped = 7

        /// The word the printed line starts with.
        var word: String {
            switch self {
            case .alreadyCurrent: "already-current"
            case .failed: "failed"
            case .replaced: "replaced"
            case .notInstalled: "not-installed"
            case .notOwnerCopy: "not-owner-copy"
            case .badSignature: "bad-signature"
            case .skipped: "skipped"
            }
        }
    }

    struct Report: Equatable, Sendable {
        let status: Status
        /// "reconcile-input-method: <word>: <what it means>".
        let line: String
    }

    /// Whether the arguments (the first is the program) ask for the command.
    static func isRequested(_ arguments: [String]) -> Bool {
        arguments.dropFirst().contains(flag)
    }

    static func report(_ result: Result<ReconcileOutcome, Error>) -> Report {
        let (status, meaning): (Status, String)
        switch result {
        case .success(.alreadyCurrent):
            (status, meaning) = (
                .alreadyCurrent,
                "the installed input method is the one inside this copy of Lynk Key"
            )
        case .success(.replaced):
            (status, meaning) = (
                .replaced,
                "the installed input method was replaced by the one inside this copy of Lynk Key"
            )
        case .success(.notInstalled):
            (status, meaning) = (.notInstalled, "no input method is installed; nothing done")
        case .success(.notOwnerCopy):
            (status, meaning) = (
                .notOwnerCopy,
                "this copy of Lynk Key is not the one in the Applications folder; nothing done"
            )
        case .success(.badSignature):
            (status, meaning) = (
                .badSignature,
                "the installed input method's signature is invalid or from another team; not replaced"
            )
        case .success(.skipped(let why)):
            (status, meaning) = (.skipped, "not replaced (\(why))")
        case .failure(let error):
            (status, meaning) = (.failed, String(describing: error))
        }
        // One line, whatever an error's text holds.
        let text = meaning.split(whereSeparator: \.isNewline).joined(separator: " ")
        return Report(status: status, line: "reconcile-input-method: \(status.word): \(text)")
    }

    @MainActor
    static func run(_ installer: InputMethodInstaller) async -> Report {
        do {
            return report(.success(try await installer.reconcile()))
        } catch {
            installLogger.error(
                "event=reconcile-command-failed \(LoggedError.words(error), privacy: .public)")
            return report(.failure(error))
        }
    }

    /// Runs the command if `arguments` contain the flag; never returns in that case.
    @MainActor
    static func runIfRequested(_ arguments: [String] = CommandLine.arguments) {
        guard isRequested(arguments) else { return }
        Task { @MainActor in
            let report = await run(SystemInputMethodInstaller.standard())
            print(report.line)
            exit(report.status.rawValue)
        }
        // No NSApplication, so no window or Dock icon. The main run loop must run:
        // `NSRunningApplication` updates its state only while it does.
        RunLoop.main.run()
        // Only reached if the run loop had nothing to wait on.
        dispatchMain()
    }
}
