import Foundation
import Testing

@testable import LynkKey

@Suite("Report URL length and copy (D8)")
struct ReportURLTests {
    private func report(log: String?, keys: String = "tieengs Vieetj") -> ProblemReport {
        ProblemReport(
            app: "Google Chrome", website: "messenger.com", kind: .missingText, keys: keys,
            got: "tiếng Vit", expected: "tiếng Việt", macOS: "macOS 27.2",
            lynkKeyVersion: "Lynk Key 0.1.0 (6520, a1b2c3d)", typingMethod: "Telex",
            underline: "No Underline",
            appVersion: "143.0", lynkKeyFaults: log, inputMethodCrashes: "1 times")
    }

    private func names(_ url: URL) -> [String] {
        (URLComponents(url: url, resolvingAgainstBaseURL: false)?.percentEncodedQuery ?? "")
            .split(separator: "&").map { String($0.split(separator: "=")[0]) }
    }

    @Test("the threshold sits below the 6,575 characters GitHub opened signed out")
    func threshold() {
        #expect(ProblemReport.maxURLLength < 6_575)
    }

    @Test("fits: the whole URL opens, the log in it")
    func underThreshold() {
        let short = report(log: "09/12 23:00  Lynk Key  event=x")
        guard case .open(let url) = short.openPlan() else {
            Issue.record("expected .open")
            return
        }
        #expect(names(url).contains("lynkkey-faults"))
        #expect(url == short.issueURL())
    }

    @Test("fits without the log: the URL has no log field and the log goes to the clipboard")
    func overThreshold() {
        let log = (1...20).map {
            "11/12 14:\($0)  Lynk Key  event=enable-failed kind=invalidSignature reason=\($0)  ×28"
        }
        .joined(separator: "\n")
        let long = report(log: String(repeating: log + "\n", count: 3))
        #expect(long.issueURL().absoluteString.count > ProblemReport.maxURLLength)
        guard case .copyLogThenOpen(let copied, let url) = long.openPlan() else {
            Issue.record("expected the clipboard")
            return
        }
        #expect(copied == long.lynkKeyFaults)
        #expect(!names(url).contains("lynkkey-faults"))
        #expect(names(url).contains("lynkkey-crashes") && names(url).contains("keys"))
        #expect(url == long.issueURL(includingLog: false))
    }

    @Test(
        "too long even without the log: the whole report goes to the clipboard and a blank issue opens"
    )
    func tooLongEvenWithoutLog() {
        let longKeys = String(repeating: "tieengs Vieetj ", count: 500)
        for log in ["09/12 23:00  Lynk Key  event=x", nil] {
            let long = report(log: log, keys: longKeys)
            #expect(
                long.issueURL(includingLog: false).absoluteString.count > ProblemReport.maxURLLength
            )
            guard case .copyReportThenOpen(let text, let url) = long.openPlan() else {
                Issue.record("expected the whole report on the clipboard")
                continue
            }
            #expect(text == long.plainText)
            #expect(url == long.blankIssueURL())
        }
    }

    @Test("the blank issue: no template, the title and the paste prompt, encoded")
    func blankIssue() throws {
        let sample = report(log: nil)
        let url = sample.blankIssueURL()
        #expect(
            url.scheme == "https" && url.host == "github.com"
                && url.path == "/waynedevvn/LynkKey/issues/new")
        #expect(names(url) == ["title", "body"])
        let raw = try #require(
            URLComponents(url: url, resolvingAgainstBaseURL: false)?.percentEncodedQuery)
        #expect(!raw.contains(" ") && !raw.contains("+"))
        let values = Dictionary(
            uniqueKeysWithValues: raw.split(separator: "&").map { pair in
                let parts = pair.split(separator: "=", maxSplits: 1)
                return (String(parts[0]), String(parts[1]).removingPercentEncoding ?? "")
            })
        #expect(values["title"] == "Google Chrome: Missing Text")
        #expect(values["body"] == ProblemReport.pastePrompt)
        #expect(url.absoluteString.count < ProblemReport.maxURLLength)
    }

    @Test("the paste prompt and the too-long wording follow the artboard")
    func tooLongWording() {
        #expect(
            Catalog.text(
                "Lynk Key copied this report to the clipboard because it is too long to prefill. Paste it here.",
                "vi")
                == "Lynk Key đã sao chép báo lỗi này vào bảng nhớ tạm vì nó dài quá để điền sẵn. Hãy dán vào đây."
        )
        #expect(
            Catalog.text("Copy Report and Open GitHub", "vi") == "Sao chép báo lỗi và mở GitHub")
        #expect(
            Catalog.text(
                "This report is too long for GitHub to fill in, even without the log. When opening GitHub, Lynk Key copies the whole report to the clipboard, replacing what’s there, so you can paste it into the report page.",
                "vi")
                == "Báo lỗi này dài quá để GitHub điền sẵn, kể cả khi bỏ nhật ký. Khi mở GitHub, Lynk Key sao chép cả báo lỗi vào bảng nhớ tạm, thay cho thứ đang có trong đó, để bạn dán vào trang báo lỗi."
        )
    }

    @Test("Copy Report holds every field the issue gets")
    func plainText() {
        let text = report(log: "09/12 23:00  Lynk Key  event=x").plainText
        for part in [
            "Google Chrome: Missing Text", "Google Chrome 143.0", "messenger.com", "tieengs Vieetj",
            "tiếng Vit", "tiếng Việt", "macOS 27.2", "Telex", "09/12 23:00  Lynk Key  event=x",
            "1 times",
        ] {
            #expect(text.contains(part), "\(part)")
        }
    }
}
