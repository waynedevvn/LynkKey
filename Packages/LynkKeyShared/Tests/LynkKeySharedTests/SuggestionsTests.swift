import Testing

@testable import LynkKeyShared

@Suite("Suggestions and stored rules")
struct SuggestionsTests {
    let list = CompatibilityList(
        version: 1,
        apps: [
            .init(bundleIDs: ["vscode"], name: "VS Code"),
            .init(bundleIDs: ["teams2", "teams1"], name: "Teams"),
            .init(bundleIDs: ["chrome"], name: "Chrome"),
            .init(bundleIDs: ["firefox"], name: "Firefox", suggestUnderline: false),
        ])
    let installed: (String) -> Bool = { _ in true }

    @Test("installed suggested apps without a stored rule, in list order, nothing stored")
    func suggestions() {
        let s = LynkKeySettings(appRules: [AppRule(bundleID: "word", displayName: "Word")])
        let rows = s.suggestions(from: list) { $0 != "teams1" }
        #expect(rows.map(\.bundleID) == ["vscode", "teams2", "chrome"])
        // Each row is the rule "Bật gạch chân" stores.
        #expect(
            rows[0]
                == AppRule(
                    bundleID: "vscode", displayName: "VS Code", underline: true, source: .suggested)
        )
        #expect(rows[1].displayName == "Teams")
        #expect(s.appRules.map(\.bundleID) == ["word"])
    }

    @Test("uninstalled and not-suggested apps are not suggested; empty list, no rows")
    func nothingApplies() {
        #expect(LynkKeySettings().suggestions(from: list) { _ in false }.isEmpty)
        #expect(LynkKeySettings().suggestions(from: .empty, isInstalled: installed).isEmpty)
        #expect(
            !LynkKeySettings().suggestions(from: list, isInstalled: installed).map(\.bundleID)
                .contains(
                    "firefox"))
    }

    @Test("accepting stores an underline rule from the list and leaves Suggested (D13)")
    func accept() {
        var s = LynkKeySettings(appRules: [AppRule(bundleID: "word")])
        let chrome = s.suggestions(from: list, isInstalled: installed)[3]
        #expect(chrome.bundleID == "chrome")
        s.acceptSuggestion(chrome)
        #expect(
            s.appRules == [
                AppRule(bundleID: "word"),
                AppRule(
                    bundleID: "chrome", displayName: "Chrome", underline: true, source: .suggested),
            ])
        #expect(
            !s.suggestions(from: list, isInstalled: installed).map(\.bundleID).contains("chrome"))
        // Accepting always turns underline on, whatever the row carried.
        s.acceptSuggestion(AppRule(bundleID: "vscode", underline: false, source: .user))
        #expect(
            s.rule(for: "vscode")
                == AppRule(bundleID: "vscode", underline: true, source: .suggested))
    }

    @Test("an accepted rule set back to No Underline stays a rule; removing it suggests again")
    func backToDefault() {
        var s = LynkKeySettings()
        s.acceptSuggestion(s.suggestions(from: list, isInstalled: installed)[0])
        s.setUnderline(false, for: "vscode")
        #expect(
            s.rule(for: "vscode")
                == AppRule(
                    bundleID: "vscode", displayName: "VS Code",
                    underline: false, source: .suggested))
        #expect(s.suggestions(from: list, isInstalled: installed).first?.bundleID == "teams2")
        s.removeRule(for: "vscode")
        #expect(s.suggestions(from: list, isInstalled: installed).first?.bundleID == "vscode")
    }

    @Test("setUnderline keeps the rule's source and does nothing without a rule")
    func setUnderline() {
        var s = LynkKeySettings(appRules: [AppRule(bundleID: "word", underline: true)])
        s.setUnderline(false, for: "word")
        #expect(s.rule(for: "word") == AppRule(bundleID: "word", underline: false))
        s.setUnderline(true, for: "missing")
        #expect(s.appRules.count == 1)
    }

    @Test("a user rule for a suggested app removes the suggestion")
    func userRuleWins() {
        let s = LynkKeySettings(appRules: [AppRule(bundleID: "chrome", underline: false)])
        #expect(
            !s.suggestions(from: list, isInstalled: installed).map(\.bundleID).contains("chrome"))
    }
}
