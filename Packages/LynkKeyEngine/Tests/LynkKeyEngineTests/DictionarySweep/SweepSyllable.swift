// A dictionary syllable read as letters, and the keys people type for it (D28), written
// from Vietnamese spelling without calling the engine (D10).
import Foundation
import LynkKeyEngine

enum SweepMod: Equatable, Sendable { case none, hat, breve, horn, stroke }

/// Tones in VNI digit order (1 sắc … 5 nặng).
enum SweepTone: Int, Equatable, Sendable {
    case none = 0
    case acute, grave, hook, tilde, dot
}

enum SweepCase: String, CaseIterable, Sendable {
    case lower, capitalized, allCaps
}

/// Where the modifier and tone keys go (D28).
enum KeyOrder: String, CaseIterable, Sendable {
    /// Modifier right after its letter, tone key at the end: "vieetj".
    case inlineToneEnd = "inline/tone-end"
    /// Modifier right after its letter, tone key right after the vowel carrying it: "vieejt".
    case inlineToneAfterVowel = "inline/tone-on-vowel"
    /// Vowel modifiers after the vowel group, before the final consonant; Telex dd and
    /// VNI 9 stay inline; tone key at the end: "nguoiwf", "dduowcj".
    case groupToneEnd = "after-vowels/tone-end"
    /// Every modifier after the last letter, then the tone key: "tuongwf", "dinhd".
    case wordEndToneEnd = "word-end/tone-end"
}

struct SweepLetter: Equatable, Sendable {
    /// Lowercase ASCII letter.
    var base: Unicode.Scalar
    var mod: SweepMod
    var isVowel: Bool { "aeiouy".unicodeScalars.contains(base) }
}

struct SweepSyllable: Equatable, Sendable {
    var letters: [SweepLetter] = []
    var tone: SweepTone = .none
    /// The letter the source text put the tone on, -1 for none.
    var sourceToneIndex = -1

    /// Nil unless `text` is one syllable of Vietnamese letters (any case, NFC or NFD).
    static func parse(_ text: some StringProtocol) -> SweepSyllable? {
        var s = SweepSyllable()
        for ch in String(text).lowercased().decomposedStringWithCanonicalMapping.unicodeScalars {
            switch ch.value {
            case 0x302, 0x306, 0x31B:
                guard let last = s.letters.indices.last, s.letters[last].mod == .none else {
                    return nil
                }
                let mod: SweepMod = ch.value == 0x302 ? .hat : ch.value == 0x306 ? .breve : .horn
                let fits: Bool
                switch mod {
                case .hat: fits = "aeo".unicodeScalars.contains(s.letters[last].base)
                case .breve: fits = s.letters[last].base == "a"
                default: fits = "ou".unicodeScalars.contains(s.letters[last].base)
                }
                guard fits else { return nil }
                s.letters[last].mod = mod
            case 0x300, 0x301, 0x303, 0x309, 0x323:
                guard let last = s.letters.indices.last, s.tone == .none, s.letters[last].isVowel
                else { return nil }
                s.tone = [0x301: .acute, 0x300: .grave, 0x309: .hook, 0x303: .tilde, 0x323: .dot][
                    ch.value]!
                s.sourceToneIndex = last
            case 0x111: s.letters.append(SweepLetter(base: "d", mod: .stroke))
            case 0x61...0x7A: s.letters.append(SweepLetter(base: ch, mod: .none))
            default: return nil
            }
        }
        return s.letters.isEmpty ? nil : s
    }

    /// Letters of the initial consonant, counting the u of "qu" and the i of "gi" when a
    /// vowel follows it ("gia", but "gì").
    var initialCount: Int {
        var v = 0
        while v < letters.count && !letters[v].isVowel { v += 1 }
        if v == 1 && letters[0].base == "q" && letters.count > 2 && letters[1].base == "u"
            && letters[1].mod == .none
        {
            return 2
        }
        if v == 1 && letters[0].base == "g" && letters.count > 2 && letters[1].base == "i"
            && letters[1].mod == .none && letters[2].isVowel
        {
            return 2
        }
        return v
    }

    /// The vowels that can carry the tone.
    var nucleus: Range<Int> {
        let s = initialCount
        var e = s
        while e < letters.count && letters[e].isVowel { e += 1 }
        return s..<e
    }

    /// The letter that carries the tone by Vietnamese spelling; classic puts it on the
    /// first vowel of open "oa", "oe", "uy" ("hòa"), modern on the second ("hoà", D15).
    func toneIndex(_ placement: EngineOptions.TonePlacement) -> Int {
        guard tone != .none else { return -1 }
        let n = nucleus
        guard !n.isEmpty else { return -1 }
        if let marked = n.last(where: { letters[$0].mod != .none }) { return marked }
        if n.count == 1 { return n.lowerBound }
        if n.count >= 3 { return n.lowerBound + 1 }
        if n.upperBound < letters.count { return n.lowerBound + 1 }
        let pair = String(
            String.UnicodeScalarView([letters[n.lowerBound].base, letters[n.lowerBound + 1].base]))
        if pair == "oa" || pair == "oe" || pair == "uy" {
            return placement == .modern ? n.lowerBound + 1 : n.lowerBound
        }
        return n.lowerBound
    }

