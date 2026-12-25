import LynkKeyEngine
import Testing

@Suite("Words stretched by repeating the last letter (D4)")
struct StretchedWordTests {
    @Test(
        "a Vietnamese word keeps its marks, however long it is stretched",
        arguments: [
            Case("choiwfii ", "chờiii "), Case("choiwfiiiiii oiwiiiiiii ", "chờiiiiiii ơiiiiiiii "),
            Case("chowfiiii ", "chờiiii "), Case("troiwfiiii! ", "trờiiiii! "),
            Case("khoongggg ", "khôngggg "), Case("vaangg ", "vângg "),
            Case("dduwngfgggg ", "đừnggggg "), Case("ddiiii ", "điiii "), Case("ddii ", "đii "),
            Case("yeeuuuuuuuuu ", "yêuuuuuuuuu "), Case("ddepjppp ", "đẹpppp "),
            Case("nghieengggg ", "nghiêngggg "), Case("TROIWFIII ", "TRỜIIII "),
        ])
    func stretched(_ c: Case) { expectTyped(c.keys, c.expected) }

    @Test("what may still become a syllable is not stretched yet")
    func syllableFirst() {
        expectTyped("dduuw ", "đưu ")
        expectTyped("dduuwj ", "đựu ")
        expectTyped("dduuuu ", "đuuuu ")
    }

    @Test(
        "a, e and o repeated do not undo the mark they stretch",
        arguments: [
            Case("treexeee ", "trễeee "), Case("ddeereee ", "đểeee "), Case("meejeee ", "mệeee "),
            Case("dajaaa ", "dạaaa "), Case("quasaaaa ", "quáaaaa "),
            Case("nheseee ", "nhéeee "), Case("boosooo ", "bốooo "), Case("nhosooo ", "nhóooo "),
        ])
    func markKeys(_ c: Case) { expectTyped(c.keys, c.expected) }

    @Test(
        "English words and words without marks stay as typed",
        arguments: [
            "roommate ", "keenness ", "greenness ", "hiiii ", "helloooo ", "wiiu ", "hmmmm ",
            "zzzz ", "cheese ", "referee ", "retest ", "guru ", "siri ", "tiara ", "Rufus ",
            "phonon ", "Wii ", "wuuu ", "keenness ", "balloonist ",
        ])
    func unstretched(_ keys: String) { expectTyped(keys, keys) }

    @Test("another letter after them is a slip of the hand (D4)")
    func brokenOff() {
        expectTyped("choiwfiiin ", "chờiiiin ")
        expectTyped("khoonngg ", "khônngg ")
        expectTyped("roommate ", "roommate ")
    }

    @Test("⌫ takes the repeated letters one by one; then the word can be changed again")
    func backspace() {
        expectTyped("choiwfiii⌫⌫⌫ ", "chời ")
        expectTyped("choiwfiii⌫ ", "chờiii ")
        expectTyped("choiwfiiiiiiiii⌫⌫⌫⌫⌫⌫ ", "chờiiii ")
        expectTyped("trowfiiiiiii⌫⌫⌫⌫⌫⌫s ", "trới ")
        expectTyped("khoonggggg⌫⌫⌫⌫s ", "khống ")
        expectTyped("choiwfiii⌫n ", "chờiiin ")
        expectTyped("nghieengg⌫ ", "nghiêng ")
    }

    @Test("longer than any word the engine remembers")
    func endless() {
        let many = String(repeating: "i", count: 60)
        expectTyped("choiwf\(many) xin", "chời\(many) xin")
    }

    @Test("with restoring off nothing is restored, stretched or not")
    func restoreOff() {
        expectTyped("choiwfiii ", "chờiiii ", EngineOptions(autoRestore: false))
    }

    @Test("VNI stretches the same way")
    func vni() {
        let vni = EngineOptions(inputMethod: .vni)
        expectTyped("cho72iiii ", "chờiiii ", vni)
        expectTyped("d9u72nggggg ", "đừnggggg ", vni)
        expectTyped("bo61ooo ", "bốooo ", vni)
    }
}
