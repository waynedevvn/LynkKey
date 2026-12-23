import Foundation
import Testing

@testable import LynkKeyInputMethodCore

/// D11 "Từ đã hết hợp lệ" after D20 started a word right after other letters: the text before
/// the caret ends with the engine's word, so the check keeps it and D4 restores it as typed.
@Suite("InPlaceComposer: the locked-word check keeps a word D20 started after other letters (D11)")
struct LockedWordCheckTests {
    @Test(
        "⌫ back into a word D4 left as typed, then other letters: the new word restores alone",
        arguments: [
            ("africa ⌫⌫⌫⌫⌫⌫erica ", "aerica "),
            ("interest ⌫⌫⌫⌫⌫⌫⌫eerest ", "ineerest "),
            ("address ⌫⌫⌫⌫⌫⌫⌫e⌫ddress ", "address "),
        ], [0.01, 0.08])
    func newWordAfterLetters(_ typed: (keys: String, text: String), interval: TimeInterval) {
        var s = InPlaceSession()
        s.interval = interval
        s.type(typed.keys)
        #expect(s.doc.text == typed.text)
        #expect(!s.kinds.contains(.resync) && !s.kinds.contains(.resyncPass))
        #expect(s.overCalls == 0)
    }
}