    /// Whether the source text put the tone where `placement` does.
    func sourceToneMatches(_ placement: EngineOptions.TonePlacement) -> Bool {
        sourceToneIndex == toneIndex(placement)
    }

    /// The syllable as NFC text with the tone where `placement` puts it.
    func text(_ placement: EngineOptions.TonePlacement, _ letterCase: SweepCase) -> String {
        let toneAt = toneIndex(placement)
        var view = String.UnicodeScalarView()
        for (i, l) in letters.enumerated() {
            if l.mod == .stroke {
                view.append("đ")
            } else {
                view.append(l.base)
                switch l.mod {
                case .hat: view.append("\u{302}")
                case .breve: view.append("\u{306}")
                case .horn: view.append("\u{31B}")
                default: break
                }
            }
            if i == toneAt {
                view.append(
                    ["", "\u{301}", "\u{300}", "\u{309}", "\u{303}", "\u{323}"][tone.rawValue]
                        .unicodeScalars.first!)
            }
        }
        let lower = String(view).precomposedStringWithCanonicalMapping
        switch letterCase {
        case .lower: return lower
        case .allCaps: return lower.uppercased().precomposedStringWithCanonicalMapping
        case .capitalized:
            return (lower.prefix(1).uppercased() + lower.dropFirst())
                .precomposedStringWithCanonicalMapping
        }
    }

    /// Letters after the initial, without the tone: the rhyme failures are grouped by.
    var rhyme: String {
        var copy = self
        copy.letters.removeFirst(initialCount)
        copy.tone = .none
        return copy.letters.isEmpty ? "-" : copy.text(.modern, .lower)
    }

    var initial: String {
        var copy = self
        copy.letters.removeLast(letters.count - initialCount)
        copy.tone = .none
        return copy.letters.isEmpty ? "-" : copy.text(.modern, .lower)
    }
}

enum SweepKeys {
    typealias Method = EngineOptions.InputMethod

    static func modKey(_ l: SweepLetter, _ method: Method) -> Unicode.Scalar {
        if method == .vni {
            switch l.mod {
            case .hat: return "6"
            case .horn: return "7"
            case .breve: return "8"
            case .stroke: return "9"
            case .none: return "0"
            }
        }
        switch l.mod {
        case .hat: return l.base
        case .breve, .horn: return "w"
        case .stroke: return "d"
        case .none: return "z"
        }
    }

    static func toneKey(_ tone: SweepTone, _ method: Method) -> Unicode.Scalar {
        if method == .vni { return Unicode.Scalar(UInt8(0x30 + tone.rawValue)) }
        return ["z", "s", "f", "r", "x", "j"][tone.rawValue]
    }

    /// Keys for `s` typed in `order`, with the case of `letterCase` (D34: the first key
    /// sets the case of a letter, so "Capitalized" upper-cases the first key only).
    static func keys(
        _ s: SweepSyllable, _ order: KeyOrder, _ method: Method,
        _ placement: EngineOptions.TonePlacement, _ letterCase: SweepCase = .lower
    ) -> [Unicode.Scalar] {
        let telex = method != .vni
        let nucleus = s.nucleus
        let toneAt = s.toneIndex(placement)
        var keys: [Unicode.Scalar] = []
        var deferred: [Unicode.Scalar] = []
        func flushDeferred() {
            keys += deferred
            deferred = []
        }

        for (i, l) in s.letters.enumerated() {
            keys.append(l.base)
            // Telex "oo" with no circumflex: a third o undoes the circumflex without the
            // D26 lock ("xooong" → "xoong").
            if telex && l.base == "o" && l.mod == .none && i > 0 && s.letters[i - 1] == l
                && nucleus.contains(i - 1)
            {
                keys.append("o")
            }
            if l.mod != .none {
                let key = modKey(l, method)
                // One horn key covers an "ươ" pair typed after the vowels (D35).
                let pairedHorn = l.mod == .horn && i > 0 && s.letters[i - 1].mod == .horn
                switch order {
                case .inlineToneEnd, .inlineToneAfterVowel:
                    keys.append(key)
                case .groupToneEnd:
                    if l.mod == .stroke {
                        keys.append(key)
                    } else if !pairedHorn {
                        deferred.append(key)
                    }
                case .wordEndToneEnd:
                    if !pairedHorn { deferred.append(key) }
                }
            }
            if order == .inlineToneAfterVowel && i == toneAt {
                keys.append(toneKey(s.tone, method))
            }
            if order == .groupToneEnd && i == nucleus.upperBound - 1 { flushDeferred() }
        }
        flushDeferred()
        if s.tone != .none && order != .inlineToneAfterVowel {
            keys.append(toneKey(s.tone, method))
        }
        switch letterCase {
        case .lower: break
        case .capitalized: keys[0] = upper(keys[0])
        case .allCaps: keys = keys.map(upper)
        }
        return keys
    }

    static func upper(_ k: Unicode.Scalar) -> Unicode.Scalar {
        k.value >= 0x61 && k.value <= 0x7A ? Unicode.Scalar(k.value - 0x20)! : k
    }
}
