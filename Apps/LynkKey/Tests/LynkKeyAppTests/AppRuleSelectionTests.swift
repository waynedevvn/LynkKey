import LynkKeyShared
import Testing

@testable import LynkKey

/// The selected rule of "App rules", which "−" removes.
@Suite("App rule selection")
struct AppRuleSelectionTests {
    let slack = AppRule(bundleID: "com.tinyspeck.slackmacgap", displayName: "Slack")
    let word = AppRule(bundleID: "com.microsoft.Word", displayName: "Microsoft Word")

    @Test("a shown rule stays selected")
    func kept() {
        #expect(AppRuleSelection.kept(slack.bundleID, among: [slack, word]) == slack.bundleID)
    }

    @Test("no selection once the rule is removed or the search hides it")
    func cleared() {
        #expect(AppRuleSelection.kept(slack.bundleID, among: [word]) == nil)
        #expect(AppRuleSelection.kept(slack.bundleID, among: []) == nil)
    }

    @Test("nothing selected stays nothing")
    func none() {
        #expect(AppRuleSelection.kept(nil, among: [slack, word]) == nil)
    }
}
