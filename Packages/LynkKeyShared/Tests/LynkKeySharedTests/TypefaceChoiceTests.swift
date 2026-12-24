import Testing

@testable import LynkKeyShared

struct TypefaceChoiceTests {
    @Test("the chosen family is used while it is installed; else the usual one")
    func family() {
        let installed = ["Avenir Next", "Georgia"]
        func family(_ chosen: String) -> String? {
            TypefaceChoice.family(chosen: chosen, isInstalled: installed.contains)
        }
        #expect(family("Georgia") == "Georgia")
        #expect(family("Gone") == nil)
        #expect(family("") == nil)
    }

    @Test("nothing chosen asks nothing about the fonts of this computer")
    func nothingChosen() {
        _ = TypefaceChoice.family(chosen: "") { _ in
            Issue.record("looked for a font")
            return false
        }
    }

    #if canImport(Darwin)
        @Test(
            "families with the Vietnamese letters are offered once each, in order, without hidden ones"
        )
        func offered() {
            let offered = TypefaceChoice.offered(
                ["Verdana", "arial", ".SF NS", "Symbol", "Georgia", "arial"],
                writesVietnamese: { $0 != "Symbol" })
            #expect(offered == ["arial", "Georgia", "Verdana"])
        }
    #endif

    @Test("the one in use is in the list before the others are found, and when it lacks letters")
    func listed() {
        #expect(TypefaceChoice.listed([], current: "Georgia") == ["Georgia"])
        #expect(TypefaceChoice.listed(["Arial"], current: "Didot") == ["Didot", "Arial"])
        #expect(TypefaceChoice.listed(["Arial"], current: "Arial") == ["Arial"])
        #expect(TypefaceChoice.listed(["Arial"], current: "") == ["Arial"])
    }

    @Test("each letter looked for is one character of a font")
    func letters() {
        #expect(TypefaceChoice.vietnameseLetters.utf16.count == 6)
    }
}
