import Testing

@testable import LynkKeyEngine

/// What D20 remembers of a word that ended, followed through each ⌫ into it.
@Suite("D20: a word that ended, gone back into")
struct RestoredWordTests {
    private func scalars(_ text: String) -> [Unicode.Scalar] { Array(text.unicodeScalars) }

    /// The word as typed, ended by a space.
    private func ended(_ keys: String) -> (
        ending: VietEngine, deleteCount: Int, insert: [Unicode.Scalar]
    ) {
        var engine = VietEngine()
        for key in keys.unicodeScalars { _ = engine.handle(key) }
        let ending = engine
        guard case .replace(let deleteCount, let insert) = engine.handle(" ") else {
            return (ending, 0, [])
        }
        return (ending, deleteCount, Array(insert.dropLast()))
    }

    private func double(_ keys: String, backspaces: Int) -> RestoredDouble? {
        let word = ended(keys)
        var double = RestoredDouble(
            word.ending, word: word.ending.shown, deleteCount: word.deleteCount,
            insert: word.insert)
        for _ in 0..<backspaces { double?.backspace() }
        return double
    }

    private func word(_ keys: String, backspaces: Int) -> RestoredWord? {
        let word = ended(keys)
        var restored = RestoredWord(
            word.ending, word: word.ending.shown, deleteCount: word.deleteCount,
            insert: word.insert)
        for _ in 0..<backspaces { restored?.backspace() }
        return restored
    }

    @Test("the word before a double key is back once ⌫ took that key's letter, no less, no more")
    func released() {
        #expect(double("nhaamff", backspaces: 1)?.released == false)
        #expect(double("nhaamff", backspaces: 2)?.released == true)
        #expect(double("nhaamff", backspaces: 3)?.released == false)
        #expect(double("nhaamff", backspaces: 2)?.composition(after: "f")?.shown == scalars("nhầm"))
        #expect(double("chaof", backspaces: 0) == nil)
    }

    @Test("⌫ over a letter that also held an earlier key's mark loses the word before")
    func lostMark() {
        #expect(double("oroonoko", backspaces: 6)?.released != true)
        var engine = VietEngine()
        for key in "oroo".unicodeScalars { _ = engine.handle(key) }
        if let letters = engine.lettersThroughDroppedDouble {
            var remembered = RestoredDouble(
                engine, word: engine.shown, deleteCount: 0, insert: [])
            remembered?.backspace()
            while let shown = remembered?.composition.shown.count, shown >= letters {
                remembered?.backspace()
            }
            #expect(remembered?.released == false)
        } else {
            Issue.record("oroo no longer drops a baseline")
        }
    }

    @Test("the first letter ⌫ deleted, typed again")
    func retyped() {
        let their = word("their", backspaces: 3)
        #expect(their?.shown == scalars("the"))
        #expect(their?.deleted == scalars("ir"))
        #expect(their?.isRetyped(by: "i") == true)
        #expect(their?.isRetyped(by: "r") == false)
        #expect(word("their", backspaces: 1)?.isRetyped(by: "r") == false)
        #expect(word("their", backspaces: 6)?.isRetyped(by: "t") == false)
        #expect(word("chaof", backspaces: 0) == nil)
    }

    @Test("the keys after it: the next deleted letter, or another after ⌫ took it back")
    func afterFirstKey() {
        var key = FirstRetypedKey(
            word: scalars("defend"), deleted: scalars("er"), composed: scalars("đền"), double: nil)
        #expect(key.isRetyped(by: "r"))
        #expect(!key.isRetyped(by: "e"))
        var fresh = VietEngine()
        for letter in "defender".unicodeScalars { _ = fresh.handle(letter) }
        #expect(key.retyping("r", options: EngineOptions())?.text == fresh.shown)
        key.takeBack(leaving: scalars("đề"))
        #expect(key.isRetyped(by: "e"))
        #expect(key.startingOver(with: "a", options: EngineOptions()).text == scalars("defenda"))
        #expect(key.startingOver(with: " ", options: EngineOptions()).text == scalars("defend "))
    }

    @Test("past the longest syllable the word keeps its letters and takes the key as it is")
    func longWord() {
        var key = FirstRetypedKey(
            word: scalars("interesti"), deleted: scalars("ng"), composed: scalars("interestin"),
            double: nil)
        key.takeBack(leaving: scalars("interesti"))
        let word = key.startingOver(with: "s", options: EngineOptions())
        #expect(word.text == scalars("interestis"))
        #expect(word.engine.isComposing && word.engine.lastShown == nil)
    }

    @Test("a key joins the word before it, or starts one: exceptions (a), (b) and (c)")
    func joins() {
        func joins(_ key: Unicode.Scalar, _ word: String) -> Bool {
            var engine = VietEngine()
            _ = engine.seed(displayed: scalars(word))
            let locked = engine.isSpellingLocked
            let action = engine.handle(key)
            return engine.joins(key, to: scalars(word), action: action, lockedBefore: locked)
        }
        #expect(joins("j", "hoc"))
        #expect(joins("J", "hoc"))
        #expect(joins("r", "cả"))
        #expect(joins("n", "ca"))
        #expect(!joins("N", "Hà"))
        #expect(!joins("e", "anh"))
        #expect(joins("b", "foo"))
    }
}
