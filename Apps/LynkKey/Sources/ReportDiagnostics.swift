import Foundation
import LynkKeyShared
import os

/// Lynk Key's own errors on this Mac that a report can carry ("Lynk Key’s Errors on This Mac" in
/// `ReportView`): the error and fault lines of its log, merged (`ReportLogLine`), and the
/// input method's crashes, of the last seven days. The window shows `logText` and
/// `crashText`, or the sentence that stands in for them, exactly as the issue gets them (D8).
struct ReportDiagnostics: Equatable, Sendable {
    static let window: TimeInterval = 7 * 24 * 60 * 60
    /// The newest merged log lines the issue carries, so its URL stays short.
    static let sentLineLimit = 20
    /// How long the window waits for the log, chosen from the read times measured on a real
    /// Mac (docs/internal/UI.md "Báo ứng dụng gõ lỗi").
    static let readTimeout = Duration.seconds(15)

    /// What reading the log gave.
    enum LogState: Equatable, Sendable {
        /// `faults` holds every line found, possibly none.
        case read
        /// The log store could not be opened (an account that is not an admin,
        /// docs/internal/research/DiagnosticLogging.md section 3).
        case unreadable
        /// Stopped after `readTimeout`.
        case timedOut
    }

    /// Newest first.
    var faults: [FaultLogEntry] = []
    var logState: LogState = .read
    /// Newest first.
    var crashes: [InputMethodCrash] = []
    /// The host app's subsystem; the input method's sits under it (`FaultLogScan.isLynkKey`).
    var subsystemPrefix = ""

    /// Keeps what happened since `since`, newest first.
    init(
        faults: [FaultLogEntry], logState: LogState = .read, crashes: [InputMethodCrash],
        subsystemPrefix: String, since: Date
    ) {
        self.faults = faults.filter { $0.date >= since }.sorted { $0.date > $1.date }
        self.logState = logState
        self.crashes = crashes.filter { $0.date >= since }.sorted { $0.date > $1.date }
        self.subsystemPrefix = subsystemPrefix
    }

    init() {}

    // MARK: Reading

    /// Reads the crash reports, then the log, off the main actor. The log read stops after
    /// `timeout` (`logState` `.timedOut`) or when the calling task is cancelled.
    static func read(
        now: Date = Date(), timeout: Duration = readTimeout,
        reader: FaultLogReader? = .standard(),
        crashDirectory: URL = InputMethodCrash.reportsDirectory
    ) async -> ReportDiagnostics {
        let since = now.addingTimeInterval(-window)
        let crashes = await Task.detached(priority: .userInitiated) {
            InputMethodCrash.recent(in: crashDirectory, since: since)
        }.value
        let (faults, state) = await readLog(timeout: timeout) { shouldStop in
            guard let reader else { return [] }
            return try reader.faults(since: since, shouldStop: shouldStop)
        }
        return ReportDiagnostics(
            faults: faults, logState: state, crashes: crashes,
            subsystemPrefix: reader?.subsystemPrefix ?? "", since: since)
    }

