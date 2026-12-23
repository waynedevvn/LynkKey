import Foundation
import Testing

@testable import LynkKeyInputMethodCore

/// The D20 read after ⌫ (see `BackspaceThenMarkTests`) with a late answer
/// (`CursorTracker.prove`, D11 "App trả lời chậm").
@Suite("In-place mode: D20 after ⌫ with a late answer")
struct LateBackspaceMarkTests {
    /// Chrome, busy page, 10 ms between keys (`docs/internal/Compatibility.md` 5.2): the D20
    /// read at "j" answered 6 and 7 edits late in Chromium's cache form, the page's caret plus
    /// the space, the latest unit typed at the caret. It is proved back to the last answer
    /// on time (`LatenessBudget.editsSinceOnTimeAnswer`).
    @Test(
        "busy page, keys in a burst: a D20 read after ⌫ in Chromium's cache form, 6 or 7 edits late, is proved — Hoc ⌫j → Học",
        arguments: [(6, "Chiều nay. "), (7, "Chiều nay ")])
    func farBehindInCacheForm(_ edits: Int, _ answered: String) {
        var s = LateSession()
        s.interval = 0.017
        s.type("Chieeuf nay. Hoc")
        s.interval = 0.055
        s.type(" ")
        s.interval = 0.017
        s.type("⌫")
        s.type("j", answeredFrom: answered)
        let check = s.last.typedWordReadProof
        #expect(check?.proof?.text != nil)
        #expect(check?.proof?.edits == edits)
        #expect(check?.proof?.form == .cache)
        s.type(" tieesng ")
        #expect(s.appText == "Chiều nay. Học tiếng ")
        #expect(s.overCalls == 0)
    }

    @Test(
        "an app that changed the text at the followed caret (double space to a period): the D20 read takes its text as it is"
    )
    func appTextChangedAtFollowedCaret() {
        var s = LateSession()
        s.type("Hoc  ")
        s.appEdit("Hoc. ")
        s.interval = 0.017
        s.type("⌫j")
        #expect(s.appText == "Hoc.j")
        #expect(s.last.typedWordReadProof?.proof?.text == nil)
        #expect(s.overCalls == 0)
    }

    /// "car" kept by a double key (D26), then autocorrected to "cả": the app's text is a
    /// text this composer had three edits ago (form a), which a D20 read must not take for
    /// a late answer however long since the last answer on time (D20 "Từ hệ thống vừa sửa").
    @Test("car autocorrected to cả, ⌫ r: not taken for a late answer, cả + r → car")
    func autocorrectNotTakenForLate() {
        var s = LateSession()
        s.type("Chieeuf nay carr ")
        s.appEdit("Chiều nay cả ")
        s.type("⌫r")
        #expect(s.appText == "Chiều nay car")
        #expect(
            (s.last.typedWordReadProof?.editsSinceOnTimeAnswer ?? 0)
                > CursorTracker.LatenessBudget.humanPaceEdits)
        #expect(s.last.typedWordReadProof?.proof?.text == nil)
    }

    /// Chrome, busy page, 80 ± 30 ms (`docs/internal/Compatibility.md` 5.2): after ⌘Z ⌘⇧Z no
    /// caret is followed, and at "s" the page answers two keys behind, after " q". Without an
    /// anchor the answer stands and "q" becomes "á" ("áua").
    @Test(
        "busy page, ⌘Z ⌘⇧Z, then a word answered two keys behind: anchored at the space, proved late — quá"
    )
    func lateAfterUndoRedo() {
        var s = LateSession()
        s.type("Hoom nay trowif ddepj")
        s.key(.ignore)
        s.key(.ignore)
        s.type(" qua")
        s.type("s", answeredFrom: "Hôm nay trời đẹp q")
        #expect(s.last.kind == .late)
        s.type(" ")
        #expect(s.appText == "Hôm nay trời đẹp quá ")
        #expect(s.overCalls == 0)
    }

    /// ⌘Z that shortens the text, the space after it answered from before ⌘Z: the anchor is
    /// off by the units ⌘Z removed, and the word after it is read again as on a mismatch.
    @Test(
        "undo that shortens the text, the space answered from before it: the word after it comes out right"
    )
    func spaceAnsweredBeforeUndo() {
        var s = LateSession()
        s.type("Hoom nay ddepj")
        s.key(.ignore)
        s.appEdit("Hôm nay đ")  // the app's undo of the last replacement
        s.type(" ", answeredFrom: "Hôm nay đẹp")
        s.type("quas ")
        #expect(s.appText == "Hôm nay đ quá ")
        #expect(s.overCalls == 0)
    }

    /// ⌘A the input method never sees (Chrome's address bar), then the same word typed again:
    /// the app's text is the retyped word alone, which the edits since the last answer on
    /// time would also explain. Re-read, not taken for late (D11).
    @Test("text replaced unseen, the word typed again, ⌫ j: the app's answer stands — học")
    func retypedAfterUnseenSelectAll() {
        var s = LateSession()
        s.type("Toi hoc ")
        s.appEdit("")
        s.type("hoc ⌫j")
        #expect(s.appText == "học")
        #expect(s.last.typedWordReadProof?.proof?.text == nil)
        #expect(s.overCalls == 0)
    }
}
