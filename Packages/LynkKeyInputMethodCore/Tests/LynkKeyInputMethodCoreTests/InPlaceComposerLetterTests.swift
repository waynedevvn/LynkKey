import Foundation
import LynkKeyShared
import Testing

@testable import LynkKeyInputMethodCore

/// D20, "Chữ cái gõ sát chữ có sẵn": the first plain letter after a
/// reset also reads the word before the cursor, and joins it only while the word with
/// that letter is still a valid prefix (D30); otherwise the letter starts a new word.
/// `⟦x⟧` in the names is the text before the cursor after a click.
@Suite("InPlaceComposer: plain letter next to existing text (D20)")
struct InPlaceComposerLetterTests {
    private static func telex(_ text: String) -> InPlaceSession { InPlaceSession(text) }

    @Test(
        "joins when the word stays a valid prefix",
        arguments: [
            ("q", "uer ", "quẻ "),
            ("q", "uas ", "quá "),
            ("g", "ias ", "giá "),
            ("ngh", "ieengx ", "nghiễng "),
            ("tiê", "ngs ", "tiếng "),
            ("ba", "nj ", "bạn "),
            ("Ng", "uyeenx ", "Nguyễn "),
        ])
    func joins(_ before: String, _ keys: String, _ expected: String) {
        var s = Self.telex(before)
        s.type(keys)
        #expect(s.doc.text == expected)
        #expect(s.reads == 1)
        #expect(s.kinds.first == .seedPass || s.kinds.first == .seed)
        #expect(s.overCalls == 0)
    }

    @Test(
        "starts a new word when the joined word is not a valid prefix",
        arguments: [
            ("tôi", "laf ", "tôilà "),
            ("sắc", "mauf ", "sắcmàu "),
            ("Xin chào", "banj ", "Xin chàobạn "),
        ])
    func newWord(_ before: String, _ keys: String, _ expected: String) {
        var s = Self.telex(before)
        s.type(keys)
        #expect(s.doc.text == expected)
        #expect(s.reads == 1)
        #expect(s.kinds.first == .seedNone)
        #expect(s.overCalls == 0)
    }

