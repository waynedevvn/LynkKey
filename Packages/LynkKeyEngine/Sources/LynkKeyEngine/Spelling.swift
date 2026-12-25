// Vietnamese syllable spelling (D31). Tables are Lynk Key's own, written from standard
// orthography (not copied from OpenKey, D10).

enum SpellMode {
    /// While typing (D30): the word can still become a valid syllable by adding
    /// letters, diacritics or a tone ("viet" passes).
    case prefix
    /// First key after `seed(displayed:)` (D20): like `prefix`, but the vowels keep the
    /// diacritics they have now, so "viet" + j is refused while "viet" + e → "viêt" passes.
    case seeded
    /// At a word boundary (D4, D21): a complete valid syllable.
    case full
    /// A complete syllable written without its marks and tone, as in a file name: "truong".
    case plain
}

enum Spelling {
    // MARK: Tables

    /// Initial consonants (D31), including "p" (pin, pa-tê), "dz" (xì dzách, dzô) and, for
    /// place names, "kr" (Krông Pắc). "gi" and "qu" are listed only so that prefix checks accept
    /// "g", "q"; they are parsed specially.
    static let initials: [UInt32] = parse(
        "b c ch d dz đ g gh gi h k kh kr l m n ng ngh nh p ph qu r s t th tr v x")
    /// Extra initials accepted with "Cho phép phụ âm z, f, w, j" (D22).
    static let extraInitials: [UInt32] = parse("f j w z")

    /// Rhymes (vowel cluster + final consonant), one line per main vowel or cluster.
    /// ă and â never end a syllable (D31) except as a one-letter word (`check`); the
    /// tone rule for finals p, t, c, ch is in `check`.
    static let rhymes: [UInt32] = parse(
        """
        a ac ach ai am an ang anh ao ap at au ay
        ăc ăm ăn ăng ăp ăt
        âc âm ân âng âp ât âu ây
        e ec em en eng eo ep et
        ê êch êm ên ênh êp êt êu
        i ia ich im in inh ip it iu
        iêc iêm iên iêng iêp iêt iêu
        y yêm yên yêng yêt yêu
        o oc oi om on ong op ot
        ooc oong
        oa oac oach oai oam oan oang oanh oao oap oat oay
        oăc oăm oăn oăng oăt
        oe oen oeo oet
        ô ôc ôi ôm ôn ông ôp ôt
        ơ ơi ơm ơn ơp ơt
        u ua uc ui um un ung up ut
        uân uâng uât uây
        uê uêch uênh uêu
        uôc uôi uôm uôn uông uôt
        uơ
        uy uya uych uyên uyêt uynh uyp uyt uyu
        ư ưa ưc ưi ưm ưng ưt ưu
        ươc ươi ươm ươn ương ươp ươt ươu
        """)

    /// Splits a whitespace-separated list into packed codes (one `Code` byte per letter,
    /// first letter in the low byte, at most 4 letters). Decodes UTF-8 by hand so the
    /// module needs no `String`.
    static func parse(_ text: StaticString) -> [UInt32] {
        var out: [UInt32] = []
        let p = text.utf8Start
        let n = text.utf8CodeUnitCount
        var i = 0
        var packed: UInt32 = 0
        var shift: UInt32 = 0
        while i <= n {
            var scalar: UInt32 = 0x20
            if i < n {
                let b0 = UInt32(p[i])
                if b0 >= 0xE0 {
                    scalar =
                        (b0 & 0x0F) << 12 | (UInt32(p[i + 1]) & 0x3F) << 6
                        | (UInt32(p[i + 2]) & 0x3F)
                    i += 3
                } else if b0 >= 0xC0 {
                    scalar = (b0 & 0x1F) << 6 | (UInt32(p[i + 1]) & 0x3F)
                    i += 2
                } else {
                    scalar = b0
                    i += 1
                }
            } else {
                i += 1
            }
            if scalar <= 0x20 {
                if shift > 0 { out.append(packed) }
                packed = 0
                shift = 0
                continue
            }
            guard let info = Letters.decompose(scalar), shift < 32 else {
                preconditionFailure("bad spelling table entry")
            }
            packed |= UInt32(Code.of(base: info.base, mod: info.mod)) << shift
            shift += 8
        }
        return out
    }

    // MARK: Checks

    /// D31 "Chữ viết tắt": the letters after which a later d still makes "đ" ("dcd" → "đc"). Not v
    /// or t: "DVD" and "DTD" are words. Two d in a row need no such list
    /// (`VietEngine.keepsTypedStroke`).
    static let beforeLateD: [UInt8] = Array("ckh".utf8)

    /// `w` is "đ" and one of those letters or, while typing, may become it with a later d.
    static func isAbbreviation(_ w: Word, _ mode: SpellMode) -> Bool {
        w.base[0] == Ch.d && w.mod[1] == Mod.none && w.tone == Tone.none
            && beforeLateD.contains(w.base[1]) && (w.mod[0] == Mod.stroke || mode != .full)
    }

