import AppKit
import Foundation
import LynkKeyShared

/// The content of "Report a Typing Problem" (`ReportView`) and the prefilled GitHub issue it
/// opens (D8). The issue URL carries only what the window shows, as the window promises.
struct ProblemReport: Equatable {
    /// "Problem".
    enum Kind: String, CaseIterable, Identifiable {
        case missingText, repeatedText, wrongMarks, other
        var id: String { rawValue }

        var title: String {
            switch self {
            case .missingText: String(localized: "Missing Text")
            case .repeatedText: String(localized: "Repeated Text")
            case .wrongMarks: String(localized: "Wrong Marks")
            case .other:
                String(localized: "Other", comment: "Kind of typing problem: none of the others.")
            }
        }
    }

    /// "App": the app's name as the popup shows it.
    var app: String
    /// "Website" (optional).
    var website: String = ""
    var kind: Kind = .missingText
    // "Example":
    /// "Keys typed".
    var keys: String = ""
    /// "Text that came out".
    var got: String = ""
    /// "Correct text".
    var expected: String = ""
    // "Included":
    /// "macOS 27.2".
    var macOS: String
    /// `AppVersion.reportVersion`.
    var lynkKeyVersion: String
    /// "Telex", "VNI", "Simple Telex".
    var typingMethod: String
    /// The underline rule of the chosen app: "Underline" or "No Underline" (D5, D13).
    var underline: String
    /// The chosen app's version, when its bundle has one (N5).
    var appVersion: String?
    // "Lynk Key’s Errors on This Mac" (`ReportDiagnostics.logField`, `crashField`):
    var lynkKeyFaults: String?
    var inputMethodCrashes: String?

    /// Where the issue is filed, and the issue form it opens
    /// (.github/ISSUE_TEMPLATE/typing-problem.yml).
    static let newIssueURL = URL(string: "https://github.com/waynedevvn/LynkKey/issues/new")!
    static let template = "typing-problem.yml"
    /// "See reports others have filed": the repository's issue search, in the browser (N2).
    static let issueSearchURL = URL(
        string: "https://github.com/waynedevvn/LynkKey/issues?q=is%3Aissue")!

    /// The longest prefilled URL Lynk Key opens with the log in it. Below the 6,575 characters
    /// GitHub still opened when not signed in (docs/internal/research/ProblemReporting.md
    /// section 1); GitHub publishes no limit.
    static let maxURLLength = 6_000

    /// The "Included" items, in the artboard's order: macOS, Lynk Key, typing method, underline,
    /// the app and its version.
    var included: [String] {
        [macOS, lynkKeyVersion, typingMethod, underline, appVersion.map { "\(app) \($0)" }]
            .compactMap {
                $0
            }
    }

    /// "macOS 27 · Lynk Key 0.1.0 (6520, a1b2c3d) · Telex · No Underline · Chrome 131.0".
    var includedLine: String { included.joined(separator: " · ") }

    /// The issue title: the app and the kind, both shown in the window.
    var title: String { "\(app): \(kind.title)" }

    /// The non-empty issue form fields, by their `id` in typing-problem.yml, which GitHub
    /// fills from query parameters of the same names.
    var fields: [(id: String, value: String)] {
        let all: [(String, String?)] = [
            ("app", app),
            ("app-version", appVersion),
            ("website", website.trimmingCharacters(in: .whitespacesAndNewlines)),
            ("problem", kind.title),
            ("keys", keys),
            ("got", got),
            ("expected", expected),
            ("macos", macOS),
            ("lynkkey-version", lynkKeyVersion),
            ("settings", "\(typingMethod) · \(underline)"),
            ("lynkkey-faults", lynkKeyFaults),
            ("lynkkey-crashes", inputMethodCrashes),
        ]
        return all.compactMap { id, value in
            guard let value, !value.isEmpty else { return nil }
            return (id, value)
        }
    }

    /// The prefilled "new issue" URL, without the log field when `includingLog` is false,
    /// encoded down to RFC 3986's unreserved characters: `URLQueryItem` leaves "+", which
    /// GitHub reads as a space.
    func issueURL(includingLog: Bool = true) -> URL {
        let sent = fields.filter { includingLog || $0.id != "lynkkey-faults" }
        return Self.newIssueURL(
            query: [("template", Self.template), ("title", title)] + sent.map { ($0.id, $0.value) })
    }

    /// A blank issue (no template) with the title and a body that asks to paste the report
    /// from the clipboard. The repository allows blank issues (no
    /// .github/ISSUE_TEMPLATE/config.yml turns them off).
    func blankIssueURL() -> URL {
        Self.newIssueURL(query: [("title", title), ("body", Self.pastePrompt)])
    }

    /// The body of `blankIssueURL`.
    static var pastePrompt: String {
        String(
            localized:
                "Lynk Key copied this report to the clipboard because it is too long to prefill. Paste it here.",
            comment:
                "Body of the GitHub issue the problem report window opens when the report is too long to prefill; the user pastes the report under it."
        )
    }

    private static func newIssueURL(query items: [(String, String)]) -> URL {
        var components = URLComponents(url: newIssueURL, resolvingAgainstBaseURL: false)!
        components.percentEncodedQuery =
            items
            .map { "\($0.0)=\(encode($0.1))" }
            .joined(separator: "&")
        return components.url!
    }

    /// How "Open on GitHub" sends the report.
    enum OpenPlan: Equatable {
        /// Open `url`, which carries everything.
        case open(URL)
        /// Put `log` on the clipboard, then open `url`, which has no log field.
        case copyLogThenOpen(log: String, url: URL)
        /// Put the whole report (`plainText`) on the clipboard, then open `url`, a blank issue
        /// that asks to paste it (`blankIssueURL`).
        case copyReportThenOpen(text: String, url: URL)
    }

