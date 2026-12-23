import Foundation
import Testing

@testable import LynkKey

@Suite("Report window close rule (HIG Modality)")
struct ReportCloseRuleTests {
    @Test("an empty draft closes at once")
    func emptyCloses() {
        var state = ReportDraftState()
        #expect(state.closeDecision == .close)
        // Not typed text: the app, the kind and the checkboxes.
        state.fields.appID = "com.google.Chrome"
        state.fields.kind = .wrongMarks
        state.fields.sendsFaults = false
        state.fields.website = "   "
        #expect(state.closeDecision == .close)
    }

    @Test("typed text asks before closing")
    func typedTextAsks() {
        for path in [\ReportFields.website, \.keys, \.got, \.expected] {
            var state = ReportDraftState()
            state.fields[keyPath: path] = "x"
            #expect(state.closeDecision == .askToDiscard)
        }
    }

    @Test("after opening GitHub the window closes without asking, until the next edit")
    func openedThenEdited() {
        var state = ReportDraftState()
        state.fields.keys = "tieengs"
        state.markOpenedOnGitHub()
        #expect(state.isOpenedOnGitHub)
        #expect(state.closeDecision == .close)
        // Setting a field to the value it has is no edit.
        state.fields.keys = "tieengs"
        #expect(state.closeDecision == .close)
        state.fields.keys = "tieengs Vieetj"
        #expect(!state.isOpenedOnGitHub)
        #expect(state.closeDecision == .askToDiscard)
        state.markOpenedOnGitHub()
        state.fields.kind = .other
        #expect(!state.isOpenedOnGitHub)
        #expect(state.closeDecision == .askToDiscard)
    }
}
