/// What a word needs once it ended and ⌫ goes back into it (D20): the same on every platform.
/// The input method reads and writes the app's text; these decide which word the next key makes.

/// D20 "Từ D4 vừa khôi phục sau gõ đúp": the engine just before a word end that dropped
/// a double key's baseline (D4 "Mốc khôi phục"), followed through each ⌫ into the word
/// the restore left. Lives until any other key or a reset.
public struct RestoredDouble: Sendable {
    public private(set) var composition: VietEngine
    /// The restored word as the app shows it, less what ⌫ deleted.
    public private(set) var shown: [Unicode.Scalar]
    /// Word-ending characters still before the caret.
    var endings = 1
    /// `VietEngine.lettersThroughDroppedDouble` of `composition` at the word end.
    let letters: Int
    /// `VietEngine.droppedDouble` of `composition` at the word end.
    let double: (key: Unicode.Scalar, shown: [Unicode.Scalar])

    /// What to remember when a word end with `deleteCount` and `insert` (the word's part,
    /// without the ending character) restored `ending`'s word past a double key; nil
    /// otherwise.
    public init?(
        _ ending: VietEngine, word: [Unicode.Scalar], deleteCount: Int, insert: [Unicode.Scalar]
    ) {
        guard let letters = ending.lettersThroughDroppedDouble, let double = ending.droppedDouble,
            deleteCount <= word.count
        else { return nil }
        shown = Array(word.dropLast(deleteCount)) + insert
        guard !shown.isEmpty else { return nil }
        composition = ending
        self.letters = letters
        self.double = double
    }

    /// ⌫ deleted the double key's letter and nothing before it: the next key applies to
    /// `composition`. Deeper, the screen and `composition` no longer hold the same letters.
    /// The double key typed twice must show the word it left again: ⌫ over a letter that
    /// also held an earlier key's mark ("oroo" ⌫, the tone of r) loses that key.
    public var released: Bool {
        guard endings == 0, composition.shown.count == letters - 1 else { return false }
        var again = composition
        _ = again.handle(double.key)
        _ = again.handle(double.key)
        return again.shown == double.shown
    }

    /// ⌫ deletes the last word-ending character, else the last character of both the
    /// screen and the composition (D32).
    public mutating func backspace() {
        if endings > 0 {
            endings -= 1
        } else if !shown.isEmpty {
            shown.removeLast()
            composition.backspace()
        }
    }

    /// The composition with `key` applied; it restores from the text shown (D4 "Mốc khôi
    /// phục"). nil: the result is not a valid prefix (D30).
    public func composition(after key: Unicode.Scalar) -> VietEngine? {
        var next = composition
        next.restoreFromAppText(shown)
        _ = next.handle(key)
        return next.isComposing && next.isValidPrefix ? next : nil
    }
}

/// D20 "Gõ lại chữ vừa xoá": a word that a word end left as typed (D4), followed through
/// each ⌫ into it; forgotten at any key but ⌫ and at a reset.
public struct RestoredWord: Equatable, Sendable {
    /// What of that word is still before the caret.
    public private(set) var shown: [Unicode.Scalar]
    /// The letters ⌫ deleted from the end of the restored word, in order.
    public private(set) var deleted: [Unicode.Scalar] = []
    /// Word-ending characters still before the caret.
    var endings = 1

    public init(shown: [Unicode.Scalar]) { self.shown = shown }

    /// What to remember when a word end with `deleteCount` and `insert` (the word's part,
    /// without the ending character) left `ending`'s word as typed (D4); nil otherwise.
    public init?(
        _ ending: VietEngine, word: [Unicode.Scalar], deleteCount: Int, insert: [Unicode.Scalar]
    ) {
        guard ending.wordEndRestores, deleteCount <= word.count else { return nil }
        shown = Array(word.dropLast(deleteCount)) + insert
        if shown.isEmpty { return nil }
    }

    public mutating func backspace() {
        if endings > 0 {
            endings -= 1
        } else if let last = shown.popLast() {
            deleted.insert(last, at: 0)
        }
    }

    /// `key` types the first letter ⌫ deleted again, right after the word left on screen.
    public func isRetyped(by key: Unicode.Scalar) -> Bool {
        endings == 0 && !shown.isEmpty && deleted.first == key
    }
}

/// D20 "Gõ lại chữ vừa xoá" past the first key after the ⌫ run, when that key went on the
/// remembered composition (`RestoredDouble`) or on the word's keys again (`RestoredWord`):
/// the restored word, the letters ⌫ deleted from it, how many of them the screen holds
/// typed again (1 after that key, 0 after a ⌫ that took the key back), the word on screen
/// and the remembered composition as that key found it, if it went on it. Lives for one key.
public struct FirstRetypedKey: Sendable {
    /// A word to show and the engine that goes on with it.
    public typealias Word = (engine: VietEngine, text: [Unicode.Scalar])

    public let word: [Unicode.Scalar]
    public let deleted: [Unicode.Scalar]
    public private(set) var typed = 1
    public private(set) var composed: [Unicode.Scalar]
    public let double: RestoredDouble?

    /// `composed`: the word as the first key left it.
    public init(
        word: [Unicode.Scalar], deleted: [Unicode.Scalar], composed: [Unicode.Scalar],
        double: RestoredDouble?
    ) {
        self.word = word
        self.deleted = deleted
        self.composed = composed
        self.double = double
    }