    /// The whole URL when it fits `maxLength`; else the URL without the log, the log going
    /// through the clipboard, when that fits; else the whole report goes through the
    /// clipboard.
    func openPlan(maxLength: Int = Self.maxURLLength) -> OpenPlan {
        let url = issueURL()
        guard url.absoluteString.count > maxLength else { return .open(url) }
        if let lynkKeyFaults {
            let withoutLog = issueURL(includingLog: false)
            if withoutLog.absoluteString.count <= maxLength {
                return .copyLogThenOpen(log: lynkKeyFaults, url: withoutLog)
            }
        }
        return .copyReportThenOpen(text: plainText, url: blankIssueURL())
    }

    /// The report as plain text, for "Copy Report": the title, then each field the issue
    /// gets under the window's label.
    var plainText: String {
        func line(_ label: String, _ value: String?) -> String? {
            guard let value, !value.isEmpty else { return nil }
            return "\(label): \(value)"
        }
        let appLine = appVersion.map { "\(app) \($0)" } ?? app
        let head = [
            title,
            "",
            line(String(localized: "App"), appLine),
            line(
                String(localized: "Website"),
                website.trimmingCharacters(in: .whitespacesAndNewlines)),
            line(String(localized: "Problem"), kind.title),
            line(String(localized: "Keys typed"), keys),
            line(String(localized: "Text that came out"), got),
            line(String(localized: "Correct text"), expected),
            line(
                String(localized: "Included"),
                [macOS, lynkKeyVersion, typingMethod, underline].joined(separator: " · ")),
        ].compactMap { $0 }
        var blocks = [head.joined(separator: "\n")]
        if let lynkKeyFaults, !lynkKeyFaults.isEmpty {
            blocks.append("\(String(localized: "Lynk Key’s Error Log")):\n\(lynkKeyFaults)")
        }
        if let line = line(String(localized: "Input Method Quit Unexpectedly"), inputMethodCrashes)
        {
            blocks.append(line)
        }
        return blocks.joined(separator: "\n\n")
    }

    static func encode(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: unreserved) ?? ""
    }

    private static let unreserved = CharacterSet(
        charactersIn:
            "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")

    /// "macOS 27.2" (the patch number only when there is one).
    static func macOSName(
        _ version: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion
    ) -> String {
        var name = "macOS \(version.majorVersion).\(version.minorVersion)"
        if version.patchVersion > 0 { name += ".\(version.patchVersion)" }
        return name
    }

    /// The underline rule of `bundleID` as the Apps page names it (D5, D13).
    static func underlineName(_ settings: LynkKeySettings, bundleID: String?) -> String {
        let on = bundleID.flatMap { settings.rule(for: $0)?.underline } ?? false
        return on ? String(localized: "Underline") : String(localized: "No Underline")
    }
}

/// An app the report can be about.
struct ReportedApp: Identifiable, Equatable, Sendable {
    let bundleID: String
    let name: String
    /// `CFBundleShortVersionString`, else nil.
    let version: String?
    /// The app's bundle, for its icon in the popup.
    var url: URL?
    var id: String { bundleID }

    init(bundleID: String, name: String, version: String?, url: URL? = nil) {
        self.bundleID = bundleID
        self.name = name
        self.version = version
        self.url = url
    }

    /// From the app's bundle on disk.
    init?(bundleID: String?, url: URL?, fallbackName: String?) {
        guard let bundleID, !bundleID.isEmpty else { return nil }
        let name = url.map(AppDirectory.name(at:)) ?? fallbackName ?? bundleID
        let info = url.flatMap { Bundle(url: $0)?.infoDictionary }
        let version = (info?["CFBundleShortVersionString"] as? String).flatMap {
            $0.isEmpty ? nil : $0
        }
        self.init(bundleID: bundleID, name: name, version: version, url: url)
    }

    init?(_ app: NSRunningApplication) {
        self.init(
            bundleID: app.bundleIdentifier, url: app.bundleURL, fallbackName: app.localizedName)
    }

    /// The popup's list: the regular running apps, without Lynk Key, by name, plus `previous`
    /// when it has quit since (it is still the likely subject).
    static func choices(running: [ReportedApp], previous: ReportedApp?, own: String?)
        -> [ReportedApp]
    {
        var seen = Set<String>()
        var list = (running + [previous].compactMap { $0 })
            .filter { $0.bundleID != own && seen.insert($0.bundleID).inserted }
        list.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        return list
    }
}

/// The app the user was in right before Lynk Key, the likely subject of a report, to fill "App".
/// macOS keeps no history of the frontmost app, so Lynk Key follows activations from launch. Kept
/// in memory only (D8).
@MainActor
final class PreviousAppTracker {
    static let shared = PreviousAppTracker()

    private(set) var previous: ReportedApp?
    private var observer: NSObjectProtocol?
    private let own = Bundle.main.bundleIdentifier

    func start() {
        guard observer == nil else { return }
        if let app = NSWorkspace.shared.frontmostApplication { record(app) }
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            let candidate = app.flatMap { $0.activationPolicy == .regular ? ReportedApp($0) : nil }
            MainActor.assumeIsolated { self?.record(candidate) }
        }
    }

    private func record(_ app: NSRunningApplication) {
        guard app.activationPolicy == .regular else { return }
        record(ReportedApp(app))
    }

    private func record(_ app: ReportedApp?) {
        guard let app, app.bundleID != own else { return }
        previous = app
    }
}
