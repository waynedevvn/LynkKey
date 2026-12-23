import Foundation
import LynkKeyShared
import Testing

@testable import LynkKey

@Suite("Problem report (D8)")
struct ProblemReportTests {
    private func sample(
        website: String = "docs.google.com", keys: String = "tieengs Vieetj",
        appVersion: String? = "131.0"
    ) -> ProblemReport {
        ProblemReport(
            app: "Google Chrome", website: website, kind: .missingText, keys: keys,
            got: "tiếng Vit", expected: "tiếng Việt",
            macOS: "macOS 27.2", lynkKeyVersion: "Lynk Key 0.1.0 (6520, a1b2c3d)",
            typingMethod: "Telex",
            underline: "No Underline", appVersion: appVersion)
    }

    /// The query of `url` as (name, value) pairs, decoded.
    private func query(_ url: URL) -> [(String, String)] {
        URLComponents(url: url, resolvingAgainstBaseURL: false)!.percentEncodedQuery!
            .split(separator: "&")
            .map { pair in
                let parts = pair.split(
                    separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
                return (String(parts[0]), String(parts[1]).removingPercentEncoding!)
            }
    }

    @Test("\"Gửi kèm\": macOS, Lynk Key, typing method, underline, then the app and its version")
    func included() {
        #expect(
            sample().included == [
                "macOS 27.2", "Lynk Key 0.1.0 (6520, a1b2c3d)", "Telex", "No Underline",
                "Google Chrome 131.0",
            ])
        #expect(
            sample().includedLine
                == "macOS 27.2 · Lynk Key 0.1.0 (6520, a1b2c3d) · Telex · No Underline · Google Chrome 131.0"
        )
        // No version read from the app's bundle: none is made up (N5).
        #expect(sample(appVersion: nil).included.last == "No Underline")
    }

    @Test("the URL opens the issue form of waynedevvn/LynkKey with every field, nothing else")
    func url() {
        let report = sample()
        let url = report.issueURL()
        #expect(
            url.scheme == "https" && url.host == "github.com"
                && url.path == "/waynedevvn/LynkKey/issues/new")
        let items = query(url)
        #expect(
            items.map(\.0) == [
                "template", "title", "app", "app-version", "website", "problem",
                "keys", "got", "expected", "macos", "lynkkey-version", "settings",
            ])
        let values = Dictionary(uniqueKeysWithValues: items)
        #expect(values["template"] == "typing-problem.yml")
        #expect(values["title"] == "Google Chrome: Missing Text")
        #expect(values["app"] == "Google Chrome")
        #expect(values["app-version"] == "131.0")
        #expect(values["website"] == "docs.google.com")
        #expect(values["problem"] == "Missing Text")
        #expect(values["keys"] == "tieengs Vieetj")
        #expect(values["got"] == "tiếng Vit")
        #expect(values["expected"] == "tiếng Việt")
        #expect(values["macos"] == "macOS 27.2")
        #expect(values["lynkkey-version"] == "Lynk Key 0.1.0 (6520, a1b2c3d)")
        #expect(values["settings"] == "Telex · No Underline")
        // Every value is made of what the window shows: its fields and the "Included" line.
        let shown = [
            report.app, report.website, report.kind.title, report.keys, report.got, report.expected,
            report.includedLine,
        ]
        for (name, value) in items where name != "template" {
            for part in value.components(separatedBy: CharacterSet(charactersIn: ":·")) {
                let part = part.trimmingCharacters(in: .whitespaces)
                #expect(part.isEmpty || shown.contains { $0.contains(part) }, "\(name): \(part)")
            }
        }
    }

    @Test("empty fields are left out")
    func emptyFields() {
        let names = query(sample(website: "  ", keys: "", appVersion: nil).issueURL()).map(\.0)
        #expect(
            !names.contains("website") && !names.contains("keys") && !names.contains("app-version"))
    }

    @Test("values are percent-encoded: +, &, =, #, spaces, line breaks and Vietnamese survive")
    func encoding() {
        let example = "C++ & a=b #1 100%\nđã gõ: “tiếng Việt”"
        let url = sample(keys: example).issueURL()
        let raw = URLComponents(url: url, resolvingAgainstBaseURL: false)!.percentEncodedQuery!
        #expect(!raw.contains("+") && !raw.contains(" ") && !raw.contains("#"))
        #expect(raw.components(separatedBy: "&").count == 12)
        #expect(Dictionary(uniqueKeysWithValues: query(url))["keys"] == example)
    }

    @Test("macOS name, and the underline rule of the chosen app (D5, D13)")
    func helpers() {
        #expect(
            ProblemReport.macOSName(
                OperatingSystemVersion(majorVersion: 27, minorVersion: 2, patchVersion: 0))
                == "macOS 27.2")
        #expect(
            ProblemReport.macOSName(
                OperatingSystemVersion(majorVersion: 27, minorVersion: 2, patchVersion: 1))
                == "macOS 27.2.1")
        let settings = LynkKeySettings(appRules: [
            AppRule(bundleID: "com.google.Chrome", underline: true)
        ])
        #expect(ProblemReport.underlineName(settings, bundleID: "com.google.Chrome") == "Underline")
        #expect(
            ProblemReport.underlineName(settings, bundleID: "com.apple.Safari") == "No Underline")
        #expect(ProblemReport.underlineName(settings, bundleID: nil) == "No Underline")
    }

    @Test(
        "the app popup: running apps by name, without Lynk Key, the previous app kept after it quit"
    )
    func choices() {
        let chrome = ReportedApp(
            bundleID: "com.google.Chrome", name: "Google Chrome", version: "131.0")
        let notes = ReportedApp(bundleID: "com.apple.Notes", name: "Notes", version: nil)
        let lynkkey = ReportedApp(
            bundleID: "com.waynedevvn.lynkkey", name: "Lynk Key", version: "1.0.0")
        let zalo = ReportedApp(bundleID: "com.vng.zalo", name: "Zalo", version: "24.1")
        let list = ReportedApp.choices(
            running: [notes, lynkkey, chrome], previous: zalo, own: "com.waynedevvn.lynkkey")
        #expect(list.map(\.name) == ["Google Chrome", "Notes", "Zalo"])
        #expect(
            ReportedApp.choices(running: [chrome, chrome], previous: chrome, own: nil).count == 1)
    }

    @Test("the window's Vietnamese wording follows the artboard")
    func vietnamese() {
        #expect(Catalog.text("Report a Typing Problem", "vi") == "Báo ứng dụng gõ lỗi")
        #expect(Catalog.text("Open on GitHub", "vi") == "Mở trên GitHub")
        #expect(
            Catalog.text("%@: %@. Only what’s shown in this window is sent.", "vi")
                == "%1$@: %2$@. Chỉ gửi những gì có trong cửa sổ này.")
        #expect(Catalog.text("Missing Text", "vi") == "Mất chữ")
        #expect(Catalog.text("Report a Problem…", "vi") == "Báo lỗi…")
        #expect(
            Catalog.text(
                "When you open GitHub, Lynk Key sends what’s in this window to GitHub to fill in the report page. The report becomes public only after you read it over and send it yourself on that page.",
                "vi")
                == "Khi bạn mở GitHub, Lynk Key gửi những gì trong cửa sổ này tới GitHub để điền sẵn trang báo lỗi. Báo lỗi chỉ công khai sau khi bạn đọc lại và tự gửi ở trang đó."
        )
        #expect(
            Catalog.text("See reports others have filed", "vi") == "Xem các lỗi đã có người báo")
        #expect(Catalog.text("Example", "vi") == "Ví dụ")
        #expect(Catalog.text("Keys typed", "vi") == "Phím đã gõ")
        #expect(Catalog.text("Text that came out", "vi") == "Chữ hiện ra")
        #expect(Catalog.text("Correct text", "vi") == "Chữ đúng")
        #expect(Catalog.text("Copy Report", "vi") == "Sao chép báo lỗi")
        #expect(Catalog.text("Copy Log and Open GitHub", "vi") == "Sao chép nhật ký và mở GitHub")
        #expect(Catalog.text("Reopen on GitHub", "vi") == "Mở lại trên GitHub")
        #expect(Catalog.text("Close", "vi") == "Đóng")
        #expect(Catalog.text("Discard this report?", "vi") == "Bỏ báo lỗi này?")
        #expect(Catalog.text("Keep Writing", "vi") == "Tiếp tục viết")
        #expect(Catalog.text("Discard", "vi") == "Bỏ")
    }
}
