import LynkKeyEngine
import Testing

@Suite("1. English–Vietnamese words, double keys, word boundaries")
struct EnglishVietnameseTests {
    /// D4: a valid Vietnamese syllable wins over the English word.
    @Test(arguments: [
        Case("car ", "cả "),
        Case("sex ", "sẽ "),
        Case("has ", "há "),
        Case("as ", "á "),
        Case("test ", "tét "),
        Case("vieetj ", "việt "),
        Case("did ", "đi "),  // D28: d after the vowel still makes đ; "đi" is valid.
        Case("awn ", "ăn "),
    ])
    func vietnameseWins(_ c: Case) { expectTyped(c.keys, c.expected) }

    /// D4 + D26: double the tone key to keep the letters; the restore baseline after a
    /// double key is the text shown.
    @Test(arguments: [
        Case("carr", "car"),
        Case("carr ", "car "),
        Case("carrs", "cars"),
        Case("carrs ", "cars "),
        Case("sexx ", "sex "),
        Case("ass ", "as "),
        Case("hass ", "has "),
        Case("tess", "tes"),
        Case("tesst", "test"),
        Case("tesst ", "test "),
    ])
    func doubleKeepsLetters(_ c: Case) { expectTyped(c.keys, c.expected) }

    /// D26: an English word whose double letter is a tone key loses one letter, since the
    /// restore baseline after a double is the text shown; typing it three times keeps both.
    @Test(arguments: [
        Case("password ", "pasword "), Case("passsword ", "password "),
        Case("coffee ", "cofee "), Case("cofffee ", "coffee "),
        Case("error ", "eror "), Case("errror ", "error "),
        Case("tesst ", "test "),
    ])
    func doubledToneLettersInEnglishWords(_ c: Case) { expectTyped(c.keys, c.expected) }

    /// D4 "Mốc khôi phục": a double key whose text still carries a Vietnamese mark at
    /// restore time did not give the letters back, so the restore starts from the
    /// baseline before it.
    @Test(arguments: [
        Case("monsoon ", "monsoon "),
        Case("worry ", "worry "),
        Case("express ", "express "),
        Case("necessary ", "necessary "),
        Case("ta611 ", "ta611 "),
        Case("ddooofngf ", "ddooofngf "),  // two double baselines ("ooo", then "ff"); no key lost
        Case("ddooocsd ", "ddooocsd "),
        Case("Kansas ", "Kansas "),  // D31 place-name rule: "Kâns" keeps its circumflex
    ])
    func doubleKeyLeavingMarksRestoresEarlierBaseline(_ c: Case) {
        let options = c.keys.contains("6") ? EngineOptions(inputMethod: .vni) : EngineOptions()
        expectTyped(c.keys, c.expected, options)
    }

    /// D4 "Mốc khôi phục": a double key whose text has no mark left keeps its baseline.
    @Test(arguments: [
        Case("tesst ", "test "),
        Case("carrs ", "cars "),
        Case("coffee ", "cofee "),
        Case("password ", "pasword "),
        Case("versus ", "veus "),
        Case("xooongf ", "xoòng "),
        Case("aaa ", "aa "),
        Case("ddd ", "dd "),
    ])
    func doubleKeyWithoutMarksKeepsItsBaseline(_ c: Case) { expectTyped(c.keys, c.expected) }