    @Test("a letter that does not join makes nothing beyond the read but typing it at the caret")
    func rejectedLetterCalls() {
        var s = Self.telex("tôi")
        s.type("l")
        #expect(
            s.doc.calls == [
                .selectedRange, .read(NSRange(location: 0, length: 3)), .insert("l", nil),
            ])
        #expect(s.consumed == [true])
        #expect(s.doc.text == "tôil")
        // The new word is tracked from the letter alone: the next mark key does not read.
        s.type("af")
        #expect(s.doc.text == "tôilà")
        #expect(s.reads == 1)
    }

    @Test("VNI: ⟦q⟧ue3 → quẻ")
    func vni() {
        var settings = LynkKeySettings.defaults
        settings.typingMethod = .vni
        var s = InPlaceSession("q", settings: settings)
        s.type("ue3 ")
        #expect(s.doc.text == "quẻ ")
        #expect(s.reads == 1)
    }

    @Test("after ⌫ over a Space: ba␣⌫nj → bạn, ddi␣⌫hocj → đihọc")
    func afterBackspace() {
        var s = InPlaceSession()
        s.type("ba ⌫nj ")
        #expect(s.doc.text == "bạn ")
        var t = InPlaceSession()
        t.type("ddi ⌫hocj ")
        #expect(t.doc.text == "đihọc ")
        #expect(s.overCalls == 0 && t.overCalls == 0)
    }

    @Test(
        "known limit (D20): a new word glued to a Vietnamese word joins while a prefix is valid",
        arguments: [
            ("#hà", "nooij ", "#hànooij "),
            ("ba", "nawm ", "banawm "),
            ("HÀ", "NOOIJ ", "HÀNOOIJ "),
        ])
    func knownLimit(_ before: String, _ keys: String, _ expected: String) {
        var s = Self.telex(before)
        s.type(keys)
        #expect(s.doc.text == expected)
        #expect(s.kinds.first == .seedPass || s.kinds.first == .seed)
        // One D20 read, and at most one D11 check once the joined word stops being a prefix.
        #expect(s.reads <= 2)
        #expect(s.overCalls == 0)
    }

    @Test("a mark asked for stays after Space, and the word takes its tone later (D4, D20)")
    func toneForgotten() {
        for (keys, text) in [
            ("vuwn aj ", "vưn ạ "), ("vieet ⌫j ", "việt "), ("dduwowc ⌫j ", "được "),
        ] {
            var s = InPlaceSession()
            s.type(keys)
            #expect(s.doc.text == text)
        }
    }

    @Test("duow␣⌫c gives dươc, kept at the word end without its tone (D4)")
    func duowc() {
        var s = InPlaceSession()
        s.type("duow ⌫c")
        #expect(s.doc.text == "dươc")
        s.type(" ")
        #expect(s.doc.text == "dươc ")
    }

    @Test("a sentence with no reset reads at most once, at the first key")
    func sentence() {
        var s = InPlaceSession("Xin chào ")
        s.type("tooi laf sinh vieen ")
        #expect(s.doc.text == "Xin chào tôi là sinh viên ")
        #expect(s.reads == 1)
        #expect(s.doc.calls.first == .selectedRange)
        var empty = InPlaceSession()
        empty.type("tooi laf sinh vieen ")
        #expect(empty.reads == 0)  // start of the document: selectedRange only
        #expect(empty.doc.text == "tôi là sinh viên ")
    }

    @Test("reads at the first letter after an arrow, once, not mid-word")
    func readsAfterReset() {
        var s = InPlaceSession()
        s.type("xin")  // start of the document: selectedRange only, no text to read
        #expect(s.reads == 0)
        s.type("←")
        let before = s.doc.calls.count
        s.type("b")  // unknown again: reads "xin", "xinb" is not a prefix
        #expect(s.reads == 1)
        s.type("cn")  // mid-word: no more reads
        #expect(s.reads == 1)
        // selectedRange + read of that key only, then each letter typed at the caret (N3).
        #expect(s.doc.calls.count == before + 2 + 3)
        #expect(s.doc.calls.filter { $0 == .selectedRange }.count == 2)
        #expect(s.doc.text == "xinbcn")
    }

    @Test("no read after a known no-word (Space typed here)")
    func noReadAfterSpace() {
        var s = InPlaceSession()
        s.type("hoc ")
        let before = s.doc.calls.count
        s.type("q")
        #expect(Array(s.doc.calls[before...]) == [.insert("q", nil)])
    }

    @Test("with adding marks off: a letter reads nothing (D20)")
    func off() {
        var settings = LynkKeySettings.defaults
        settings.addMarksToTypedWords = false
        var s = InPlaceSession("q", settings: settings)
        s.type("uer ")
        #expect(s.reads == 0)
        #expect(s.kinds.first == .pass)
        #expect(s.doc.text == "quer ")
    }

    @Test("keys under 50 ms apart: a letter still reads (D20 does not wait)")
    func burstReads() {
        var s = InPlaceSession("q")
        s.interval = 0.01
        s.composer.noteEvent(at: 0.0)
        s.type("uer")
        #expect(s.reads == 1)
        #expect(s.doc.text == "quẻ")
        #expect(s.overCalls == 0)
    }

    /// Cases B33 and C12 of docs/internal/research/EditingTypedText.md, and the sentence of the
    /// real-app check of D20 at 5 and 30 ms.
    @Test(
        "keys 30 ms apart: a mark after ⌫ over Space or after an arrow applies (D20 does not wait)",
        arguments: [
            ("ban ⌫f ", "bàn "), ("tooi←s", "tối"),
            ("Hoc ⌫j tieesng Vieejt cungf ban ⌫j thaajt vui ", "Học tiếng Việt cùng bạn thật vui "),
        ])
    func burstMarkAfterReset(_ keys: String, _ expected: String) {
        var s = InPlaceSession()
        s.interval = 0.03
        s.type(keys)
        #expect(s.doc.text == expected)
        #expect(s.overCalls == 0)
    }

    @Test(
        "Return or Tab, then a word: the read finds no word, nothing is joined",
        arguments: ["\n", "\t"])
    func afterEndWord(_ key: String) {
        var s = InPlaceSession()
        s.doc.endWordText = key
        s.type("ba⏎")
        s.type("nj ")
        #expect(s.doc.text == "ba" + key + "nj ")
        #expect(s.reads == 1)
        #expect(s.kinds[3] == .seedNone)
    }

    @Test("a selection: no seed, the letter goes to the app, which replaces it (N3)")
    func selection() {
        var s = InPlaceSession("q")
        s.doc.selectionLength = 1
        s.type("u")
        #expect(s.doc.calls == [.selectedRange])
        #expect(s.kinds == [.overtype])
        #expect(s.doc.text == "u")
    }

    @Test(
        "no document access → no read; two keys in a row without it, then no read until activation (D18, D20)"
    )
    func noAccess() {
        var s = InPlaceSession("q")
        s.doc.noAccess = true
        s.type("u←e←a")
        #expect(s.reads == 0)
        #expect(s.doc.calls.filter { $0 == .selectedRange }.count == 2)
    }

    @Test("a word that fills the read is not Vietnamese: the letters belong to it (D20 b)")
    func longWord() {
        var s = InPlaceSession("abcdefghijklmnopq")
        s.type("u")
        #expect(s.doc.text == "abcdefghijklmnopqu")
        #expect(s.kinds == [.seedPass])
        s.type("as ")
        #expect(s.doc.text == "abcdefghijklmnopquas ")
        #expect(s.reads == 1)
    }

    @Test("a seeded 7-letter word plus a letter is past the longest syllable (D33): new word")
    func overflow() {
        var s = InPlaceSession("nghiêng")
        s.type("bans ")
        #expect(s.doc.text == "nghiêngbán ")
        #expect(s.kinds.first == .seedNone)
    }

    #if DEBUG
        @Test("trace: trigger, seeded, and whether the seed changes the word shown")
        func trace() {
            // q + u: the key itself looks the same, the next keys show the difference.
            var s = InPlaceSession("q")
            s.type("uer")
            #expect(s.doc.text == "quẻ")
            #expect(s.diffs == [false, false, true])
            #expect(s.traces.first == InPlaceComposer.TypedWordRead(trigger: .letter, seeded: true))
            #expect(s.traces.dropFirst().allSatisfy { $0 == nil })

            // tôi + l: read, not joined: not seeded, no diff.
            var l = InPlaceSession("tôi")
            l.type("la")
            #expect(
                l.traces == [InPlaceComposer.TypedWordRead(trigger: .letter, seeded: false), nil])
            #expect(l.diffs == [nil, nil])

            // hoc + j: the seed is what makes "học" instead of "hocj".
            var h = InPlaceSession("hoc")
            h.type("j")
            #expect(h.doc.text == "học")
            #expect(h.diffs == [true])

            // A read that finds no word is not seeded and has no diff; the next key has no trace.
            var n = InPlaceSession("xin, ")
            n.type("as")
            #expect(
                n.traces == [InPlaceComposer.TypedWordRead(trigger: .mark, seeded: false), nil])
            #expect(n.diffs == [nil, nil])
        }
    #endif
}
