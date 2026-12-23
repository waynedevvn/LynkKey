import LynkKeyEngine
import Testing

@Suite("Consonant shortcuts (D21), z f w j allowed (D22)")
struct ShortcutTests {
    @Test(arguments: [
        Case("fan ", "phan "), Case("Fan ", "Phan "), Case("FAN ", "PHAN "),
        Case("fanf", "fàn"), Case("fanf ", "phàn "),
        Case("big ", "big "),  // "bing" is not a syllable → restore (unlike OpenKey)
        Case("bag ", "bang "),  // overlap accepted: the user turned shortcuts on (D21)
        Case("fix ", "phĩ "),  // overlap accepted (D21)
        Case("vih ", "vinh "), Case("jas ", "giá "), Case("jinf ", "gìn "),
        Case("baks ", "bách "),
        Case("bak ", "bak "),  // "bach" has a stop final and no tone (D31)
        Case("wa ", "ưa "),  // Telex: w is ư, never qu (D23)
        Case("fan,", "phan,"), Case("fan!", "phan!"),  // every printed boundary (D4)
        Case("fan←", "fan"),  // reset: no expansion
        Case("phan ", "phan "), Case("bang ", "bang "),
    ])
    func consonantShortcuts(_ c: Case) { expectTyped(c.keys, c.expected, shortcuts) }

    /// D21 × D4 × D30: an expansion that is not a syllable falls back to D4, so with auto
    /// restore off the shown word stays unexpanded; a valid expansion applies either way.
    @Test(
        "D21, D30: invalid expansion keeps the shown word when auto restore is off",
        arguments: [
            Case("fork ", "fỏk "), Case("bakf ", "bàk "), Case("fork,", "fỏk,"),
            Case("fanf ", "phàn "), Case("fix ", "phĩ "),
        ])
    func consonantShortcutsNoRestore(_ c: Case) {
        expectTyped(
            c.keys, c.expected, EngineOptions(autoRestore: false, advanced: .consonantShortcuts))
    }

    @Test("D21, D4: invalid expansion restores the keys when auto restore is on")
    func invalidExpansionRestores() {
        expectTyped("fork ", "fork ", shortcuts)
    }

    @Test("D21, D30: VNI invalid expansion keeps the shown word when auto restore is off")
    func consonantShortcutsNoRestoreVNI() {
        let options = EngineOptions(
            inputMethod: .vni, autoRestore: false, advanced: .consonantShortcuts)
        expectTyped("bak3 ", "bảk ", options)
    }

    @Test func shortcutsOffByDefault() {
        expectTyped("fan ", "fan ")
        expectTyped("bag ", "bag ")
        expectTyped("vih ", "vih ")
    }

    @Test(arguments: [
        Case("fanf ", "fàn "), Case("zas ", "zá "), Case("jas ", "já "),
        Case("wa ", "ưa "),  // Telex: w at the start is still ư (D22, D23)
        Case("fan ", "fan "),  // no expansion with this option
    ])
    func allowZFWJ(_ c: Case) { expectTyped(c.keys, c.expected, zfwj) }

    @Test func allowZFWJWithSimpleTelex() {
        let options = EngineOptions(inputMethod: .simpleTelex, advanced: .allowZFWJ)
        expectTyped("was ", "wá ", options)
    }

    /// Simple Telex keeps w a plain letter without a, o, u and has no w -> qu (D29, D23);
    /// OpenKey's Simple Telex 1 expands "wen " to "quen " (OpenKeyNotes section 5).
    @Test func simpleTelexWithConsonantShortcutsHasNoWToQu() {
        let options = EngineOptions(inputMethod: .simpleTelex, advanced: .consonantShortcuts)
        expectTyped("wen ", "wen ", options)
    }
}