    /// Whether `w` is acceptable in `mode`. `allowZFWJ` adds z, f, w, j as initials.
    static func check(_ w: Word, _ mode: SpellMode, allowZFWJ: Bool) -> Bool {
        let n = w.count
        if n == 0 { return mode != .full }
        // D31 "Chữ cái đứng một mình": a lone ă, â (any tone) or đ is kept ("Đ/c").
        if n == 1 && mode == .full {
            let c = w.code(0)
            if c == Code.aBreve || c == Code.aHat || c == Code.dStroke { return true }
        }
        if n == 2 && isAbbreviation(w, mode) { return true }
        var v = -1
        var i = 0
        while i < n {
            let b = w.base[i]
            if isDigit(b) { return false }
            if v < 0 && isVowelBase(b) { v = i }
            i += 1
        }
        if v < 0 {
            // Consonants only: may still grow into an initial ("n" → "ngh…").
            if mode == .full || mode == .plain { return false }
            return isInitialPrefix(w, allowZFWJ: allowZFWJ)
        }

        var rs = v  // first letter of the rhyme
        // Rhymes this initial cannot take (D31): iê needs an initial (else "yê"),
        // yê after a consonant needs the u of uyê/quyê, c never takes oa/oă/oe/uy/uê/uâ
        // (those are written with qu).
        var restrict: UInt8 = v == 0 ? Restrict.noInitial : Restrict.consonantInitial
        var glide: UInt8 = 0  // 'u' after q, 'i' after g, prepended when matching rhymes
        let c0 = w.code(0)
        var first: UInt8 = 0  // base of the first rhyme letter, for c/k/g/gh/ng/ngh rules
        if v == 1 && c0 == Ch.q {
            // q is always followed by u (D31).
            if w.base[1] != Ch.u || w.mod[1] != Mod.none { return false }
            if n == 2 { return mode != .full && mode != .plain }
            if !w.isVowel(2) { return false }
            rs = 2
            glide = Ch.u
            restrict = 0
            let fc = w.code(2)
            let fb = Code.base(fc)
            if fb == Ch.u || fb == Ch.i { return false }
            if fc == Ch.o && mode == .full { return false }
        } else if v == 1 && c0 == Ch.g && w.base[1] == Ch.i {
            if n > 2 && w.isVowel(2) {
                // "gi" + vowel: "gia", "giữa", "giết" (gi + iêt written "giêt").
                rs = 2
                glide = Ch.i
                if w.base[2] == Ch.i { return false }
            } else {
                // "gì", "gìn": g + i, the i of "gi" merged with the rhyme.
                rs = 1
            }
        } else if v > 0 {
            if v > 3 { return false }
            var packed: UInt32 = 0
            var k = 0
            while k < v {
                packed |= UInt32(w.code(k)) << (8 * UInt32(k))
                k += 1
            }
            if !contains(initials, packed) && !(allowZFWJ && contains(extraInitials, packed)) {
                return false
            }
            if packed == pack(Ch.c) { restrict |= Restrict.initialC }
            first = w.base[v]
            let frontVowel = first == Ch.e || first == Ch.i || first == Ch.y
            switch packed {
            case pack(Ch.c), pack(Ch.g), pack(Ch.n, Ch.g):
                // c, g, ng never before i, e, ê, y (g + i is the "gi" case above).
                if frontVowel { return false }
            case pack(Ch.g, Ch.h), pack(Ch.n, Ch.g, Ch.h):
                // gh, ngh only before i, e, ê. k may stand before any vowel for place
                // names (D31: Kon Tum, Bắc Kạn, Kơ Tu).
                if first != Ch.e && first != Ch.i { return false }
            default:
                break
            }
        }

        // Rhyme: vowels, then consonants, then nothing.
        var k = rs
        while k < n && w.isVowel(k) { k += 1 }
        let finalStart = k
        while k < n && !w.isVowel(k) { k += 1 }
        if k != n { return false }
        let length = n - rs
        if length > 4 { return false }
        // D31, place names: final k only after ă ("Đắk"), matched as "ăc". After other
        // vowels it would turn English words into syllables (ask → ák).
        let finalK =
            finalStart == n - 1 && w.code(finalStart) == Ch.k
            && finalStart >= 1
            && (w.code(finalStart - 1) == Code.aBreve
                || mode == .plain && w.code(finalStart - 1) == Ch.a)
        var packed: UInt32 = 0
        k = 0
        while k < length {
            let code = finalK && rs + k == finalStart ? Ch.c : w.code(rs + k)
            packed |= UInt32(code) << (8 * UInt32(k))
            k += 1
        }
        var ok = rhymeMatches(packed, length: length, mode: mode, restrict: restrict)
        if !ok && glide != 0 && length <= 3 {
            ok = rhymeMatches(
                UInt32(glide) | packed << 8, length: length + 1, mode: mode, restrict: 0)
        }
        if !ok { return false }

        // Stop finals p, t, c, ch take only sắc or nặng (D31).
        if finalStart < n {
            let fc = w.code(finalStart)
            if fc == Ch.p || fc == Ch.t || fc == Ch.c || fc == Ch.k {
                switch mode {
                case .full:
                    if w.tone != Tone.acute && w.tone != Tone.dot { return false }
                case .prefix, .seeded, .plain:
                    break  // The tone can still change before the word ends, or is not written.
                }
            }
        }
        return true
    }

