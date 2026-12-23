import Foundation
import LynkKeyShared
import Testing

@testable import LynkKeyInputMethodCore

/// D20 "Gõ lại chữ vừa xoá": ⌫ back into a word D4 left as typed, then the first letter ⌫
/// deleted typed again, goes on as if every key of the word were typed again.
@Suite("InPlaceComposer: D20, the letters ⌫ deleted from a word D4 left as typed, typed again")
struct InPlaceComposerRetypedWordTests {
    @Test(
        "the word comes out as typing its keys again",
        arguments: [
            ("their ⌫⌫⌫ir ", "their "),
            ("their ⌫⌫⌫irs ", "theirs "),
            ("their,⌫⌫⌫ir,", "their,"),
            ("their⏎⌫⌫⌫ir ", "their "),
            ("goossens ⌫⌫⌫⌫⌫⌫ssens ", "goossens "),
            ("oroonoko ⌫⌫⌫⌫⌫⌫onoko ", "oroonoko "),
            ("interest ⌫⌫⌫⌫⌫⌫⌫terest ", "interest "),  // past 7 letters (D33)
            ("interest⏎⌫⌫⌫⌫⌫⌫⌫terest ", "interest "),
            ("pressure ⌫⌫⌫⌫⌫⌫⌫⌫ressure ", "pressure "),
            ("ddungsg ⌫⌫⌫s ", "đúng "),  // a stray letter fixed after Space
            ("ddungsg ⌫⌫⌫⌫⌫⌫ungs ", "đúng "),
            // The remembered composition (D20 "Từ D4 vừa khôi phục sau gõ đúp") takes the first
            // key only; the next deleted letter typed again goes back to the word's keys.
            ("defender ⌫⌫⌫er ", "defender "),
            ("defenders ⌫⌫⌫⌫ers ", "defenders "),
            ("beseech ⌫⌫⌫⌫ech ", "beseech "),
            ("caracas ⌫⌫⌫as ", "caracas "),
            ("karajan ⌫⌫⌫an ", "karajan "),
            ("defender ⌫⌫⌫e⌫er ", "defender "),  // ⌫ over what the composition showed
        ])
    func retyped(_ keys: String, _ expected: String) {
        var s = InPlaceSession()
        s.type(keys)
        #expect(s.doc.text == expected)
        #expect(s.overCalls == 0)
    }

    @Test(
        "another letter, or an upper-case key after a lower-case letter (exception (a)), follows D20 as usual",
        arguments: [
            ("hocf ⌫⌫j ", "học "),
            ("xinChaof ⌫⌫⌫⌫⌫⌫Chaof ", "xinChào "),
            ("hoff ⌫⌫f ", "hò "),  // fixing a mistaken double key (D26)
            ("carr ⌫⌫r ", "cả "),
            ("nhaamff ⌫⌫f ", "nhầm "),
            ("their ⌫⌫⌫e ", "thê "),
            ("defender ⌫⌫⌫en ", "defenden "),  // the second key is not the next deleted letter
            // A key the remembered composition took, taken back at once with ⌫, leaves the word as
            // if neither was typed.
            ("nhaamff ⌫⌫f⌫f ", "nhầm "),
            ("express ⌫⌫s⌫s ", "ếp "),
            ("worry ⌫⌫⌫r⌫ry ", "worry "),
            ("defender ⌫⌫⌫e⌫e⌫er ", "defender "),
            ("their ⌫⌫⌫i⌫ir ", "their "),
            ("goossens ⌫⌫⌫⌫⌫⌫s⌫ssens ", "goossens "),
            ("oroonoko ⌫⌫⌫⌫⌫⌫o⌫onoko ", "oroonoko "),
            ("ddungsg ⌫⌫⌫s⌫s ", "đúng "),
            ("are ⌫⌫⌫r⌫re ", "are "),  // ⌫ deletes "ả", the word's one character (D32)
            ("africa ⌫⌫⌫⌫⌫r⌫rica ", "africa "),
            ("aff ⌫⌫f⌫f ", "à "),
            // Past D33 too, the key taken back leaves the keys as typed.
            ("interest ⌫⌫⌫⌫⌫⌫⌫t⌫eerest ", "ineerest "),
            ("stress ⌫⌫⌫⌫⌫⌫t⌫Aress ", "sAress "),
        ])
    func notRetyped(_ keys: String, _ expected: String) {
        var s = InPlaceSession()
        s.type(keys)
        #expect(s.doc.text == expected)
        #expect(s.overCalls == 0)
    }

