import Foundation
import Testing

@testable import LynkKey

@Suite("Report log lines merged (D8)")
struct ReportLogLineTests {
    private let prefix = "com.example.lynkkey"
    private let utc = TimeZone(identifier: "UTC")!
    private let now = Date(timeIntervalSince1970: 1_796_860_800)  // 10/12 00:00 UTC

    private func fault(_ minutesAgo: Int, _ message: String, inputMethod: Bool = false)
        -> FaultLogEntry
    {
        FaultLogEntry(
            date: now.addingTimeInterval(-Double(minutesAgo) * 60), level: .error,
            subsystem: inputMethod ? prefix + ".inputmethod.LynkKey" : prefix, category: "app",
            message: message)
    }

    private func diagnostics(_ faults: [FaultLogEntry]) -> ReportDiagnostics {
        ReportDiagnostics(
            faults: faults, crashes: [], subsystemPrefix: prefix,
            since: now.addingTimeInterval(-ReportDiagnostics.window))
    }

    @Test("same source and message merge into one line with the newest time and ×N")
    func sameSourceAndMessageMerge() throws {
        let result = diagnostics([
            fault(30, "event=a"), fault(10, "event=a"), fault(20, "event=b"), fault(5, "event=a"),
        ])
        #expect(result.logLines.map(\.message) == ["event=a", "event=b"])
        #expect(result.logLines.map(\.count) == [3, 1])
        #expect(result.logLines.first?.newest == now.addingTimeInterval(-5 * 60))
        let text = try #require(result.logText(timeZone: utc, inputMethodLabel: "bộ gõ"))
        #expect(
            text == """
                09/12 23:55  Lynk Key    event=a  ×3
                09/12 23:40  Lynk Key    event=b
                """)
        #expect(result.logSummary == "4 lines in the last 7 days, merged into 2")
        #expect(diagnostics([fault(1, "event=a")]).logSummary == "1 lines in the last 7 days")
    }

    @Test("the same message from the app and from the input method stays two lines")
    func differentSourceDoesNotMerge() {
        let lines = diagnostics([fault(1, "event=x"), fault(2, "event=x", inputMethod: true)])
            .logLines
        #expect(lines.map(\.source) == [.app, .inputMethod])
        #expect(lines.map(\.count) == [1, 1])
    }

    @Test("the 20-line limit counts merged lines")
    func limitAfterMerging() throws {
        // 30 lines of 21 kinds: merged, one kind is left out.
        let faults =
            (1...21).map { fault($0, "event=\($0)") } + (1...9).map { fault(100 + $0, "event=1") }
        let result = diagnostics(faults)
        #expect(result.logLines.count == 21)
        let lines = try #require(result.logText(timeZone: utc)).components(separatedBy: "\n")
        #expect(lines.count == ReportDiagnostics.sentLineLimit + 1)
        #expect(lines.first?.hasSuffix("event=1  ×10") == true)
        #expect(lines.last == "+1 older lines")
        let twenty =
            (1...20).map { fault($0, "event=\($0)") } + (1...50).map { fault(100 + $0, "event=1") }
        #expect(
            try #require(diagnostics(twenty).logText(timeZone: utc)).components(separatedBy: "\n")
                .count == 20)
    }

    @Test("the folder= value is stripped before lines show, merge and go out")
    func folderValueStripped() throws {
        #expect(
            ReportLogLine.withoutPrivateValues(
                "event=cache-folder-unlisted folder=com.apple.Safari")
                == "event=cache-folder-unlisted folder=")
        #expect(
            ReportLogLine.withoutPrivateValues("folder=com.vng.zalo event=x") == "folder= event=x")
        #expect(
            ReportLogLine.withoutPrivateValues("event=x subfolder=keep") == "event=x subfolder=keep"
        )
        let result = diagnostics([
            fault(1, "event=cache-folder-unlisted folder=com.apple.Safari"),
            fault(2, "event=cache-folder-unlisted folder=com.vng.zalo"),
        ])
        let text = try #require(result.logText(timeZone: utc))
        #expect(!text.contains("Safari") && !text.contains("zalo"))
        #expect(result.logLines.map(\.count) == [2])
    }

    @Test("without lines, the row's sentence is what the issue gets")
    func sentences() {
        let empty = diagnostics([])
        #expect(empty.logSentence == "Lynk Key found no errors in the last 7 days.")
        #expect(empty.logField(sendsLines: true) == empty.logSentence)
        #expect(empty.logField(sendsLines: false) == empty.logSentence)
        #expect(empty.crashField(sends: true) == "None in the last 7 days.")
        var unreadable = diagnostics([])
        unreadable.logState = .unreadable
        #expect(
            unreadable.logField(sendsLines: true)
                == "This account can’t read the macOS log, so the report goes without the log.")
        var timedOut = diagnostics([])
        timedOut.logState = .timedOut
        #expect(
            timedOut.logField(sendsLines: true)?.hasPrefix("Reading the log took too long") == true)
        let lines = diagnostics([fault(1, "event=a")])
        #expect(lines.logSentence == nil)
        #expect(lines.logField(sendsLines: false) == nil)
        #expect(lines.logField(sendsLines: true, timeZone: utc) == lines.logText(timeZone: utc))
        #expect(lines.logField(sendsLines: true, timeZone: utc)?.hasSuffix("event=a") == true)
    }

    @Test("a log read past its time limit stops as timed out, without waiting for the read")
    func readTimesOut() async {
        let read = HeldRead()
        let (faults, state) = await ReportDiagnostics.readLog(timeout: .milliseconds(50)) { _ in
            read.waitForRelease()
            return [
                FaultLogEntry(
                    date: Date(), level: .error, subsystem: "s", category: "c", message: "m")
            ]
        }
        let readFinishedFirst = read.isFinished
        read.release()
        #expect(state == .timedOut)
        #expect(faults.isEmpty)
        #expect(!readFinishedFirst)
    }

    @Test("a read that throws is unreadable; one that returns is read")
    func readResults() async {
        struct StoreClosed: Error {}
        let (_, unreadable) = await ReportDiagnostics.readLog(timeout: .seconds(5)) { _ in
            throw StoreClosed()
        }
        #expect(unreadable == .unreadable)
        let (faults, read) = await ReportDiagnostics.readLog(timeout: .seconds(5)) { _ in
            [
                FaultLogEntry(
                    date: Date(), level: .error, subsystem: "s", category: "c", message: "m")
            ]
        }
        #expect(read == .read)
        #expect(faults.count == 1)
    }

    @Test("a cancelled read returns at once")
    func readCancelled() async {
        let task = Task {
            await ReportDiagnostics.readLog(timeout: .seconds(30)) { shouldStop in
                while !shouldStop() { Thread.sleep(forTimeInterval: 0.01) }
                throw CancellationError()
            }
        }
        task.cancel()
        let (_, state) = await task.value
        #expect(state == .timedOut)
    }
}

/// A log read that returns only once the test releases it, so a test can tell whether
/// `readLog` returned before the read without timing either. Gives up after 30 s so a
/// `readLog` that waits for it fails instead of hanging.
private final class HeldRead: @unchecked Sendable {
    private let condition = NSCondition()
    private var released = false
    private var finished = false

    var isFinished: Bool { condition.withLock { finished } }

    func waitForRelease() {
        condition.withLock {
            let deadline = Date().addingTimeInterval(30)
            while !released, condition.wait(until: deadline) {}
            finished = true
        }
    }

    func release() {
        condition.withLock {
            released = true
            condition.broadcast()
        }
    }
}
