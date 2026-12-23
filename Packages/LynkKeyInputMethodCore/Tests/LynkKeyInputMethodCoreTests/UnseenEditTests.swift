import Foundation
import LynkKeyEngine
import LynkKeyShared
import Testing

@testable import LynkKeyInputMethodCore

/// An app that handles ⌫, ⌃W or ⌃U itself and never gives the key to the input method,
/// like Terminal: the text left matches an older state of Lynk Key's own edits, so the late
/// proof passes and Lynk Key replaces at the caret it follows. This is an accepted consequence
/// of D11 "App trả lời chậm" (`docs/internal/research/UnseenEdits.md` section 1). The test
/// pins Lynk Key's calls only; what the app then shows is not asserted.
@Suite(
    "In-place mode after an edit the app made without the input method (accepted D11 consequence)")
struct UnseenEditTests {
    /// A key with the text before the caret the app answers with (the caret at its end).
    typealias Answered = (key: Character, before: String)

    static let prompt = "~ % "

    /// Keys at 120 ms answered on time, then one key after the unseen edit (one 120 ms slot
    /// later), answered with the text the app holds after that edit.
    @Test(
        "D11 accepted consequence: the key after an unseen edit is proved late and replaces at the followed caret",
        arguments: [
            // ha⌫a: the app holds "h", Lynk Key follows "ha".
            (
                [("h", prompt), ("a", prompt + "h")], ("a", prompt + "h"), "â",
                NSRange(location: 5, length: 1)
            ),
            // chaof a⌃Wa: the app holds "chào ", Lynk Key follows "chào a".
            (
                [
                    ("c", prompt), ("h", prompt + "c"), ("a", prompt + "ch"), ("o", prompt + "cha"),
                    ("f", prompt + "chao"), (" ", prompt + "chào"), ("a", prompt + "chào "),
                ],
                ("a", prompt + "chào "), "â", NSRange(location: 9, length: 1)
            ),
            // ba⌃Ua: the app holds only the prompt, Lynk Key follows "ba".
            (
                [("b", prompt), ("a", prompt + "b")], ("a", prompt), "â",
                NSRange(location: 5, length: 1)
            ),
        ] as [([Answered], Answered, String, NSRange)])
    func keyAfterUnseenEdit(
        _ seen: [Answered], _ afterEdit: Answered, _ text: String, _ range: NSRange
    ) {
        var engine = VietEngine(options: LynkKeySettings.defaults.engineOptions)
        var composer = InPlaceComposer()
        let client = ScriptedClient()
        var now: TimeInterval = 0
        func press(_ answered: Answered, gap: TimeInterval) -> InPlaceComposer.Outcome {
            now += gap
            client.answer = (answered.before.utf16.count, answered.before)
            return composer.handle(
                .character(answered.key.unicodeScalars.first!), time: now,
                engine: &engine, client: client)
        }
        for answered in seen { _ = press(answered, gap: 0.12) }
        let insertsBefore = client.inserts.count

        let outcome = press(afterEdit, gap: 0.24)

        #expect(outcome.kind == .late)
        let made = client.inserts[insertsBefore...]
        #expect(made.count == 1)
        #expect(made.first?.text == text)
        #expect(made.first?.range == range)
    }
}
