import Foundation
import LynkKeyEngine
import Testing

@testable import LynkKeyInputMethodCore

/// D11 "Bản sao phím bổ trợ": the characters typed after a ⌘ shortcut key, held until the app ran it
/// (`ModifierCopies`), then typed in one insertion at the caret (`InPlaceComposer.typeHeld`).
@Suite("InPlaceComposer: characters held until the app runs a ⌘ shortcut (D11)")
struct HeldKeysTests {
    private static let sentence = "Hoom nay trowif ddepj"

    private static func typeHeld(_ keys: String, in s: inout InPlaceSession)
        -> InPlaceComposer.Outcome
    {
        let before = s.doc.calls.count
        let outcome = s.composer.typeHeld(
            Array(keys.unicodeScalars), engine: &s.engine, client: s.doc)
        #expect(s.doc.calls[before...].filter { $0 != .selectedRange }.count <= 1)
        return outcome
    }

    @Test("⌘A, two letters held, then the rest of the sentence", arguments: [0.01, 0.08, 0.2])
    func selectAll(interval: TimeInterval) {
        var s = InPlaceSession()
        s.interval = interval
        s.type(Self.sentence)
        s.key(.ignore)
        s.doc.selectionLength = (s.doc.text as NSString).length
        let outcome = Self.typeHeld("Ch", in: &s)
        #expect(outcome.kind == .heldTyped)
        #expect(outcome.consumed)
        s.type("ucs muwngf ")
        #expect(s.doc.text == "Chúc mừng ")
        #expect(s.overCalls == 0)
    }

    @Test("⌘A, a whole marked word held, then the next word")
    func heldWordWithMark() {
        var s = InPlaceSession()
        s.type(Self.sentence)
        s.key(.ignore)
        s.doc.selectionLength = (s.doc.text as NSString).length
        _ = Self.typeHeld("Chucs muw", in: &s)
        #expect(s.doc.text == "Chúc mư")
        s.type("ngf ")
        #expect(s.doc.text == "Chúc mừng ")
        #expect(s.overCalls == 0)
    }

    @Test("⌘Z and ⌘⇧Z, then a space and a word held: the word goes after the redone text")
    func undoRedo() {
        var s = InPlaceSession()
        s.interval = 0.01
        s.type(Self.sentence)
        s.key(.ignore)
        s.key(.ignore)
        _ = Self.typeHeld(" quas", in: &s)
        s.type(" ")
        #expect(s.doc.text == "Hôm nay trời đẹp quá ")
        #expect(s.overCalls == 0)
    }

    /// The two sides of skipping the D20 read for held keys (D11 "Bản sao phím bổ trợ"): the app
    /// still answers with its state before the shortcut.
    @Test(
        "⌘A on a page that has not applied it yet: a held word starting with a tone letter stays a new word"
    )
    func heldToneLetterStartsWord() {
        var s = InPlaceSession()
        s.type(Self.sentence)
        s.key(.ignore)
        _ = Self.typeHeld("sao ", in: &s)
        #expect(s.doc.text == "Hôm nay trời đẹpsao ")
    }

    @Test("⌘S then a held tone key for the word before the caret: the key is a letter")
    func heldToneKeyAfterShortcutThatSelectsNothing() {
        var s = InPlaceSession()
        s.type("toi")
        s.key(.ignore)
        _ = Self.typeHeld("s ", in: &s)
        #expect(s.doc.text == "tois ")
    }

    /// However many of the first keys after ⌘A were held, the text is what the keys give typed
    /// alone, at every pace, with no extra call.
    @Test("sweep: holding any number of the first keys after ⌘A changes nothing")
    func sweep() {
        let befores = ["hu", "Banj thaatj gioi", "Hoom nay trowif ddepj", "nguoiw", "xin chaof"]
        let afters = [
            "Chucs muwngf ", "ongs ", "aj ", "ddi ", "uwowngf ", "chaof banj ", "s ", "express ",
        ]
        for after in afters {
            var alone = InPlaceSession()
            alone.type(after)
            let keys = Array(after.unicodeScalars)
            for before in befores {
                for held in 1...keys.count {
                    for interval in [0.01, 0.08, 0.2] {
                        var s = InPlaceSession()
                        s.interval = interval
                        s.type(before)
                        s.key(.ignore)
                        s.doc.selectionLength = (s.doc.text as NSString).length
                        _ = Self.typeHeld(
                            String(String.UnicodeScalarView(keys.prefix(held))), in: &s)
                        s.type(String(String.UnicodeScalarView(keys.dropFirst(held))))
                        let label = "\(before) ⌘A [\(held)] \(after) at \(interval)"
                        #expect(s.doc.text == alone.doc.text, "\(label)")
                        #expect(s.overCalls == 0, "\(label)")
                    }
                }
            }
        }
    }

    @Test("nothing held: no call")
    func nothingHeld() {
        var s = InPlaceSession()
        s.type(Self.sentence)
        s.key(.ignore)
        let before = s.doc.calls.count
        let outcome = Self.typeHeld("", in: &s)
        #expect(s.doc.calls.count == before)
        #expect(!outcome.consumed)
    }
}
