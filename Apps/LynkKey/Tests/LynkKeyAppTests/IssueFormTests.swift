import Foundation
import LynkKeyShared
import Testing

@testable import LynkKey

@Suite("Issue form (D8)")
struct IssueFormTests {
    /// .github/ISSUE_TEMPLATE/typing-problem.yml, from this file's place in the repo.
    private static let form = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent(".github/ISSUE_TEMPLATE").appendingPathComponent(
            ProblemReport.template)

    /// Ids the form keeps but the window does not fill: builds released before the three
    /// examples send `example`.
    private static let legacyIDs: Set<String> = ["example"]

    @Test(
        "every field the URL fills is an id of the issue form; the form's other ids are the legacy ones"
    )
    func ids() throws {
        let text = try String(contentsOf: Self.form, encoding: .utf8)
        let ids = Set(
            text.split(separator: "\n").compactMap { line -> String? in
                let line = line.trimmingCharacters(in: .whitespaces)
                guard line.hasPrefix("id:") else { return nil }
                return line.dropFirst(3).trimmingCharacters(in: .whitespaces)
            })
        let report = ProblemReport(
            app: "A", website: "w", kind: .other, keys: "k", got: "g", expected: "e", macOS: "m",
            lynkKeyVersion: "d", typingMethod: "t", underline: "u", appVersion: "1",
            lynkKeyFaults: "f", inputMethodCrashes: "c")
        let filled = Set(report.fields.map(\.id))
        #expect(filled.count == report.fields.count)
        #expect(filled.isSubset(of: ids), "\(filled.subtracting(ids))")
        #expect(ids.subtracting(filled) == Self.legacyIDs)
    }
}
