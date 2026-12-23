import Foundation
import Testing

@testable import LynkKeyInputMethodCore

/// A double key seen from the text (D26) must leave the word out of `produced`.
@Suite("InPlaceComposer: a double key seen from the text")
struct ProducedWordTests {
    static func word(_ text: String) -> InPlaceComposer.ProducedWord {
        InPlaceComposer.ProducedWord(word: Array(text.unicodeScalars))
    }

    @Test(
        "undoes a mark and types the key",
        arguments: [
            ("cả", "car", "r", true), ("ô", "oo", "o", true), ("đ", "dd", "d", true),
            ("ư", "w", "w", true), ("Cả", "CaR", "R", true),
            ("cá", "cà", "f", false),  // tone change
            ("cá", "ca", "z", false),  // z removes the tone, adds nothing
            ("hóa", "hoán", "n", false),  // the tone moves, no mark removed
            ("ca", "car", "r", false),  // a letter, nothing removed
        ])
    func undidMark(_ before: String, _ after: String, _ key: String, _ expected: Bool) {
        #expect(
            InPlaceComposer.undidMark(
                before: Array(before.unicodeScalars), after: Array(after.unicodeScalars),
                key: key.unicodeScalars.first!) == expected)
    }
}