    /// D20 "Từ D4 vừa khôi phục sau gõ đúp": what the input method needs to remember at a
    /// word end that drops a double key's baseline.
    @Test func lettersThroughDroppedDouble() {
        func letters(_ keys: String) -> Int? {
            var e = VietEngine()
            for k in keys.unicodeScalars { _ = e.handle(k) }
            return e.lettersThroughDroppedDouble
        }
        #expect(letters("nhaamff") == 5)  // "nhâmf": the f is the fifth letter
        #expect(letters("tieessn") == 4)  // "tiêsn"
        #expect(letters("tesst") == nil)  // "test" has no mark: the double's baseline stays
        #expect(letters("nhaam") == nil)  // no double key
        #expect(letters("vieetj") == nil)  // valid: nothing restored
        var off = VietEngine(options: noRestore)
        for k in "nhaamff".unicodeScalars { _ = off.handle(k) }
        #expect(off.lettersThroughDroppedDouble == nil)  // D30: auto restore off
        #expect(VietEngine.endsWord(" ") && VietEngine.endsWord(",") && VietEngine.endsWord("\n"))
        #expect(
            !VietEngine.endsWord("a") && !VietEngine.endsWord("1") && !VietEngine.endsWord("\u{1B}")
        )
    }

    /// VNI doubles follow the same rule ("a11" has no mark left).
    @Test func vniDoubleWithoutMarksKeepsItsBaseline() {
        expectTyped("a11 ", "a1 ", EngineOptions(inputMethod: .vni))
    }

    /// D4 "Mốc khôi phục", D32: a Backspace baseline is never dropped, even when a later
    /// double key leaves marks.
    @Test func backspaceBaselineIsNeverDropped() {
        expectTyped("tesst⌫⌫st ", "tét ")
        expectTyped("carr⌫r ", "cả ")
        expectTyped("vieet⌫tss ", "viêtss ")
    }

    /// D4 "Mốc khôi phục", D20: a seeded word is a baseline that is never dropped.
    @Test func seedBaselineIsNeverDropped() {
        do {
            var t = Typist()
            let seeded = t.seed("cả")
            #expect(seeded)
            t.type("r ")
            #expect(t.string == "car ")
        }
        do {
            // "tâs" still has the circumflex, so the restore starts from the seed.
            var t = Typist()
            let seeded = t.seed("tấ")
            #expect(seeded)
            t.type("s ")
            #expect(t.text.map(\.value) == scalars("tấs "))
        }
    }

    /// D33 restores from the same baseline as the word end.
    @Test func overflowRestoreDropsDoubleBaselineWithMarks() {
        expectTyped("necessarily ", "necessarily ")
        expectTyped("necessarily", "necessarily")
    }

    /// D30: with auto restore off nothing is restored, whatever the baseline.
    @Test func autoRestoreOffIgnoresBaselines() {
        expectTyped("monsoon ", "mónon ", noRestore)
    }

    /// D4: words that are not valid syllables are restored at the boundary as typed.
    @Test(arguments: [
        Case("windows ", "windows "),
        Case("Sunrise ", "Sunrise "),
        Case("traw ", "traw "),  // D31: ă cannot end a syllable.
        Case("pdd ", "pdd "),  // "pđ" is invalid; restore even though only đ changed (B7).
        Case("Sunrise", "Sủnise"),  // no boundary yet: nothing is restored.
    ])
    func restoreAtBoundary(_ c: Case) { expectTyped(c.keys, c.expected) }

    /// D4: every printed word-ending character restores the same way, including
    /// ! ? ( ) " (OpenKey did not for "!", B10).
    @Test(arguments: [",", ".", "!", "?", "(", ")", "\"", ";", ":", "'", "-", "[", "]", "\t", "\n"])
    func everyPrintedBoundaryRestores(_ boundary: String) {
        expectTyped("Sunrise" + boundary, "Sunrise" + boundary)
        expectTyped("windows" + boundary, "windows" + boundary)
        expectTyped("car" + boundary, "cả" + boundary)
    }

    /// D4: Return handled through `endWord()` restores too.
    @Test func returnThroughEndWord() {
        expectTyped("Sunrise⏎", "Sunrise\n")
        expectTyped("car⏎", "cả\n")
    }

    /// D4: arrows, Esc, clicks and shortcuts only reset; nothing is restored.
    @Test func resetDoesNotRestore() {
        expectTyped("Sunrise←", "Sủnise")
        expectTyped("Sunrise← ", "Sủnise ")
        expectTyped("Sunrise←as", "Sủniseá")
    }

    /// D27: [ and ] are punctuation in Telex.
    @Test func bracketsArePunctuation() {
        expectTyped("u[", "u[")
        expectTyped("u]", "u]")
        expectTyped("[as]", "[á]")
    }

    /// Auto restore off: the boundary keeps what is shown (D4); spelling still stops
    /// transforms (D30).
    @Test func autoRestoreOff() {
        expectTyped("Sunrise ", "Sủnise ", noRestore)
        expectTyped("windows ", "ưindows ", noRestore)
        expectTyped("car ", "cả ", noRestore)
    }

    /// Several words in a row, each handled on its own.
    @Test func sentence() {
        expectTyped("Tieengs Vieetj, windows vaf Sunrise!", "Tiếng Việt, windows và Sunrise!")
    }
}