    /// Runs `faults` on its own thread: an `OSLogStore` read blocks, for seconds on a busy
    /// log. Returns `.timedOut` once `timeout` passes or the calling task is cancelled,
    /// without waiting for `faults` to notice its `shouldStop`.
    static func readLog(
        timeout: Duration,
        _ faults:
            @escaping @Sendable (_ shouldStop: @escaping @Sendable () -> Bool) throws ->
            [FaultLogEntry]
    )
        async -> ([FaultLogEntry], LogState)
    {
        let race = FirstResult<([FaultLogEntry], LogState)>()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                race.wait(continuation)
                Thread.detachNewThread {
                    do {
                        race.finish((try faults { race.isFinished }, .read))
                    } catch {
                        if !race.isFinished, logOnce.firstTime("report-fault-log-unreadable") {
                            Logger.app.error(
                                "event=report-fault-log-unreadable \(LoggedError.words(error), privacy: .public)"
                            )
                        }
                        race.finish(([], .unreadable))
                    }
                }
                Task.detached {
                    try? await Task.sleep(for: timeout)
                    race.finish(([], .timedOut))
                }
            }
        } onCancel: {
            race.finish(([], .timedOut))
        }
    }

    // MARK: Text

    /// The log merged (`ReportLogLine.merge`), newest first.
    var logLines: [ReportLogLine] { ReportLogLine.merge(faults, subsystemPrefix: subsystemPrefix) }

    /// "33 lines in the last 7 days, merged into 3", or without the second part when no line
    /// merged.
    var logSummary: String {
        let merged = logLines.count
        if merged == faults.count {
            return String(
                localized: "\(faults.count) lines in the last 7 days",
                comment:
                    "Problem report window, under “Lynk Key’s Error Log”. %lld = error lines in Lynk Key’s log."
            )
        }
        return String(
            localized: "\(faults.count) lines in the last 7 days, merged into \(merged)",
            comment:
                "Problem report window, under “Lynk Key’s Error Log”. First %lld = error lines in Lynk Key’s log, second %lld = lines left once repeated lines are merged."
        )
    }

    /// The newest `sentLineLimit` merged lines, one per line
    /// ("10/12 14:02  input method  event=…  ×3"), then "+N older lines" when there are
    /// more; nil without lines.
    func logText(
        timeZone: TimeZone = .current, inputMethodLabel: String = ReportLogLine.inputMethodLabel
    ) -> String? {
        let lines = logLines
        guard !lines.isEmpty else { return nil }
        let width = max(ReportLogLine.appLabel.count, inputMethodLabel.count)
        let format = Self.formatter("dd/MM HH:mm", timeZone)
        var text = lines.prefix(Self.sentLineLimit).map { line in
            let source = line.sourceLabel(inputMethodLabel: inputMethodLabel)
            var row =
                "\(format.string(from: line.newest))  \(source.padding(toLength: width, withPad: " ", startingAt: 0))  \(line.message)"
            if let count = line.countLabel { row += "  \(count)" }
            return row
        }
        if let older = olderLineCount {
            text.append(
                String(
                    localized: "+\(older) older lines",
                    comment:
                        "Problem report window, end of Lynk Key’s error log. %lld = merged lines left out."
                ))
        }
        return text.joined(separator: "\n")
    }

    /// The merged lines past `sentLineLimit`; nil when none.
    var olderLineCount: Int? {
        let older = logLines.count - Self.sentLineLimit
        return older > 0 ? older : nil
    }

    /// The sentence the log row shows instead of lines, which the issue gets as it is; nil
    /// when there are lines.
    var logSentence: String? {
        switch logState {
        case .read where faults.isEmpty:
            String(
                localized: "Lynk Key found no errors in the last 7 days.",
                comment: "Problem report window, under “Lynk Key’s Error Log”: the log has no line."
            )
        case .read: nil
        case .unreadable:
            String(
                localized:
                    "This account can’t read the macOS log, so the report goes without the log.",
                comment:
                    "Problem report window, under “Lynk Key’s Error Log”: the log store cannot be opened."
            )
        case .timedOut:
            String(
                localized:
                    "Reading the log took too long, so Lynk Key stopped. The report goes without the log unless you read it again.",
                comment:
                    "Problem report window, under “Lynk Key’s Error Log”: the read stopped after its time limit."
            )
        }
    }

    /// The issue's log field: the lines when `sendsLines`, else nil; the sentence when there
    /// are no lines.
    func logField(sendsLines: Bool, timeZone: TimeZone = .current) -> String? {
        if let logSentence { return logSentence }
        return sendsLines ? logText(timeZone: timeZone) : nil
    }

    /// "Once, on 10/12 at 14:02 · EXC_CRASH (SIGSEGV)", the newest crash; nil without one.
    func crashText(timeZone: TimeZone = .current) -> String? {
        guard let newest = crashes.first else { return nil }
        let day = Self.formatter("dd/MM", timeZone).string(from: newest.date)
        let time = Self.formatter("HH:mm", timeZone).string(from: newest.date)
        let when = String(localized: "\(day) at \(time)")
        let count =
            crashes.count == 1
            ? String(
                localized: "Once, on \(when)",
                comment:
                    "Problem report window, under “Input Method Quit Unexpectedly”. %@ = date and time of the only crash in the last 7 days."
            )
            : String(
                localized: "\(crashes.count) times, last on \(when)",
                comment:
                    "Problem report window, under “Input Method Quit Unexpectedly”. %lld = crashes in the last 7 days (2 or more), %@ = date and time of the newest."
            )
        return [count, newest.exceptionName].compactMap { $0 }.joined(separator: " · ")
    }

    /// The crash row's sentence when there is no crash.
    static var noCrashSentence: String {
        String(
            localized: "None in the last 7 days.",
            comment:
                "Problem report window, under “Input Method Quit Unexpectedly”: no crash report.")
    }

    /// The issue's crash field: the newest crash when `sends`, else nil; the sentence when
    /// there is none.
    func crashField(sends: Bool, timeZone: TimeZone = .current) -> String? {
        guard let text = crashText(timeZone: timeZone) else { return Self.noCrashSentence }
        return sends ? text : nil
    }

    static func formatter(_ format: String, _ timeZone: TimeZone) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = format
        return formatter
    }
}

