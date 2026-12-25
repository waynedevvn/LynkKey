// The word being typed, as letters (not keystrokes). Fixed capacity, no heap.

/// Values of `Word.origin`.
enum Origin {
    /// Typed letter, or a modifier put on it by a key.
    static let typed: UInt8 = 0
    /// "ư" produced by a lone Telex `w` (D23); a second `w` turns it back into w (D26).
    static let loneW: UInt8 = 1
    /// "ơ" whose horn was typed on the u before it (D35: Telex "uwo", "uwoi"); a horn key typed
    /// next is the one of its own, on the pair, instead of undoing (D26).
    static let movedHorn: UInt8 = 2
}

struct Word: Sendable, Equatable {
    /// Above `maxLetters` because consonant shortcuts (D21) add letters at a boundary.
    static let capacity = 16
    /// D33: the longest Vietnamese syllable ("nghiêng") has 7 letters.
    static let maxLetters = 7

    var base = SIMD16<UInt8>()
    var mod = SIMD16<UInt8>()
    var upper = SIMD16<UInt8>()
    /// Where a letter's modifier came from (`Origin`).
    var origin = SIMD16<UInt8>()
    var count = 0
    /// One tone per word; `tonePos` is the letter that shows it, or -1.
    var tone: UInt8 = Tone.none
    var tonePos = -1

    @inline(__always) func code(_ i: Int) -> UInt8 { Code.of(base: base[i], mod: mod[i]) }
    @inline(__always) func isVowel(_ i: Int) -> Bool { isVowelBase(base[i]) }

    @inline(__always)
    mutating func append(base b: UInt8, mod m: UInt8, upper u: Bool, origin o: UInt8 = Origin.typed)
    {
        precondition(count < Word.capacity, "Word overflow")
        base[count] = b
        mod[count] = m
        upper[count] = u ? 1 : 0
        origin[count] = o
        count += 1
    }

    mutating func removeLast() {
        guard count > 0 else { return }
        count -= 1
        base[count] = 0
        mod[count] = 0
        upper[count] = 0
        origin[count] = 0
        if tonePos == count {
            tone = Tone.none
            tonePos = -1
        }
    }

    var hasVowel: Bool {
        var i = 0
        while i < count {
            if isVowel(i) { return true }
            i += 1
        }
        return false
    }

    /// The vowel cluster that can carry the tone, as a half-open range; empty when
    /// there is none.
    ///
    /// The `u` of "qu" and the `i` of "gi" before another vowel belong to the initial
    /// ("giá", but "gì"). A bare "qu" holds a tone until the next vowel takes it (D31:
    /// "qusa" → "quá").
    func nucleus() -> (start: Int, end: Int) {
        var v = 0
        while v < count && !isVowel(v) { v += 1 }
        if v == count { return (count, count) }
        var s = v
        if v == 1 && code(0) == Ch.q && base[1] == Ch.u && count > 2 {
            s = 2
        } else if v == 1 && code(0) == Ch.g && base[1] == Ch.i && count > 2 && isVowel(2) {
            s = 2
        }
        var e = s
        while e < count && isVowel(e) { e += 1 }
        return (s, e)
    }

    /// Puts `tone` on the vowel Vietnamese orthography gives it (D15 modern or classic):
    /// 1. A vowel with a diacritic (ă â ê ô ơ ư): the last such vowel ("người").
    /// 2. One vowel: on it. Three vowels: the middle one ("hoài").
    /// 3. Two vowels followed by a final consonant: the second ("hoàng").
    /// 4. Two vowels, open syllable: "oa", "oe", "uy" take the second in modern style
    ///    ("hoà") and the first in classic style ("hòa"); "oo" the second; others the
    ///    first ("mùa").
    mutating func placeTone(modern: Bool) {
        if tone == Tone.none {
            tonePos = -1
            return
        }
        let (s, e) = nucleus()
        if s >= e {
            tone = Tone.none
            tonePos = -1
            return
        }
        var lastModified = -1
        var i = s
        while i < e {
            if mod[i] != Mod.none { lastModified = i }
            i += 1
        }
        if lastModified >= 0 {
            tonePos = lastModified
            return
        }
        let length = e - s
        if length == 1 {
            tonePos = s
            return
        }
        if length >= 3 {
            tonePos = s + 1
            return
        }
        if e < count {
            tonePos = s + 1
            return
        }
        let b0 = base[s]
        let b1 = base[s + 1]
        if (b0 == Ch.o && (b1 == Ch.a || b1 == Ch.e)) || (b0 == Ch.u && b1 == Ch.y) {
            tonePos = modern ? s + 1 : s
        } else if b0 == Ch.o && b1 == Ch.o {
            tonePos = s + 1
        } else {
            tonePos = s
        }
    }

