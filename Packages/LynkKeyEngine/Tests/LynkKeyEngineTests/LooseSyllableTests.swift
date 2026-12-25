import LynkKeyEngine
import Testing

@Suite("Words that only sound Vietnamese keep the marks asked for (D4)")
struct LooseSyllableTests {
    static let vni = EngineOptions(inputMethod: .vni)

    @Test(
        "chat spellings",
        arguments: [
            Case("vuwn ", "vưn "), Case("vuwn aj ", "vưn ạ "), Case("vunw ", "vưn "),
            Case("vwn ", "vưn "),
            Case("nwowc ", "nươc "), Case("vuwnj ", "vựn "), Case("thuwn, ", "thưn, "),
            Case("Vuwn! ", "Vưn! "), Case("VUWN ", "VƯN "), Case("howng ", "hơng "),
            Case("ddeesk ", "đếk "), Case("vuwn⏎", "vưn\n"),
        ])
    func chat(_ c: Case) { expectTyped(c.keys, c.expected) }

    @Test(
        "a tone forgotten or not possible there",
        arguments: [
            Case("vieet ", "viêt "), Case("ddaat ", "đât "), Case("nuwowc ", "nươc "),
            Case("dduowc ", "đươc "), Case("thuoocs ", "thuốc "), Case("thuooc ", "thuôc "),
            Case("nuwowcf ", "nườc "), Case("nhuwg ", "nhưg "),
            Case("vuwnnn ", "vưnnn "),
            Case("ddawk ", "đăk "), Case("DDawk ", "Đăk "),
        ])
    func tones(_ c: Case) { expectTyped(c.keys, c.expected) }

    @Test("back at the word, a tone key goes on it (D20)")
    func toneLater() {
        var t = Typist()
        let seeded = t.seed("viêt")
        #expect(seeded)
        t.type("j ")
        #expect(t.string == "việt ")
    }

    @Test("the tone goes on the vowel a final letter gives it, in either style")
    func tonePlace() {
        expectTyped("ddoefm ", "đoèm ")
        expectTyped("ddoefm ", "đoèm ", classic)
    }

    @Test("a mark asked for before ⌫, or shown before the first key, still counts")
    func marksThereBefore() {
        for (keys, text) in [
            ("vuwn⌫nj ", "vựn "), ("vieet⌫tf ", "viềt "), ("ddocc⌫⌫cf ", "đòc "),
        ] { expectTyped(keys, text) }
        expectTyped("vu7n⌫n5 ", "vựn ", Self.vni)
        for (shown, key, text) in [("vưn", "j", "vựn"), ("viêt", "f", "viềt"), ("đoc", "f", "đòc")]
        {
            var t = Typist()
            let seeded = t.seed(shown)
            #expect(seeded)
            t.type(key + " ")
            #expect(t.string == text + " ")
        }
    }

    @Test("with consonant shortcuts (D21)")
    func shortcuts() {
        let options = EngineOptions(advanced: .consonantShortcuts)
        expectTyped("vuwn ", "vưn ", options)
        expectTyped("ddawk ", "đăk ", options)
        expectTyped("hawk ", "hawk ", options)
    }

    @Test("one ⌫ more or less")
    func backspace() {
        expectTyped("vuwnn⌫ ", "vưn ")
        expectTyped("vuwng⌫ ", "vưn ")
        expectTyped("vuwn⌫ ", "vư ")
        expectTyped("vuwn⌫ng ", "vưng ")
        expectTyped("vuw⌫uwn ", "vưn ")
    }

    @Test("a double key still gives the letters back")
    func doubled() {
        expectTyped("vuwwn ", "vuwn ")
        expectTyped("vuwnw ", "vunw ")
    }

    @Test(
        "English stays as typed",
        arguments: [
            "windows ", "win ", "swim ", "swung ", "twin ", "with ", "wrist ", "owing ", "wow ",
            "law ", "saw ", "raw ", "hawk ",
            "mohawk ", "root ", "loop ", "meet ", "keep ", "deep ",
            "data ", "photo ", "piece ", "next ", "part ", "church ", "person ", "music ",
            "during ", "peter ", "motor ", "horizon ", "poison ", "choosing ", "roofing ",
            "seeing ",
            "core ", "tics ", "wp ", "wc ", "howto ", "address ", "Haas ", "died ", "society ",
            "macaw ", "kowtow ", "toprow ", "yeet ", "yeesh ", "dawg ", "aah ", "AAC ", "AWT ",
            "uwt ",
        ])
    func english(_ keys: String) { expectTyped(keys, keys) }

    @Test("VNI: a digit right after its vowel")
    func vniKeys() {
        expectTyped("vu7n ", "vưn ", Self.vni)
        expectTyped("vie6t ", "viêt ", Self.vni)
        expectTyped("d9a8k ", "đăk ", Self.vni)
        for keys in ["a8c ", "map8 ", "top6 ", "lop6 ", "ak47 "] {
            expectTyped(keys, keys, Self.vni)
        }
    }

    @Test("with restoring off nothing changes")
    func restoreOff() { expectTyped("vuwn ", "vưn ", noRestore) }
}