/// Lines of Lynk Key's log with the same source and message, as one line: the newest time and
/// the count. Merging comes before `ReportDiagnostics.sentLineLimit`, so a burst of one
/// error does not push every other line out of the report.
struct ReportLogLine: Equatable, Sendable {
    enum Source: Equatable, Sendable { case app, inputMethod }

    let newest: Date
    let source: Source
    /// One line, without private values (`withoutPrivateValues`).
    let message: String
    var count: Int

    static let appLabel = "Lynk Key"
    static var inputMethodLabel: String {
        String(
            localized: "input method",
            comment:
                "Problem report window, Lynk Key’s error log: the line came from the input method.")
    }

    func sourceLabel(inputMethodLabel: String = Self.inputMethodLabel) -> String {
        source == .app ? Self.appLabel : inputMethodLabel
    }

    /// "×28"; nil for a line seen once.
    var countLabel: String? { count > 1 ? "×\(count)" : nil }

    /// `faults` (newest first) merged, in the order of each line's newest occurrence.
    static func merge(_ faults: [FaultLogEntry], subsystemPrefix: String) -> [ReportLogLine] {
        var lines: [ReportLogLine] = []
        var index: [String: Int] = [:]
        for entry in faults {
            let source: Source = entry.subsystem == subsystemPrefix ? .app : .inputMethod
            let message = withoutPrivateValues(
                entry.message.split(whereSeparator: \.isNewline).joined(separator: " "))
            let key = "\(source)\u{0}\(message)"
            if let i = index[key] {
                lines[i].count += 1
            } else {
                index[key] = lines.count
                lines.append(
                    ReportLogLine(newest: entry.date, source: source, message: message, count: 1))
            }
        }
        return lines
    }

    /// `message` without the value of `folder=`. Releases of Lynk Key logged the input-source
    /// cache folder in public, and a folder is named after the bundle ID of one of the user's
    /// apps (D8); those lines stay in the log store until macOS removes them.
    static func withoutPrivateValues(_ message: String) -> String {
        message.replacing(/(^|\s)folder=\S*/) { match in match.output.1 + "folder=" }
    }
}

/// The first of several results to arrive, handed to one waiting continuation.
private final class FirstResult<Value: Sendable>: Sendable {
    private struct State: Sendable {
        var value: Value?
        var continuation: CheckedContinuation<Value, Never>?
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    var isFinished: Bool { state.withLock { $0.value != nil } }

    func wait(_ continuation: CheckedContinuation<Value, Never>) {
        let ready = state.withLock { state -> Value? in
            if let value = state.value { return value }
            state.continuation = continuation
            return nil
        }
        if let ready { continuation.resume(returning: ready) }
    }

    func finish(_ value: Value) {
        let waiting = state.withLock { state -> CheckedContinuation<Value, Never>? in
            guard state.value == nil else { return nil }
            state.value = value
            defer { state.continuation = nil }
            return state.continuation
        }
        waiting?.resume(returning: value)
    }
}