    /// D35: "uơ" or "ưo" followed by another letter becomes "ươ" ("đuơc" → "đươc");
    /// ending the word, both are "uơ" ("thuở"). An "ư" from a lone `w` is not a typed u,
    /// so "two" keeps its letters.
    mutating func normalizeHornedUO() {
        let (s, e) = nucleus()
        var i = s
        while i + 1 < e {
            if base[i] == Ch.u && base[i + 1] == Ch.o {
                let uHook = mod[i] == Mod.hook
                let oHook = mod[i + 1] == Mod.hook
                if i + 2 < count {
                    if uHook && mod[i + 1] == Mod.none {
                        mod[i + 1] = Mod.hook
                        origin[i + 1] = Origin.movedHorn
                    } else if mod[i] == Mod.none && oHook {
                        mod[i] = Mod.hook
                    }
                } else if uHook && mod[i + 1] == Mod.none && origin[i] != Origin.loneW {
                    mod[i] = Mod.none
                    mod[i + 1] = Mod.hook
                    origin[i + 1] = Origin.movedHorn
                }
            }
            i += 1
        }
    }

    /// The word with consonant shortcuts applied (D21): f → ph, j → gi (g before i) and,
    /// in VNI only, w → qu (D23) at the start; g → ng, h → nh, k → ch at the end after a
    /// vowel. `changed` is false when nothing applies.
    ///
    /// An added initial letter is uppercase only if the shortcut letter and the next
    /// one are ("Fan" → "Phan"); a final shortcut copies its own case.
    func expandedShortcuts(vni: Bool) -> (word: Word, changed: Bool) {
        var out = Word()
        out.tone = tone
        var changed = false
        var shift = 0
        var i = 0
        if count > 0 && mod[0] == Mod.none
            && (base[0] == Ch.f || base[0] == Ch.j || (vni && base[0] == Ch.w))
        {
            let up = upper[0] == 1
            let secondUp = up && (count > 1 ? upper[1] == 1 : true)
            if base[0] == Ch.f {
                out.append(base: Ch.p, mod: Mod.none, upper: up)
                out.append(base: Ch.h, mod: Mod.none, upper: secondUp)
                shift = 1
            } else if base[0] == Ch.w {
                out.append(base: Ch.q, mod: Mod.none, upper: up)
                out.append(base: Ch.u, mod: Mod.none, upper: secondUp)
                shift = 1
            } else if count > 1 && base[1] == Ch.i {
                out.append(base: Ch.g, mod: Mod.none, upper: up)
            } else {
                out.append(base: Ch.g, mod: Mod.none, upper: up)
                out.append(base: Ch.i, mod: Mod.none, upper: secondUp)
                shift = 1
            }
            changed = true
            i = 1
        }
        let last = count - 1
        while i < count {
            if i == last && i >= 1 && isVowel(i - 1) && mod[i] == Mod.none
                && (base[i] == Ch.g || base[i] == Ch.h || base[i] == Ch.k)
            {
                let up = upper[i] == 1
                if base[i] == Ch.k {
                    out.append(base: Ch.c, mod: Mod.none, upper: up)
                    out.append(base: Ch.h, mod: Mod.none, upper: up)
                } else {
                    out.append(base: Ch.n, mod: Mod.none, upper: up)
                    out.append(base: base[i], mod: Mod.none, upper: up)
                }
                changed = true
            } else {
                out.append(base: base[i], mod: mod[i], upper: upper[i] == 1, origin: origin[i])
            }
            i += 1
        }
        out.tonePos = tonePos >= 0 ? tonePos + shift : -1
        return (out, changed)
    }
}
