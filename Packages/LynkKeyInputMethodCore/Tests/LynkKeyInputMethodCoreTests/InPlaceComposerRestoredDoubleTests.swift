import Foundation
import LynkKeyShared
import Testing

@testable import LynkKeyInputMethodCore

/// D20 "Từ D4 vừa khôi phục sau gõ đúp": a word end that drops a double key's baseline
/// (D4 "Mốc khôi phục") restores the keys; ⌫ back into the word follows the composition
/// shown before the restore, and once ⌫ deleted the double key's letter and no more,
/// the next key applies to that composition.
@Suite("InPlaceComposer: D20, a word D4 just restored after a double key")
struct InPlaceComposerRestoredDoubleTests {
    @Test(
        "⌫ to the double key's letter, then keys apply to the composition",
        arguments: [
            ("nhaamff ⌫⌫f ", "nhầm "),
            ("tieessn ⌫⌫⌫ns ", "tiến "),
            ("truwowssc ⌫⌫⌫cs ", "trước "),
            ("nhaamff,⌫⌫f,", "nhầm,"),
            ("nhaamff⏎⌫⌫f ", "nhầm "),
        ])
    func appliesToComposition(_ keys: String, _ expected: String) {
        var s = InPlaceSession()
        s.type(keys)
        #expect(s.doc.text == expected)
        #expect(s.overCalls == 0)
    }

    @Test(
        "English words: the restore stays, and a ⌫ that has not reached the double key's letter changes nothing",
        arguments: [
            ("monsoon ", "monsoon "),
            ("monsoom ⌫⌫n ", "monsoon "),
            ("monsoon ⌫,", "monsoon,"),
            ("worry ⌫.", "worry."),
        ])
    func englishWords(_ keys: String, _ expected: String) {
        var s = InPlaceSession()
        s.type(keys)
        #expect(s.doc.text == expected)
        #expect(s.overCalls == 0)
    }

    /// D4 "Mốc khôi phục": the composition taken over at the D20 read restores from the
    /// text the app showed then, plus the keys typed after, never from its own baselines.
    @Test(
        "⌫ to or past the double key's letter, then the letters again",
        arguments: [
            ("worry ⌫⌫⌫ry ", "worry "),
            ("express ⌫⌫⌫ss ", "express "),
            ("Kansas ⌫⌫⌫as ", "Kansas "),
            ("Kansas ⌫⌫⌫sas ", "Kanssas "),  // "Kans" + s a s, as in any editor
            ("worry ⌫⌫⌫rr ", "worrr "),  // "wor" + r r: the double's "ưor" keeps a mark
            ("monsoon ⌫⌫⌫⌫on ", "monson "),  // ⌫ went past the double key's letter
        ])
    func restoresFromTextReadAtRelease(_ keys: String, _ expected: String) {
        var s = InPlaceSession()
        s.type(keys)
        #expect(s.doc.text == expected)
        #expect(s.overCalls == 0)
    }

    /// Accepted consequence of D20: the keys are those of fixing a mistaken double key.
    @Test("express␣⌫⌫s␣ → ếp␣")
    func englishRetypingTheDoubleKeysLetter() {
        var s = InPlaceSession()
        s.type("express ⌫⌫s ")
        #expect(s.doc.text == "ếp ")
    }

    @Test("the key replaces the restored word in one insertText after the D20 read (N3)")
    func oneReplacement() {
        var s = InPlaceSession()
        s.type("nhaamff ⌫⌫")
        #expect(s.doc.text == "nhaamf")
        let before = s.doc.calls.count
        s.type("f")
        #expect(s.doc.text == "nhầm")
        let made = s.calls(since: before)
        #expect(made.filter { if case .insert = $0 { true } else { false } }.count == 1)
        #expect(made.filter { if case .read = $0 { true } else { false } }.count == 1)
        #expect(s.overCalls == 0)
    }

    @Test("a click, an arrow or a shortcut between ⌫ and the key forgets the composition")
    func eventsForget() {
        do {
            var s = InPlaceSession()
            s.type("nhaamff ⌫⌫")
            s.click()
            s.type("f ")
            #expect(s.doc.text == "nhaamff ")
        }
        do {
            var s = InPlaceSession()
            s.type("nhaamff ⌫⌫←f ")
            #expect(s.doc.text == "nhaamff ")
        }
        do {
            var s = InPlaceSession()
            s.type("nhaamff ⌫⌫")
            s.key(.move)
            s.type("f ")
            #expect(s.doc.text == "nhaamff ")
        }
    }

    @Test("the next word end forgets it")
    func wordEndForgets() {
        var s = InPlaceSession()
        s.type("nhaamff ab ⌫⌫⌫⌫⌫f ")
        #expect(s.doc.text == "nhaamff ")
    }

    @Test("a key typed before ⌫ reaches the double key's letter forgets it")
    func keyBeforeReleaseForgets() {
        var s = InPlaceSession()
        s.type("tieessn ⌫⌫x⌫⌫ns ")
        #expect(s.doc.text == "tieesns ")
    }

    @Test("off with Thêm dấu cho từ đã gõ (D20) off")
    func offWithoutAddMarks() {
        var settings = LynkKeySettings.defaults
        settings.addMarksToTypedWords = false
        var s = InPlaceSession(settings: settings)
        s.type("nhaamff ⌫⌫f ")
        #expect(s.doc.text == "nhaamff ")
    }

    /// "oroo" left "oỏ": ⌫ over "ỏ" also took the tone of r, so "o" + o would give "ô" and
    /// lose "r". The key goes on as typing the word's keys again (D20 "Gõ lại chữ vừa xoá").
    @Test(
        "a composition that lost an earlier key's mark with the double key's letter is not applied")
    func lostMarkNotApplied() {
        var s = InPlaceSession()
        s.type("oroonoko ⌫⌫⌫⌫⌫⌫o")
        #expect(s.doc.text == "oỏ")
    }

    @Test("a word D4 restores without dropping a double key's baseline is not remembered")
    func onlyDroppedDoubles() {
        var s = InPlaceSession()
        s.type("windows ⌫⌫s ")
        #expect(s.doc.text == "windows ")
    }
}
