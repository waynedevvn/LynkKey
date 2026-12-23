import Foundation
import Testing

@testable import LynkKey

@Suite("Input method crash reports (D8)")
struct InputMethodCrashTests {
    private let modified = Date(timeIntervalSince1970: 1_000)

    private func ips(_ header: String, _ body: String? = nil) -> Data {
        Data((body.map { header + "\n" + $0 } ?? header).utf8)
    }

    @Test func headerTimeAndExceptionAreRead() throws {
        let data = ips(
            #"{"app_name":"LynkKeyInputMethod","timestamp":"2026-12-10 14:02:33.00 +0700","app_version":"0.1.0","build_version":"6520","bug_type":"309"}"#,
            #"{"procName":"LynkKeyInputMethod","exception":{"codes":"0x0","type":"EXC_CRASH","signal":"SIGSEGV"},"threads":[]}"#
        )
        let crash = try #require(InputMethodCrash(ips: data, modified: modified))
        #expect(crash.date == Date(timeIntervalSince1970: 1_796_886_153))
        #expect(crash.exceptionName == "EXC_CRASH (SIGSEGV)")
    }

    @Test func missingFieldsLeaveTheirPartOut() throws {
        let noTime = try #require(
            InputMethodCrash(
                ips: ips(
                    #"{"app_name":"LynkKeyInputMethod"}"#,
                    #"{"exception":{"type":"EXC_GUARD"}}"#), modified: modified))
        #expect(noTime.date == modified)
        #expect(noTime.exceptionName == "EXC_GUARD")
        let headerOnly = try #require(
            InputMethodCrash(ips: ips(#"{"timestamp":"garbled"}"#), modified: modified))
        #expect(headerOnly.date == modified)
        #expect(headerOnly.exceptionName == nil)
        let badBody = try #require(InputMethodCrash(ips: ips("{}", "not json"), modified: modified))
        #expect(badBody.exceptionName == nil)
    }

    @Test func garbageIsNoCrash() {
        #expect(InputMethodCrash(ips: Data(), modified: modified) == nil)
        #expect(InputMethodCrash(ips: ips("not json", "{}"), modified: modified) == nil)
        #expect(InputMethodCrash(ips: ips("[1,2]"), modified: modified) == nil)
    }

    @Test func onlyTheInputMethodsReportsCount() {
        #expect(InputMethodCrash.isReportName("LynkKeyInputMethod-2026-12-10-140233.ips"))
        #expect(!InputMethodCrash.isReportName("LynkKey-2026-12-10-140233.ips"))
        #expect(!InputMethodCrash.isReportName("LynkKeyInputMethod-2026-12-10-140233.diag"))
        #expect(!InputMethodCrash.isReportName("ExcUserFault_LynkKeyInputMethod-2026-12-10.ips"))
    }

    @Test func recentReadsOnlyReportsModifiedInTheWindow() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("InputMethodCrashTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let now = Date()
        func write(_ name: String, daysAgo: Double) throws {
            let file = directory.appendingPathComponent(name)
            try ips("{}", #"{"exception":{"type":"EXC_CRASH","signal":"SIGABRT"}}"#).write(to: file)
            try FileManager.default.setAttributes(
                [.modificationDate: now.addingTimeInterval(-daysAgo * 86_400)],
                ofItemAtPath: file.path)
        }
        try write("LynkKeyInputMethod-new.ips", daysAgo: 1)
        try write("LynkKeyInputMethod-old.ips", daysAgo: 8)
        try write("Other-new.ips", daysAgo: 1)
        let crashes = InputMethodCrash.recent(
            in: directory, since: now.addingTimeInterval(-ReportDiagnostics.window))
        #expect(crashes.count == 1)
        #expect(
            InputMethodCrash.recent(
                in: directory.appendingPathComponent("missing"), since: .distantPast
            ).isEmpty)
    }
}
