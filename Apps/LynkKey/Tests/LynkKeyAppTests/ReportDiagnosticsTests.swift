import Foundation
import Testing

@testable import LynkKey

@Suite("Lynk Key's errors in a report (D8)")
struct ReportDiagnosticsTests {
    private let prefix = "com.example.lynkkey"
    private let utc = TimeZone(identifier: "UTC")!
    private let now = Date(timeIntervalSince1970: 1_796_860_800)  // 10/12 00:00 UTC

    private func fault(_ minutesAgo: Int, _ subsystem: String? = nil, _ message: String = "event=x")
        -> FaultLogEntry
    {
        FaultLogEntry(
            date: now.addingTimeInterval(-Double(minutesAgo) * 60), level: .error,
            subsystem: subsystem ?? prefix, category: "app", message: message)
    }

    private func diagnostics(faults: [FaultLogEntry] = [], crashes: [InputMethodCrash] = [])
        -> ReportDiagnostics
    {
        ReportDiagnostics(
            faults: faults, crashes: crashes, subsystemPrefix: prefix,
            since: now.addingTimeInterval(-ReportDiagnostics.window))
    }

    @Test func onlyTheLastSevenDaysNewestFirst() {
        let week = 7 * 24 * 60
        let result = diagnostics(
            faults: [
                fault(10, nil, "event=a"), fault(week + 1, nil, "event=old"),
                fault(5, nil, "event=b"),
            ],
            crashes: [
                InputMethodCrash(
                    date: now.addingTimeInterval(-Double(week + 1) * 60),
                    exceptionType: "EXC_CRASH", signal: nil)
            ])
        #expect(result.faults.map(\.message) == ["event=b", "event=a"])
        #expect(result.crashes.isEmpty)
    }

    @Test func logLinesNameTheSourceAndKeepOneLineEach() throws {
        let result = diagnostics(faults: [
            fault(60, prefix + ".inputmethod.LynkKey", "event=menu-nil\nmain=0"),
            fault(120, prefix, "event=install-copy-failed code=513"),
        ])
        let text = try #require(result.logText(timeZone: utc, inputMethodLabel: "bộ gõ"))
        #expect(
            text == """
                09/12 23:00  bộ gõ     event=menu-nil main=0
                09/12 22:00  Lynk Key  event=install-copy-failed code=513
                """)
    }

    @Test func logIsCappedWithTheOlderCount() throws {
        let result = diagnostics(faults: (1...23).map { fault($0, nil, "event=\($0)") })
        let lines = try #require(result.logText(timeZone: utc)).components(separatedBy: "\n")
        #expect(lines.count == ReportDiagnostics.sentLineLimit + 1)
        #expect(lines.first?.hasSuffix("event=1") == true)
        #expect(lines[ReportDiagnostics.sentLineLimit - 1].hasSuffix("event=20"))
        #expect(lines.last == "+3 older lines")
        let exact = try #require(
            diagnostics(faults: (1...20).map { fault($0) }).logText(timeZone: utc))
        #expect(!exact.contains("older"))
    }

    @Test func crashTextNamesTheNewest() throws {
        let crashes = [
            InputMethodCrash(
                date: now.addingTimeInterval(-3_600), exceptionType: "EXC_BAD_ACCESS",
                signal: "SIGBUS"),
            InputMethodCrash(
                date: now.addingTimeInterval(-60), exceptionType: "EXC_CRASH", signal: "SIGSEGV"),
        ]
        let text = try #require(diagnostics(crashes: crashes).crashText(timeZone: utc))
        #expect(text == "2 times, last on 09/12 at 23:59 · EXC_CRASH (SIGSEGV)")
        let one = try #require(diagnostics(crashes: [crashes[1]]).crashText(timeZone: utc))
        #expect(one == "Once, on 09/12 at 23:59 · EXC_CRASH (SIGSEGV)")
        #expect(diagnostics().crashText() == nil)
        #expect(diagnostics().logText() == nil)
    }

    @Test func aFieldIsSentOnlyWhenItsCheckboxIsOn() {
        let base = ProblemReport(
            app: "Notes", macOS: "macOS 27.2", lynkKeyVersion: "Lynk Key 0.1.0",
            typingMethod: "Telex",
            underline: "No Underline")
        #expect(!base.fields.map(\.id).contains("lynkkey-faults"))
        #expect(!base.fields.map(\.id).contains("lynkkey-crashes"))
        var on = base
        on.lynkKeyFaults = "09/12 23:00  Lynk Key  event=x"
        on.inputMethodCrashes = "2 times"
        let values = Dictionary(uniqueKeysWithValues: on.fields.map { ($0.id, $0.value) })
        #expect(values["lynkkey-faults"] == on.lynkKeyFaults)
        #expect(values["lynkkey-crashes"] == "2 times")
    }

    @Test func vietnameseWordingFollowsTheArtboard() {
        #expect(
            Catalog.text("Lynk Key’s Errors on This Mac", "vi") == "Lỗi của Lynk Key trên máy này")
        #expect(Catalog.text("Lynk Key’s Error Log", "vi") == "Nhật ký lỗi của Lynk Key")
        #expect(Catalog.text("Input Method Quit Unexpectedly", "vi") == "Bộ gõ thoát đột ngột")
        #expect(Catalog.text("%lld lines in the last 7 days", "vi") == "%lld dòng trong 7 ngày qua")
        #expect(Catalog.text("%lld times, last on %@", "vi") == "%lld lần, gần nhất %@")
        #expect(Catalog.text("Once, on %@", "vi") == "1 lần, %@")
        #expect(Catalog.text("+%lld older lines", "vi") == "+%lld dòng cũ hơn")
        #expect(Catalog.text("input method", "vi") == "bộ gõ")
        #expect(
            Catalog.text("%lld lines in the last 7 days, merged into %lld", "vi")
                == "%1$lld dòng trong 7 ngày qua, gộp còn %2$lld dòng")
        #expect(
            Catalog.text("Reading Lynk Key’s error log and crash reports…", "vi")
                == "Đang đọc nhật ký lỗi và báo cáo crash của Lynk Key…")
        #expect(
            Catalog.text("Lynk Key found no errors in the last 7 days.", "vi")
                == "Không thấy lỗi nào của Lynk Key trong 7 ngày qua.")
        #expect(
            Catalog.text("None in the last 7 days.", "vi") == "Không có lần nào trong 7 ngày qua.")
        #expect(
            Catalog.text(
                "This account can’t read the macOS log, so the report goes without the log.", "vi")
                == "Tài khoản này không đọc được nhật ký của macOS, nên báo lỗi gửi đi không kèm nhật ký."
        )
        #expect(
            Catalog.text(
                "Reading the log took too long, so Lynk Key stopped. The report goes without the log unless you read it again.",
                "vi")
                == "Đọc nhật ký lâu quá nên Lynk Key đã dừng. Báo lỗi gửi đi không kèm nhật ký, trừ khi bạn đọc lại."
        )
        #expect(Catalog.text("Read Again", "vi") == "Đọc lại")
    }
}
