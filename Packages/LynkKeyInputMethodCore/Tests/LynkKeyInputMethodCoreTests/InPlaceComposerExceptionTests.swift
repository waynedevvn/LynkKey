import Foundation
import LynkKeyShared
import Testing

@testable import LynkKeyInputMethodCore

/// The three exceptions of D20, on the first key after a reset. Every
/// decision uses the text the read already returned: no client call beyond the read (N3).
/// `⟦x⟧` in the names is the text before the cursor after a click.
@Suite("InPlaceComposer: the three exceptions of D20")
struct InPlaceComposerExceptionTests {
    private static func telex(_ text: String, autoRestore: Bool = true) -> InPlaceSession {
        var settings = LynkKeySettings.defaults
        settings.autoRestore = autoRestore
        return InPlaceSession(text, settings: settings)
    }

    /// `insertText` calls with a replacement range (text rewritten, not typed at the caret).
    private static func rewrites(_ s: InPlaceSession) -> Int {
        s.doc.calls.filter { if case .insert(_, let range) = $0 { range != nil } else { false } }
            .count
    }

    // MARK: (a) upper case after lower case

    @Test(
        "(a) an upper-case letter after a lower-case one starts a new word",
        arguments: [
            ("#Hà", "Nooij ", "#HàNội "),
            ("Hà", "Nooij ", "HàNội "),
            ("#Đà", "Nawngx ", "#ĐàNẵng "),
            ("Hà", "Oi ", "HàOi "),  // O only adds a letter: new word "Oi"
        ])
    func upperAfterLower(_ before: String, _ keys: String, _ expected: String) {
        var s = Self.telex(before)
        s.type(keys)
        #expect(s.doc.text == expected)
        #expect(s.kinds.first == .seedNone)
        #expect(s.reads == 1)
        #expect(s.overCalls == 0)
    }

    @Test("(a) not for a mark key that places a tone or transform: ⟦hoc⟧J → học")
    func upperMarkKeyApplies() {
        var s = Self.telex("hoc")
        s.type("J ")
        #expect(s.doc.text == "học ")
        #expect(s.kinds.first == .seed)
        var t = Self.telex("hoc")
        t.type("j ")
        #expect(t.doc.text == "học ")
        #expect(s.overCalls == 0 && t.overCalls == 0)
    }

    @Test("(a) decomposed (NFD) text: the last character, not its mark, is lower case")
    func upperAfterDecomposed() {
        var s = Self.telex("Ha\u{0300}")
        s.type("Nooij ")
        #expect(s.doc.text == "Ha\u{0300}Nội ")
    }

    @Test(
        "(a) upper after upper, lower after upper: still joins",
        arguments: [
            ("VI", "EEJT ", "VIỆT "),
            ("V", "ieejt ", "Việt "),
            ("NG", "UOWIF ", "NGƯỜI "),
        ])
    func sameCaseJoins(_ before: String, _ keys: String, _ expected: String) {
        var s = Self.telex(before)
        s.type(keys)
        #expect(s.doc.text == expected)
        #expect(s.kinds.first == .seed || s.kinds.first == .seedPass)
        #expect(s.overCalls == 0)
    }

    @Test("(a) VNI: ⟦Hà⟧No6i5 → HàNội")
    func upperAfterLowerVNI() {
        var settings = LynkKeySettings.defaults
        settings.typingMethod = .vni
        var s = InPlaceSession("Hà", settings: settings)
        s.type("No6i5 ")
        #expect(s.doc.text == "HàNội ")
        #expect(s.reads == 1)
    }

    // MARK: (b) a foreign word before the cursor

    @Test(
        "(b) a word that is not Vietnamese takes the letters unchanged until it ends",
        arguments: [
            ("foo", "bar ", "foobar "),
            ("keyboard", "bar ", "keyboardbar "),
            ("iPhone", "mowis ", "iPhonemowis "),
            ("hello", "banj ", "hellobanj "),
            ("car", "s ", "cars "),
            ("keyboard", "sas ", "keyboardsas "),
            // (b) wins over (a): camelCase after a foreign word, short or long.
            ("foo", "Bar ", "fooBar "),
            ("keyboard", "Bar ", "keyboardBar "),
            ("abcdefghijklmnopq", "Bar ", "abcdefghijklmnopqBar "),
        ])
    func foreignWord(_ before: String, _ keys: String, _ expected: String) {
        var s = Self.telex(before)
        s.type(keys)
        #expect(s.doc.text == expected)
        #expect(s.kinds.first == .seedPass)
        #expect(Self.rewrites(s) == 0)  // every key typed at the caret as it is (N3)
        #expect(s.reads == 1)  // no D11 re-read of a word just read
        #expect(s.overCalls == 0)
    }

    @Test("(b) also with auto restore off; the next word is Vietnamese again")
    func foreignWordThenVietnamese() {
        var s = Self.telex("foo", autoRestore: false)
        s.type("bar ")
        #expect(s.doc.text == "foobar ")
        var t = Self.telex("keyboard")
        t.type("bar vieetj ")
        #expect(t.doc.text == "keyboardbar việt ")
        var u = Self.telex("foo")
        u.type("bar tooi ")
        #expect(u.doc.text == "foobar tôi ")
    }

    @Test("(b) ⌫ over a long foreign word and its letters ends the pass-through (D33)")
    func foreignWordDeleted() {
        var s = Self.telex("keyboard")
        s.type("b⌫⌫⌫⌫⌫⌫⌫⌫⌫")
        #expect(s.doc.text == "")
        s.type("vieetj ")
        #expect(s.doc.text == "việt ")
    }

    @Test("(b) a word with digits is not taken for a foreign word: the key starts a new word")
    func wordWithDigits() {
        var s = Self.telex("abc12345")
        s.type("vieetj ")
        #expect(s.doc.text == "abc12345việt ")
    }

    // MARK: (c) a mark key that is not applied to a Vietnamese word

    @Test(
        "(c) a mark key that does not apply starts a new word",
        arguments: [
            ("anh", "emx ", "anhẽm "),
            ("anh", "ems ", "anhém "),
            ("tôi", "ddi ", "tôiđi "),
            ("Hà", "ddi ", "Hàđi "),
            ("tôi", "awn ", "tôiăn "),
            ("ba", "ef ", "baè "),
        ])
    func markStartsWord(_ before: String, _ keys: String, _ expected: String) {
        var s = Self.telex(before)
        s.type(keys)
        #expect(s.doc.text == expected)
        #expect(s.kinds.first == .seedNone)
        #expect(s.reads == 1)
        #expect(s.overCalls == 0)
    }

    @Test(
        "(c) unchanged: a double key is applied, and keys that apply or keep a prefix",
        arguments: [
            ("cả", "r", "car"),
            ("ca", "rr ", "car "),
            ("hoc", "f", "hòc"),
            ("hoc", "f ", "hocf "),
            ("viet", "j ", "vietj "),
            ("viet", "ej ", "việt "),
        ])
    func markUnchanged(_ before: String, _ keys: String, _ expected: String) {
        var s = Self.telex(before)
        s.type(keys)
        #expect(s.doc.text == expected)
        #expect(s.overCalls == 0)
    }
}
