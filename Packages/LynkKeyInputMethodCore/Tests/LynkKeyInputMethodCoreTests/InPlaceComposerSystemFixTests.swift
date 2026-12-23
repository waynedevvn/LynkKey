import Foundation
import LynkKeyShared
import Testing

@testable import LynkKeyInputMethodCore

extension InPlaceSession {
    /// A mouse click, as `LynkKeyInputController` reports it: reset (D4), then the event time.
    mutating func click() {
        doc.now += interval
        composer.reset(engine: &engine)
        composer.noteEvent(at: doc.now)
    }

    /// The calls the last key made.
    func calls(since count: Int) -> [FakeDocument.Call] { Array(doc.calls[count...]) }
}

/// D20 "Từ hệ thống vừa sửa": macOS autocorrect changes the word Lynk Key just produced right
/// after the word-ending character (D4 "Giới hạn đã biết"); ⌫ and a mark key then keep the
/// text when it already is what the key makes of Lynk Key's word. The fake document changes
/// the word after the Space (`FakeDocument.autocorrect`).
@Suite("InPlaceComposer: D20, a word the system just changed")
struct InPlaceComposerSystemFixTests {
    private static func session(
        _ text: String = "", _ edit: (inout LynkKeySettings) -> Void = { _ in }
    )
        -> InPlaceSession
    {
        var settings = LynkKeySettings.defaults
        edit(&settings)
        return InPlaceSession(text, settings: settings)
    }