    @Test(
        "a key taken back at once with ⌫ after the first key leaves the word as if neither was typed",
        arguments: [
            ("defender ⌫⌫⌫e⌫a ", "defender ⌫⌫⌫a "),
            ("are ⌫⌫⌫r⌫s ", "are ⌫⌫⌫s "),
            ("carr ⌫⌫r⌫a ", "carr ⌫⌫a "),
            ("ARE ⌫⌫E⌫r ", "ARE ⌫⌫r "),
            ("aff ⌫⌫f⌫e ", "aff ⌫⌫e "),
            ("defender ⌫⌫⌫e⌫ ", "defender ⌫⌫⌫ "),
            ("nhaamff ⌫⌫f⌫j ", "nhaamff ⌫⌫j "),
            ("defender ⌫⌫r⌫a ", "defender ⌫⌫a "),
            ("DEFENDER ⌫⌫R⌫a ", "DEFENDER ⌫⌫a "),
            ("goossens ⌫⌫s⌫1 ", "goossens ⌫⌫1 "),
            ("defender ⌫⌫r⌫a⌫r ", "defender ⌫⌫a⌫r "),
            ("defender ⌫⌫r⌫ab⌫⏎", "defender ⌫⌫ab⌫⏎"),
            ("defender ⌫⌫r⌫r ", "defender "),
            ("defender ⌫⌫r⌫e⌫⏎", "defender ⌫⌫⏎"),
            ("goossens ⌫⌫s⌫sx⌫ ", "goossens ⌫⌫sx⌫ "),
            // Words past D33.
            ("strengths ⌫⌫⌫h⌫hs ", "strengths "),
            ("strengths ⌫⌫⌫h⌫a ", "strengths ⌫⌫⌫a "),
            ("interesting ⌫⌫⌫n⌫⏎", "interesting ⌫⌫⌫⏎"),
            ("interesting ⌫⌫⌫n⌫s⌫ng ", "interesting ⌫⌫⌫s⌫ng "),
            ("international ⌫⌫⌫a⌫al ", "international "),
            ("abcdefghij ⌫⌫⌫⌫h⌫hij ", "abcdefghij "),
            ("abcdefghij ⌫⌫⌫⌫h⌫x⌫hij ", "abcdefghij ⌫⌫⌫⌫x⌫hij "),
            ("abcdefghij ⌫⌫⌫⌫h⌫x⏎", "abcdefghij ⌫⌫⌫⌫x⏎"),
            ("defender ⌫⌫⌫e⌫⏎", "defender ⌫⌫⌫⏎"),
            ("ARE ⌫⌫E⌫⏎", "ARE ⌫⌫⏎"),
            ("are ⌫⌫⌫r⌫⏎", "are ⌫⌫⌫⏎"),
            ("nhaamff ⌫⌫f⌫⏎", "nhaamff ⌫⌫⏎"),
            ("interest ⌫⌫⌫⌫⌫⌫⌫t⌫terest ", "interest "),
        ])
    func takenBack(_ keys: String, _ without: String) {
        var s = InPlaceSession()
        s.type(keys)
        var plain = InPlaceSession()
        plain.type(without)
        #expect(s.doc.text == plain.doc.text)
        #expect(s.overCalls == 0)
    }

    @Test("the key replaces the word in one insertText after the D20 read (N3)")
    func oneReplacement() {
        var s = InPlaceSession()
        s.type("ddungsg ⌫⌫⌫")
        #expect(s.doc.text == "ddung")
        let before = s.doc.calls.count
        s.type("s")
        #expect(s.doc.text == "đúng")
        let made = s.calls(since: before)
        #expect(made.filter { if case .insert = $0 { true } else { false } }.count == 1)
        #expect(made.filter { if case .read = $0 { true } else { false } }.count == 1)
    }

    @Test(
        "the next deleted letter after the remembered composition replaces its word in one insertText, no read (N3)"
    )
    func afterCompositionOneReplacement() {
        var s = InPlaceSession()
        s.type("defender ⌫⌫⌫e")
        #expect(s.doc.text == "đền")
        let before = s.doc.calls.count
        s.type("r")
        var fresh = InPlaceSession()
        fresh.type("defender")
        #expect(s.doc.text == fresh.doc.text)
        let made = s.calls(since: before)
        #expect(made.filter { if case .insert = $0 { true } else { false } }.count == 1)
        #expect(made.filter { if case .read = $0 { true } else { false } }.isEmpty)
    }

    @Test(
        "a mark key after the word went back to its keys does not read again: Lynk Key wrote that word (N3)"
    )
    func afterCompositionNoExtraRead() {
        var s = InPlaceSession()
        s.type("defenders ⌫⌫⌫⌫er")
        let before = s.doc.calls.count
        s.type("s ")
        #expect(s.doc.text == "defenders ")
        #expect(
            s.calls(since: before).filter { if case .read = $0 { true } else { false } }.isEmpty)
    }

    @Test("a click or an arrow between ⌫ and the key forgets the word")
    func eventsForget() {
        do {
            var s = InPlaceSession()
            s.type("ddungsg ⌫⌫⌫")
            s.click()
            s.type("s ")
            #expect(s.doc.text == "ddungs ")
        }
        do {
            var s = InPlaceSession()
            s.type("ddungsg ⌫⌫⌫←s ")
            #expect(s.doc.text == "ddungs ")
        }
    }

    @Test("off with Thêm dấu cho từ đã gõ (D20) off")
    func offWithoutAddMarks() {
        var settings = LynkKeySettings.defaults
        settings.addMarksToTypedWords = false
        var s = InPlaceSession(settings: settings)
        s.type("their ⌫⌫⌫ir ")
        #expect(s.doc.text == "theỉ ")
    }
}
