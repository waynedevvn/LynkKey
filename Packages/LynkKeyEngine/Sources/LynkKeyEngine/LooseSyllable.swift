// D4 "Chữ đọc được": words outside standard spelling that keep their marks at the word end,
// because the typist asked for them ("vuwn" → "vưn").

extension Spelling {
    /// The word reads as a syllable: an initial of D31, vowels of the rhyme table and a final
    /// consonant, in any combination and with any tone. Vowels the table never closes ("ơi",
    /// "ưa") take no final here either, and those it never leaves open (ă, â, iê) need one.
    static func isLoose(_ w: Word, strokeTyped: Bool, allowZFWJ: Bool) -> Bool {
        let (start, end) = w.nucleus()
        guard start > 0, start <= 3, start < end, end - start <= 3, w.count - end <= 2
        else { return false }
        let initial = packed(w, start: 0, end: start)
        guard contains(initials, initial) || (allowZFWJ && contains(extraInitials, initial))
        else { return false }

        let vowels = packed(w, start: start, end: end)
        let final = packed(w, start: end, end: w.count)
        if final != 0 && !contains(finals, final) {
            // g and h stand for ng and nh in chats ("nhưg"), but "dawg" is English.
            let isShort = final == pack(Ch.g) || final == pack(Ch.h)
            guard
                strokeTyped && (isShort || final == pack(Ch.k))
                    || isShort && vowels != pack(Code.aBreve)
            else { return false }
        }

        let length = 8 * UInt32(end - start)
        for rhyme in rhymes where rhyme & ((UInt32(1) << length) - 1) == vowels {
            let next = UInt8(truncatingIfNeeded: rhyme >> length)
            if final == 0 ? next == 0 : next != 0 && !isVowelBase(Code.base(next)) { return true }
        }
        return false
    }

    private static let finals: [UInt32] = parse("c ch m n ng nh p t")

    private static func packed(_ w: Word, start: Int, end: Int) -> UInt32 {
        var out: UInt32 = 0
        for i in start..<end { out |= UInt32(w.code(i)) << (8 * UInt32(i - start)) }
        return out
    }
}

extension VietEngine {
    /// The word is a syllable of D31, or one that only reads as such whose marks were asked for:
    /// it keeps them when it ends.
    var keepsMarks: Bool { isStandard || isLoose }

    var isStandard: Bool {
        Spelling.check(word, .full, allowZFWJ: options.advanced == .allowZFWJ)
    }

    var isLoose: Bool {
        guard !lockedByDouble else { return false }
        let strokeTyped = startsWithTypedStroke
        return (strokeTyped || hasVowelMarkAskedFor)
            && Spelling.isLoose(
                word, strokeTyped: strokeTyped, allowZFWJ: options.advanced == .allowZFWJ)
    }

    /// The word with its tone where the final letter puts it, which a letter outside standard
    /// spelling no longer does while typing (classic "đòe" + "m" → "đoèm").
    var withTonePlaced: TextBuffer {
        var placed = word
        placed.placeTone(modern: modern)
        return render(placed)
    }

    /// The first two keys made the "đ" the word starts with, or it was there before them. No
    /// English word is written so.
    var startsWithTypedStroke: Bool {
        guard word.count > 0, word.base[0] == Ch.d, word.mod[0] == Mod.stroke,
            let first = rawLetter(0), first.base == Ch.d
        else { return false }
        if first.mod == Mod.stroke { return true }
        guard let second = rawLetter(1) else { return false }
        return second.base == Ch.d && second.mod == Mod.none || second.base == UInt8(ascii: "9")
    }

    /// A vowel carries ă, â, ê, ô, ơ or ư from keys that English words hardly ever have, or had it
    /// before the first of them (a word read from the app, or shortened by ⌫).
    private var hasVowelMarkAskedFor: Bool {
        for i in 0..<raw.length {
            guard let letter = rawLetter(i), isVowelBase(letter.base) else { continue }
            if letter.mod != Mod.none && shows(letter.base, letter.mod) { return true }
        }
        return options.inputMethod == .vni ? digitFollowsVowel : hookTyped || hatTyped
    }

    /// VNI: 6, 7 or 8 right after a vowel; "map8" and "top6" are codes.
    private var digitFollowsVowel: Bool {
        for i in 1..<max(raw.length, 1) {
            guard let digit = rawLetter(i)?.base, let before = rawLetter(i - 1) else { continue }
            if digit >= UInt8(ascii: "6"), digit <= UInt8(ascii: "8"), isVowelBase(before.base) {
                return true
            }
        }
        return false
    }

    /// Telex: a w that changed a letter, in a word with every vowel typed ("macaw" is "măc" with
    /// one gone). A w that is itself the "ư" counts only before a final m, n, ng or nh ("vwn") or
    /// with a second one for the "ơ" ("nwowc"), as "wp", "wc" and "twist" are typed for their w.
    private var hookTyped: Bool {
        var typedVowels = 0
        var hooks = 0
        for i in 0..<raw.length {
            guard let key = rawLetter(i) else { continue }
            if isVowelBase(key.base) { typedVowels += 1 }
            if key.base == Ch.w { hooks += 1 }
        }
        var shownVowels = 0
        var hooked = false
        for i in 0..<word.count where word.isVowel(i) {
            if word.origin[i] == Origin.loneW {
                guard i + 1 < word.count else { return false }
                let next = word.base[i + 1]
                guard next == Ch.n || next == UInt8(ascii: "m") || (next == Ch.o && hooks > 1)
                else { return false }
            } else {
                shownVowels += 1
            }
            if word.mod[i] == Mod.hook { hooked = true }
        }
        return hooked && typedVowels == shownVowels
    }

    /// Telex: "aa", or the "ee" and "oo" of "iê", "yê" and "uô". English has "ee" and "oo" alone
    /// ("meet", "root") and a vowel repeated later in the word ("data").
    private var hatTyped: Bool {
        for i in 2..<max(raw.length, 2) {
            guard let key = rawLetter(i), let before = rawLetter(i - 1),
                key.mod == Mod.none, before.mod == Mod.none, before.base == key.base,
                let first = rawLetter(i - 2)?.base, shows(key.base, Mod.hat)
            else { continue }
            switch key.base {
            case Ch.a: return true
            case Ch.e where first == Ch.i || first == Ch.y: return true
            case Ch.o where first == Ch.u: return true
            default: break
            }
        }
        return false
    }

    private func rawLetter(_ i: Int) -> LetterInfo? {
        i < raw.length ? Letters.decompose(raw.value(at: i)) : nil
    }

    /// The word has `base` with the mark `mod`.
    private func shows(_ base: UInt8, _ mod: UInt8) -> Bool {
        for i in 0..<word.count where word.base[i] == base && word.mod[i] == mod { return true }
        return false
    }
}