    @inline(__always)
    static func pack(_ a: UInt8, _ b: UInt8 = 0, _ c: UInt8 = 0) -> UInt32 {
        UInt32(a) | UInt32(b) << 8 | UInt32(c) << 16
    }

    @inline(__always)
    static func contains(_ table: [UInt32], _ packed: UInt32) -> Bool {
        var i = 0
        while i < table.count {
            if table[i] == packed { return true }
            i += 1
        }
        return false
    }

    @inline(__always)
    static func entryLength(_ e: UInt32) -> Int {
        (32 - e.leadingZeroBitCount + 7) / 8
    }

    /// Consonant-only word: is it a prefix of some initial?
    static func isInitialPrefix(_ w: Word, allowZFWJ: Bool) -> Bool {
        let n = w.count
        if n > 3 { return false }
        var packed: UInt32 = 0
        var k = 0
        while k < n {
            packed |= UInt32(w.code(k)) << (8 * UInt32(k))
            k += 1
        }
        let mask: UInt32 = n >= 4 ? 0xFFFF_FFFF : (UInt32(1) << (8 * UInt32(n))) - 1
        var i = 0
        while i < initials.count {
            let e = initials[i]
            if entryLength(e) >= n && (e & mask) == packed { return true }
            i += 1
        }
        if allowZFWJ {
            i = 0
            while i < extraInitials.count {
                let e = extraInitials[i]
                if entryLength(e) >= n && (e & mask) == packed { return true }
                i += 1
            }
        }
        return false
    }

    enum Restrict {
        static let initialC: UInt8 = 1
        static let noInitial: UInt8 = 2
        static let consonantInitial: UInt8 = 4
    }

    /// Whether table rhyme `e` is ruled out by the initial (see `Restrict`).
    @inline(__always)
    static func excluded(_ e: UInt32, _ restrict: UInt8) -> Bool {
        if restrict == 0 { return false }
        let b0 = UInt8(truncatingIfNeeded: e)
        let b1 = UInt8(truncatingIfNeeded: e >> 8)
        if restrict & Restrict.initialC != 0 {
            if b0 == Ch.o && (b1 == Ch.a || b1 == Code.aBreve || b1 == Ch.e) { return true }
            if b0 == Ch.u && (b1 == Ch.y || b1 == Code.eHat || b1 == Code.aHat) { return true }
        }
        if restrict & Restrict.noInitial != 0 && b0 == Ch.i && b1 == Code.eHat { return true }
        if restrict & Restrict.consonantInitial != 0 && b0 == Ch.y && b1 == Code.eHat {
            return true
        }
        return false
    }

    static func rhymeMatches(_ packed: UInt32, length: Int, mode: SpellMode, restrict: UInt8)
        -> Bool
    {
        let mask: UInt32 = length >= 4 ? 0xFFFF_FFFF : (UInt32(1) << (8 * UInt32(length))) - 1
        var i = 0
        while i < rhymes.count {
            let e = rhymes[i]
            i += 1
            let el = entryLength(e)
            switch mode {
            case .full:
                if el == length && e == packed && !excluded(e, restrict) { return true }
            case .seeded:
                if el >= length && (e & mask) == packed && !excluded(e, restrict) { return true }
            case .plain:
                if el == length && compatiblePrefix(packed, e, length: length)
                    && !excluded(e, restrict)
                {
                    return true
                }
            case .prefix:
                if el >= length && compatiblePrefix(packed, e, length: length)
                    && !excluded(e, restrict)
                {
                    return true
                }
            }
        }
        return false
    }

    /// Typed letters are compatible with a table rhyme if each one is the same letter,
    /// or a plain vowel that a later key can still turn into the table's letter
    /// ("viet" is compatible with "iêt").
    @inline(__always)
    static func compatiblePrefix(_ typed: UInt32, _ entry: UInt32, length: Int) -> Bool {
        var k = 0
        while k < length {
            let shift = 8 * UInt32(k)
            let t = UInt8(truncatingIfNeeded: typed >> shift)
            let e = UInt8(truncatingIfNeeded: entry >> shift)
            if t != e {
                let plainVowel = t == Ch.a || t == Ch.e || t == Ch.o || t == Ch.u
                if !plainVowel || Code.base(e) != t { return false }
            }
            k += 1
        }
        return true
    }
}