    /// ⌫ took the first key back and left `composed` on screen.
    public mutating func takeBack(leaving composed: [Unicode.Scalar]) {
        typed = 0
        self.composed = composed
    }

    /// The same key typed after it was taken back, which left `composed` on screen.
    public mutating func typeAgain(showing composed: [Unicode.Scalar]) {
        typed = 1
        self.composed = composed
    }

    /// `key` types the next deleted letter again.
    public func isRetyped(by key: Unicode.Scalar) -> Bool {
        typed < deleted.count && deleted[typed] == key
    }

    /// `key` types the next deleted letter again (the first one when a ⌫ took the first key
    /// back), so the typist is typing the word's own keys: what a fresh engine makes of the
    /// restored word and the deleted letters typed again ("defender␣⌫⌫⌫er" → "defender", not
    /// "đển"). nil: the word is not keys.
    public func retyping(_ key: Unicode.Scalar, options: EngineOptions) -> Word? {
        guard word.allSatisfy({ $0.isASCII }) else { return nil }
        var again = VietEngine(options: options)
        var target: [Unicode.Scalar] = []
        for key in word + deleted.prefix(typed) + [key] {
            switch again.handle(key) {
            case .passThrough:
                target.append(key)
            case .replace(let deleteCount, let insert):
                guard deleteCount <= target.count else { return nil }
                target.removeLast(deleteCount)
                target.append(contentsOf: insert)
            }
        }
        guard again.isComposing, target.count <= TextBuffer.capacity else { return nil }
        return (again, target)
    }

    /// The key right after a ⌫ that took the first key back, when it neither goes on the
    /// remembered composition nor types the first deleted letter again: it goes as the first
    /// key after the ⌫ run would on the restored word ("defender␣⌫⌫⌫e⌫a" → "defenda", as
    /// "defender␣⌫⌫⌫a"). As there: the key joins the word as D20 seeds it, a word that is not
    /// Vietnamese takes the key unchanged, and a key that does not join (exception (a)
    /// included) or ends the word follows it; after an ending key the engine is empty.
    public func startingOver(with key: Unicode.Scalar, options: EngineOptions) -> Word {
        var next = VietEngine(options: options)
        if VietEngine.endsWord(key) { return (next, word + [key]) }
        guard next.seed(displayed: word) else {
            next.seedOverflow(shown: word.count)
            _ = next.handle(key)
            return (next, word + [key])
        }
        let lockedBefore = next.isSpellingLocked
        let action = next.handle(key)
        if next.joins(key, to: word, action: action, lockedBefore: lockedBefore) {
            var target = word + [key]
            if case .replace(let deleteCount, let insert) = action, deleteCount <= word.count {
                target = word.dropLast(deleteCount) + Array(insert)
            }
            return (next, target)
        }
        next.reset()
        _ = next.handle(key)
        return (next, word + next.shown)
    }
}

// MARK: - D20, a key typed right after a word already in the app

extension VietEngine {
    /// Tone and transform keys of the typing method (D20 applies to both): Telex and
    /// Telex đơn giản s f r x j z a e o w d (any case, D34), VNI digits.
    public static func isMarkKey(_ scalar: Unicode.Scalar, method: EngineOptions.InputMethod)
        -> Bool
    {
        let v = scalar.value
        switch method {
        case .vni:
            return v >= 0x30 && v <= 0x39
        case .telex, .simpleTelex:
            guard v < 0x80 else { return false }
            let lower = (v >= 0x41 && v <= 0x5A) ? v + 0x20 : v
            return "sfrxjzaeowd".unicodeScalars.contains { $0.value == lower }
        }
    }

    /// The engine's word is still a valid prefix (D30): not locked by spelling, and not past
    /// the longest syllable (D33: the engine tracks no letters, `lastShown` is nil).
    public var isValidPrefix: Bool { !isSpellingLocked && lastShown != nil }

    /// D20 exception (a): an upper-case key after a word that ends with a lower-case letter.
    public static func startsNewWord(_ key: Unicode.Scalar, after word: [Unicode.Scalar]) -> Bool {
        guard Character(key).isUppercase else { return false }
        var view = String.UnicodeScalarView()
        view.append(contentsOf: word)
        // The last character, not scalar: decomposed text ends with a mark.
        return String(view).last?.isLowercase == true
    }

    /// Whether `key`, which this engine just applied with `action` to the seeded `word`, belongs
    /// to it: D20 and its exceptions (a) and (c), D20 "Chữ cái gõ sát chữ có sẵn" for a letter.
    /// A word locked by spelling before the key is not Vietnamese and takes every key (exception
    /// (b), which wins over (a)).
    public func joins(
        _ key: Unicode.Scalar, to word: [Unicode.Scalar], action: Action, lockedBefore: Bool
    ) -> Bool {
        guard !lockedBefore else { return true }
        let isMark = VietEngine.isMarkKey(key, method: options.inputMethod)
        if VietEngine.startsNewWord(key, after: word) {
            // A mark key that changed the word added no letter.
            guard isMark, case .replace(let deleteCount, _) = action, deleteCount > 0 else {
                return false
            }
        }
        if isValidPrefix { return true }
        // (c): a mark key that was not applied starts a new word; a double key (D26) was.
        guard isMark, case .replace = action else { return false }
        return true
    }
}