    @Test(
        "the system's word is kept when it is what the key makes of Lynk Key's word",
        arguments: [
            ("Tôi ", "hoc ", "học", "j", "Tôi học"),  // 1
            ("", "chep ", "chép", "s", "chép"),  // 2
            ("", "hoc ", "Học", "j", "Học"),  // 3: ignoring case
            ("", "cat ", "cát", "s", "cát"),  // 9
        ])
    func kept(
        _ start: String, _ keys: String, _ corrected: String, _ key: String, _ expected: String
    ) {
        var s = Self.session(start)
        s.type(keys)
        s.doc.autocorrect(to: corrected)
        s.type("⌫")
        let before = s.doc.calls.count
        s.type(key)
        #expect(s.doc.text == expected)
        #expect(s.kinds.last == .seedKept)
        #expect(s.consumed.last == true)
        // N3: the D20 read only; nothing sent.
        #expect(
            s.calls(since: before) == [
                .selectedRange,
                .read(
                    NSRange(
                        location: s.doc.cursor - min(s.doc.cursor, 16),
                        length: min(s.doc.cursor, 16))),
            ])
        #expect(s.overCalls == 0)
    }

    @Test("1: the sentence of D20 — Tôi hoc␣⌫j bài → Tôi học bài")
    func sentence() {
        var s = Self.session()
        s.type("Tooi hoc ")
        s.doc.autocorrect(to: "học")
        s.type("⌫j bai ")
        #expect(s.doc.text == "Tôi học bai ")
        s.type("⌫f ")
        #expect(s.doc.text == "Tôi học bài ")
        #expect(s.overCalls == 0)
    }

    @Test("⌫ over the kept word, then a new word — Tôi học ⌫⌫ oaf → Tôi hoà")
    func backspaceAfterKept() {
        var s = Self.session()
        s.type("Tooi hoc ")
        s.doc.autocorrect(to: "học")
        s.type("⌫j⌫⌫")
        #expect(s.doc.text == "Tôi h")
        s.type("oaf ")
        #expect(s.doc.text == "Tôi hoà ")
    }

    @Test(
        "⌫ in a kept word the app shows decomposed: the word is forgotten, the next mark key reads it again (D18, D20)"
    )
    func backspaceInDecomposedKeptWord() {
        var s = Self.session()
        s.type("hoc ")
        s.doc.autocorrect(to: "ho\u{0323}c")
        s.type("⌫j")
        #expect(s.kinds.last == .seedKept)
        s.type("⌫")
        #expect(s.consumed.last == false)
        #expect(!s.engine.isComposing)
        // An engine that went on from "họ" precomposed would replace one unit, the dot: "hoó".
        s.type("s")
        #expect(s.kinds.last == .seed)
        #expect(s.doc.text == "hó")
        #expect(s.overCalls == 0)
    }

    @Test("4: another key than the system's is D20 as usual — học ⌫s → hóc")
    func otherKey() {
        var s = Self.session()
        s.type("hoc ")
        s.doc.autocorrect(to: "học")
        s.type("⌫s")
        #expect(s.doc.text == "hóc")
        #expect(s.kinds.last == .seed)
    }

    @Test("5: the user typed the tone, the app changed nothing — học ⌫j → hocj (D26)")
    func ownToneUndone() {
        var s = Self.session()
        s.type("hocj ⌫j")
        #expect(s.doc.text == "hocj")
        #expect(s.kinds.last == .seed)
    }

    @Test("6: a word un-toned by a double key is not kept — carr → car, system cả, ⌫r → car")
    func doubleKeyWord() {
        var s = Self.session()
        s.type("carr ")
        #expect(s.doc.text == "car ")
        #expect(s.composer.produced == nil)
        s.doc.autocorrect(to: "cả")
        s.type("⌫r")
        #expect(s.doc.text == "car")
        #expect(s.kinds.last == .seed)
    }

    @Test(
        "6: ⌫ that deletes the double key's letter ends the exclusion — carr⌫r → cả is remembered")
    func doubleKeyLetterDeleted() {
        var s = Self.session()
        s.type("carr⌫r ")
        #expect(s.doc.text == "cả ")
        #expect(
            s.composer.produced == InPlaceComposer.ProducedWord(word: Array("cả".unicodeScalars)))
        var t = Self.session()
        t.type("carrs⌫ ")  // "car": the double key's letter is still shown
        #expect(t.doc.text == "car ")
        #expect(t.composer.produced == nil)
    }

    @Test("6: the exclusion decides when the un-toned word is still Vietnamese — xooong → xoong")
    func doubleKeyVietnameseWord() {
        // "xooo" undoes the circumflex (D26: "ooo" → "oo"); "xoong" is a valid syllable,
        // so only the exclusion keeps D20 "Từ hệ thống vừa sửa" from applying.
        var s = Self.session()
        s.type("xooong ")
        #expect(s.doc.text == "xoong ")
        #expect(s.composer.produced == nil)
        s.doc.autocorrect(to: "xoòng")
        s.type("⌫f")
        #expect(s.kinds.last == .seed)
        #expect(s.doc.text != "xoòng")
        // Control: without the exclusion the comparison would hold.
        #expect(
            InPlaceComposer.isSystemFix(
                Array("xoòng".unicodeScalars), of: Array("xoong".unicodeScalars),
                key: "f", options: LynkKeySettings.defaults.engineOptions))
    }

    @Test("a word D4 restored is not remembered — hocf␣ → hocf")
    func restoredWord() {
        var s = Self.session()
        s.type("hocf ")
        #expect(s.doc.text == "hocf ")
        #expect(s.composer.produced == nil)
    }

    @Test("a consonant shortcut (D21) is not a restore — fai␣ → phai, system phải, ⌫r → phải")
    func consonantShortcutWord() {
        var s = Self.session { $0.advanced = .consonantShortcuts }
        s.type("fai ")
        #expect(s.doc.text == "phai ")
        #expect(s.composer.produced?.word == Array("phai".unicodeScalars))
        s.doc.autocorrect(to: "phải")
        s.type("⌫r")
        #expect(s.doc.text == "phải")
        #expect(s.kinds.last == .seedKept)
    }

    @Test("7: the system only capitalised the word — Hoc ⌫j → Học")
    func capitalisedOnly() {
        var s = Self.session()
        s.type("hoc ")
        s.doc.autocorrect(to: "Hoc")
        s.type("⌫j")
        #expect(s.doc.text == "Học")
        #expect(s.kinds.last == .seed)
    }

    @Test(
        "8: a click or an arrow before ⌫ forgets the word — hocj as today",
        arguments: [true, false])
    func forgottenAfterReset(_ click: Bool) {
        var s = Self.session()
        s.type("hoc ")
        s.doc.autocorrect(to: "học")
        if click { s.click() } else { s.type("←") }
        #expect(s.composer.produced == nil)
        s.type("⌫j")
        #expect(s.doc.text == "hocj")
    }

    @Test("a second ⌫, or any other key, forgets the word")
    func forgottenAfterOtherKeys() {
        var s = Self.session()
        s.type("hoc ")
        #expect(s.composer.produced == ProducedWordTests.word("hoc"))
        s.type("⌫")
        #expect(s.composer.produced?.backspaced == true)
        s.type("⌫")
        #expect(s.composer.produced == nil)

        var t = Self.session()
        t.type("hoc ")
        t.doc.autocorrect(to: "học")
        t.type(" ⌫⌫j")  // a second Space in between: the word is no longer the last key's
        #expect(t.doc.text == "hocj")
    }

    @Test("the kept word goes on as the word shown: học, j → hocj (D26), s → hóc")
    func keysAfterKeeping() {
        var s = Self.session()
        s.type("hoc ")
        s.doc.autocorrect(to: "học")
        s.type("⌫jj")
        #expect(s.doc.text == "hocj")
        var t = Self.session()
        t.type("hoc ")
        t.doc.autocorrect(to: "học")
        t.type("⌫js ")
        #expect(t.doc.text == "hóc ")
        #expect(t.overCalls == 0)
    }

    @Test("10: no autocorrect, D20 after ⌫ — hoc␣⌫j → học")
    func noAutocorrect() {
        var s = Self.session()
        s.type("hoc ⌫j")
        #expect(s.doc.text == "học")
        #expect(s.kinds.last == .seed)
    }

    @Test("with adding marks off: nothing read, the key goes on as typed (D20)")
    func addMarksOff() {
        var s = Self.session { $0.addMarksToTypedWords = false }
        s.type("hoc ")
        s.doc.autocorrect(to: "học")
        s.type("⌫j")
        #expect(s.doc.text == "họcj")
        #expect(s.reads == 0)
    }
}
