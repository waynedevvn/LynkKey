import LynkKeyEngine
import Testing

/// Rules settled by the comparison with other input methods' test inputs
/// (docs/internal/research/external-test-inputs/README.md, section 2).
@Suite("8. Settled rules")
struct SettledRulesTests {
    /// D23, D31: in Telex a lone w after the initial "gi" is ư ("giữa").
    @Test(arguments: [
        Case("giw", "giư"), Case("Giw", "Giư"), Case("GIW", "GIƯ"),
        Case("giwax", "giữa"), Case("giwx ", "giữ "), Case("giwa ", "giưa "),
        Case("giww", "giw"), Case("giww ", "giw "),  // D26: ww → w, the word stays locked
        Case("giuwx", "giữ"), Case("giuwax", "giữa"),
        // D28: the tone moves to ư
        Case("gixw", "giữ"), Case("gixw ", "giữ "), Case("Gixw", "Giữ"),
        Case("gixwa", "giữa"), Case("gixw⌫", "gi"),
    ])
    func wAfterGi(_ c: Case) { expectTyped(c.keys, c.expected) }

    /// D29: Telex đơn giản keeps a lone w as a letter.
    @Test(arguments: [
        Case("giw", "giw"), Case("giw ", "giw "),
        Case("giuwx", "giữ"), Case("giuwax", "giữa"),
    ])
    func wAfterGiSimpleTelex(_ c: Case) { expectTyped(c.keys, c.expected, simpleTelex) }

    /// D26: a second w on "ưa" removes the horn and locks the word, so a later z is a
    /// letter and the tone stays; at the word end the tone is still there, so D4 restores
    /// the keys ("Mốc khôi phục").
    @Test(arguments: [
        Case("huaww", "huaw"), Case("chuaww ", "chuaw "), Case("muaww", "muaw"),
        Case("muaww ", "muaw "), Case("chuawrwz", "chủawz"), Case("chuawrwz ", "chuawrwz "),
        // D26 "Ngoại lệ": a lone-w ư followed by a vowel keeps the second w as a letter.
        Case("waw", "ưaw"), Case("waw ", "waw "), Case("Warwick ", "Warwick "),
        Case("waxwing ", "waxwing "), Case("wraw ", "wraw "),
        Case("aww", "aw"), Case("tuongww", "tuongw"), Case("ww", "w"),
    ])
    func secondWOnHornedUA(_ c: Case) { expectTyped(c.keys, c.expected) }

    @Test(arguments: [
        Case("huaww", "huaw"), Case("chuawrwz", "chủawz"), Case("chuawrwz ", "chuawrwz "),
    ])
    func secondWOnHornedUASimpleTelex(_ c: Case) { expectTyped(c.keys, c.expected, simpleTelex) }

    /// D35: Telex "uwo" is "uơ" while the pair ends the word and "ươ" once a letter
    /// follows; a w after it adds the horn on u, not a double.
    @Test(arguments: [
        Case("uwo", "uơ"), Case("uwo ", "uơ "), Case("huwo ", "huơ "), Case("nguwo", "nguơ"),
        Case("buwo", "buơ"), Case("buwo ", "buơ "), Case("thuwor", "thuở"),
        Case("thuwor ", "thuở "), Case("THUWOR", "THUỞ"),
        Case("nguwoif", "người"), Case("nguwowif", "người"), Case("uwon", "ươn"),
        Case("huwou", "hươu"), Case("nguwow", "ngươ"),
        // A lone-w ư is not a typed u.
        Case("two ", "two "), Case("wood ", "wood "), Case("wo ", "wo "),
    ])
    func uwoPair(_ c: Case) { expectTyped(c.keys, c.expected) }

    /// D35: VNI "u7o" follows the rule of Telex "uwo". An open "ươ" ("thu7o73") is not a
    /// syllable (D31), so the word end restores the keys.
    @Test(arguments: [
        Case("u7o", "uơ"), Case("u7o ", "uơ "), Case("hu7o ", "huơ "), Case("thu7o3", "thuở"),
        Case("thu7o3 ", "thuở "), Case("ngu7o2i", "người"), Case("ngu7o72i", "người"),
        Case("hu7o7ng ", "hương "), Case("mu7o7n ", "mươn "), Case("u7on ", "ươn "),
        Case("u7o7ng", "ương"), Case("thu7o73", "thưở"), Case("thu7o73 ", "thu7o73 "),
        Case("uo77", "uo7"),  // D26: 7 again on a pair hooked by "uo7" undoes it
        Case("thuwowr ", "thuwowr "),
    ])
    func u7oPairVNI(_ c: Case) {
        let telex = c.keys.contains("w")
        expectTyped(c.keys, c.expected, telex ? EngineOptions() : vni)
    }

    /// D31: the rhyme table has "oao" (ngoao, ngoáo) and "uêu" (nguều).
    @Test(arguments: [
        Case("ngoaos", "ngoáo"), Case("ngoaos ", "ngoáo "), Case("ngoafo ", "ngoào "),
        Case("ngoao ", "ngoao "),
        Case("ngueeuf", "nguều"), Case("ngueeuf ", "nguều "), Case("ngueue", "nguêu"),
    ])
    func newRhymes(_ c: Case) { expectTyped(c.keys, c.expected) }

