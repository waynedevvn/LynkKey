// D4 "Phím giống tiếng Việt": a mistyped Vietnamese word ("lieetjk") keeps the marks shown, as its
// keys back would be further from the word than what the typist sees; and an English word that
// happens to spell a syllable ("was", "parts") gets its keys back.

enum KeyLikeness {
    private static let edge = 26

    /// How much likelier the letters `keys` (a…z as 0…25) are as a Vietnamese word typed in Telex than
    /// as an English one: a logarithm in quarters. `whole`: the word ended with the last of them.
    static func score(_ keys: TextBuffer, whole: Bool = true) -> Int {
        var (a, b) = (edge, edge)
        var sum = 0
        for i in 0..<(whole ? keys.length + 1 : keys.length) {
            let key = i < keys.length ? Int(keys.value(at: i)) : edge
            sum += score(a, b, key)
            (a, b) = (b, key)
        }
        return sum
    }

    private static func score(_ a: Int, _ b: Int, _ c: Int) -> Int {
        let cell = (a * 27 + b) * 27 + c
        // The table has a line break after every 81 characters.
        return Int(keyLikenessTable.utf8Start[cell + cell / 81]) - Int(UInt8(ascii: ";"))
    }
}

extension VietEngine {
    /// The keys of the whole word, whatever a double key undid, are far likelier Vietnamese than
    /// English. One whose "đ" is typed dd needs no more than even odds, as no English word begins so;
    /// one grown past the longest syllable (D33) needs more, as its end is not known yet. A lone w at
    /// the start is sooner a w.
    func looksVietnamese(whole: Bool = true) -> Bool {
        guard word.count > 0, word.origin[0] != Origin.loneW, let keys = telexKeys,
            !isTwoPlainSyllables(keys, whole: whole)
        else { return false }
        let isStroke = startsWithTypedStroke
        return KeyLikeness.score(keys, whole: whole) > (whole ? isStroke ? 0 : 28 : 48)
    }

    /// A syllable of D31 whose Telex keys are far likelier English: "here" is not "hể". A word that
    /// begins with a lone w is one sooner ("was", "wrong"). A "đ" is always meant.
    var looksEnglish: Bool {
        guard options.inputMethod != .vni, !lockedByDouble, word.count > 1,
            word.mod[0] != Mod.stroke, let keys = telexKeys
        else { return false }
        // "quosoc" is "quoosc" with two keys swapped; English has next to no such words.
        let o = UInt32(Ch.o - Ch.a)
        let tones = "sfrxj".unicodeScalars.map { $0.value - UInt32(Ch.a) }
        for i in 2..<max(keys.length, 2)
        where keys.value(at: i) == o && keys.value(at: i - 2) == o
            && tones.contains(keys.value(at: i - 1))
        { return false }
        let w = UInt32(Ch.w - Ch.a)
        let isLoneW = word.origin[0] == Origin.loneW && keys.filter { $0.value == w }.count == 1
        return KeyLikeness.score(keys) < (isLoneW ? -10 : -24)
    }

    /// Two syllables without marks, written as one word: "danhsach", "hocsinh". `whole` as in
    /// `KeyLikeness.score`: else the second has only begun.
    private func isTwoPlainSyllables(_ keys: TextBuffer, whole: Bool) -> Bool {
        func isPlain(_ range: Range<Int>, _ mode: SpellMode) -> Bool {
            guard range.count <= Word.maxLetters else { return false }
            var part = Word()
            for i in range {
                part.append(base: UInt8(keys.value(at: i)) + Ch.a, mod: Mod.none, upper: false)
            }
            return Spelling.check(part, mode, allowZFWJ: false)
        }
        guard keys.length > 3 else { return false }
        for i in 1..<keys.length
        where isPlain(0..<i, .plain) && isPlain(i..<keys.length, whole ? .plain : .prefix) {
            return true
        }
        return false
    }

    /// The letters typed (a…z as 0…25), a VNI digit as the Telex key that does the same; nil when some
    /// were there before the first key or are other digits ("ISO27001").
    private var telexKeys: TextBuffer? {
        let typed = replaced.count > 0 ? replaced.oldest : raw
        var keys = TextBuffer()
        var lastRound = Ch.a
        for i in 0..<typed.length {
            guard typed.value(at: i) < 0x80, let letter = Letters.decompose(typed.value(at: i))
            else { return nil }
            var base = letter.base
            if base == Ch.a || base == Ch.e || base == Ch.o { lastRound = base }
            if isDigit(base) {
                guard options.inputMethod == .vni else { return nil }
                let telex: StaticString = "zsfrxj_wwd"
                base = base == UInt8(ascii: "6") ? lastRound : telex.utf8Start[Int(base) - 48]
            }
            keys.append(UInt32(base - Ch.a))
        }
        return keys
    }
}
