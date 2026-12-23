import Foundation
import Testing

@testable import LynkKeyInputMethodCore

/// Blink applies a replacement by selecting its range, inserting, then restoring the caret,
/// and reports the selection after each step (`InputMethodController::ReplaceTextAndKeepSelection`,
/// `docs/internal/research/MonacoInput.md` 6.7). An answer between the first two steps is the
/// range sent, still selected, over the text from before that edit.
@Suite("An answer that is the range of a replacement sent, still selected")
struct SelectedReplacementTests {
    /// Cursor at 5 ms: "truơ", c makes "trươc" over 2,2, and s is answered with 2,2 still
    /// selected over "truơ" (seen once, `docs/internal/research/MonacoInput.md` 6.7).
    @Test("held text: the key replaces at the followed caret, as for a late answer")
    func heldText() {
        var s = HeldTextComposerTests.Session.detected()
        s.type(" truow", answers: [5: (4, "truo")])
        s.type("c", answers: [0: (4, "truơ")])
        #expect(s.sent == "ươc 2,2")
        s.client.selected = 2
        s.type("s", answers: [0: (2, "truơ")])
        #expect(s.last.kind == .late)
        #expect(s.last.answeredMidReplacement)
        #expect(s.sent == "ớc 3,2")
        #expect(s.last.held.answer == .before && s.last.held.lacking == 1)
        #expect(s.overCalls == 0)
    }

    @Test("document coordinates: the same answer is the caret before that replacement")
    func document() {
        var s = HeldTextComposerTests.Session()
        s.type("truow", answers: [0: (0, ""), 4: (4, "truo")])
        s.type("c", answers: [0: (4, "truơ")])
        #expect(s.sent == "ươc 2,2")
        s.client.selected = 2
        s.type("s", answers: [0: (2, "truơ")])
        #expect(s.last.kind == .late)
        #expect(s.sent == "ớc 3,2")
        #expect(s.overCalls == 0)
    }
}