    /// D28 "Phím biến đổi khác loại": a modifier key of another kind replaces the
    /// diacritic already there, also on the cluster ươ.
    @Test(arguments: [
        Case("cuoiwo", "cuôi"), Case("cuoiwo ", "cuôi "), Case("nguoiwo", "nguôi"),
        Case("buwoo", "buô"), Case("thuongwo", "thuông"),
        Case("aaw", "ă"), Case("owo", "ô"), Case("awa", "â"), Case("oow", "ơ"),
        Case("cuooiw", "cươi"),  // the other way: horn replaces the circumflex on uô
    ])
    func otherKindModifier(_ c: Case) { expectTyped(c.keys, c.expected) }

    @Test(arguments: [
        Case("buong76", "buông"), Case("cuoi76", "cuôi"), Case("buong67", "bương"),
    ])
    func otherKindModifierVNI(_ c: Case) { expectTyped(c.keys, c.expected, vni) }

    /// D31 "Phím dấu gõ ngay sau \"qu\"": the tone moves to the vowel that follows;
    /// "qui" stays invalid.
    @Test(arguments: [
        Case("qusa", "quá"), Case("qusa ", "quá "), Case("Qusa", "Quá"), Case("qury ", "quỷ "),
        Case("qujy", "quỵ"), Case("qus ", "qus "),  // "qú" alone is not a syllable (D4)
        Case("quas", "quá"),
        Case("quis ", "quis "), Case("qui ", "qui "), Case("quits ", "quits "),
        Case("quips ", "quips "),
    ])
    func toneAfterQu(_ c: Case) { expectTyped(c.keys, c.expected) }

    @Test func toneAfterQuOtherOptions() {
        expectTyped("qusa", "quá", noFreeMarking)
        expectTyped("qusa", "quá", simpleTelex)
        expectTyped("qu1a", "quá", vni)
        expectTyped("qusa", "quá", classic)
    }

    /// Outputs of D4, D26, D30 and D31 that the rules above must not change.
    @Test(arguments: [
        Case("hocfj", "học"), Case("matfs", "mát"), Case("cafts", "cát"),
        Case("metric ", "metric "), Case("quits ", "quits "), Case("quips ", "quips "),
        Case("wood ", "wood "), Case("two ", "two "), Case("carr ", "car "),
        Case("xooongf", "xoòng"), Case("buyts ", "buýt "),
        Case("car ", "cả "), Case("sex ", "sẽ "), Case("has ", "há "), Case("as ", "á "),
        Case("test ", "tét "), Case("tesst ", "test "), Case("catr ", "catr "),
        Case("hoc ", "hoc "), Case("gias", "giá"), Case("giuwax", "giữa"),
    ])
    func crossChecks(_ c: Case) { expectTyped(c.keys, c.expected) }

    /// D21 × D4: shortcuts apply only when the result is valid.
    @Test(arguments: [
        Case("fan ", "phan "), Case("big ", "big "), Case("bag ", "bang "), Case("wa ", "ưa "),
        Case("giw ", "giư "), Case("jw ", "giư "),
    ])
    func crossChecksShortcuts(_ c: Case) { expectTyped(c.keys, c.expected, shortcuts) }

    /// D40: a precomposed Vietnamese letter arriving as one key is a letter of the word,
    /// so later tone keys and the word end treat it like a typed letter (D34 for case).
    @Test(
        "D40: a precomposed letter key is a letter of the word",
        arguments: [
            Case("chuýên", "chuyến"), Case("chuýên ", "chuyến "), Case("chuýênr ", "chuyển "),
            Case("Viêtj ", "Việt "), Case("ngươif ", "người "), Case("NGƯƠIF ", "NGƯỜI "),
        ])
    func precomposedLetterKey(_ c: Case) { expectTyped(c.keys, c.expected) }

    @Test("D40: a precomposed letter key with classic placement and VNI")
    func precomposedLetterKeyOtherOptions() {
        expectTyped("chuýên ", "chuyến ", classic)
        expectTyped("chuýên ", "chuyến ", vni)
        expectTyped("Viêt5 ", "Việt ", vni)
    }

    /// D40, D4: a character outside the alphabet ends the word like any printed boundary;
    /// D30: with auto restore off the misspelled word stays.
    @Test("D40: ß ends the word")
    func nonAlphabetCharacterEndsWord() {
        expectTyped("ddiß", "điß")
        expectTyped("hocfß", "hocfß")
        expectTyped("hocfß", "hòcß", noRestore)
        expectTyped("ßaas", "ßấ")
    }

    /// D40: in Telex, z on a word without a tone is the letter z and keeps the circumflex;
    /// D4 restores the keys at the word end, and D30 keeps the shown word when restore is off.
    @Test("D40: z with no tone is a letter, not a diacritic remover")
    func zWithoutToneIsLetter() {
        expectTyped("kongoz", "kôngz")
        expectTyped("kongoz ", "kongoz ")
        expectTyped("kongoz ", "kôngz ", noRestore)
        expectTyped("tooz ", "tôz ", noRestore)
    }

    /// D20: the rules above apply to the first key after a seed.
    @Test(arguments: [
        SeedTests.SeedCase("gi", "w", "giư"),
        SeedTests.SeedCase("hưa", "w", "huaw"),
        SeedTests.SeedCase("cươi", "o", "cuôi"),
        SeedTests.SeedCase("ngoao", "s", "ngoáo"),
        SeedTests.SeedCase("nguêu", "f", "nguều"),
        SeedTests.SeedCase("huơ", "w", "huow"),  // D26: a double on a read word undoes
        SeedTests.SeedCase("cả", "r", "car"),
    ])
    func seeded(_ c: SeedTests.SeedCase) {
        var t = Typist()
        do {
            let result = t.seed(c.displayed)
            #expect(result)
        }
        t.type(c.keys)
        #expect(t.text.map(\.value) == scalars(c.expected), "got \"\(t.string)\"")
    }
}
