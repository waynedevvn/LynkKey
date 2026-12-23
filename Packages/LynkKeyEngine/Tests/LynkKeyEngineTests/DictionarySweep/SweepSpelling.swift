// Standard spelling of one syllable (D31), written for the sweep from the spelling rules
// rather than from the engine, to sort list entries that are not Vietnamese spelling
// (class C) from engine failures. It shares the rhyme inventory of standard spelling with
// the engine, so it cannot find a rhyme the engine's table lacks or adds.
import Foundation

enum SweepSpelling {
    static let rhymes: Set<String> = Set(
        """
        a ac ach ai am an ang anh ao ap at au ay
        ăc ăm ăn ăng ăp ăt
        âc âm ân âng âp ât âu ây
        e ec em en eng eo ep et
        ê êch êm ên ênh êp êt êu
        i ia ich im in inh ip it iu iêc iêm iên iêng iêp iêt iêu
        y yêm yên yêng yêt yêu
        o oc oi om on ong op ot ooc oong
        oa oac oach oai oam oan oang oanh oao oap oat oay oăc oăm oăn oăng oăt
        oe oen oeo oet
        ô ôc ôi ôm ôn ông ôp ôt
        ơ ơi ơm ơn ơp ơt
        u ua uc ui um un ung up ut uân uâng uât uây uê uêch uênh uêu
        uôc uôi uôm uôn uông uôt uơ uy uya uych uyên uyêt uynh uyp uyt uyu
        ư ưa ưc ưi ưm ưng ưt ưu ươc ươi ươm ươn ương ươp ươt ươu
        """.split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init))

    static let initials: Set<String> = Set(
        "b c ch d đ g gh h k kh kr l m n ng ngh nh p ph r s t th tr v x".split(separator: " ").map(
            String.init))

    /// Nil when `s` is standard spelling, otherwise why it is not.
    static func violation(_ s: SweepSyllable) -> String? {
        let letters = s.letters.map { l -> String in
            var one = SweepSyllable()
            one.letters = [l]
            return one.text(.modern, .lower)
        }
        // D31 "Chữ cái đứng một mình".
        if letters.count == 1 && ["ă", "â", "đ"].contains(letters[0]) { return nil }
        guard let v = s.letters.firstIndex(where: \.isVowel) else { return "no vowel" }
        let initial = letters[..<v].joined()
        var rest = letters[v...].joined()
        let restLetters = Array(letters[v...])

        var candidates: [String] = []
        var initialKind = initial
        switch initial {
        case "q":
            guard rest.hasPrefix("u"), rest.count > 1 else { return "q without u + vowel" }
            rest.removeFirst()
            guard let f = rest.first, !"uưi".contains(f), rest != "o" else { return "qu + \(rest)" }
            candidates = [rest, "u" + rest]
            initialKind = "qu"
        case "g"
        where restLetters.first == "i" && restLetters.count > 1
            && SweepSyllable.parse(restLetters[1])?.letters.first?.isVowel == true:
            rest.removeFirst()
            guard rest.first != "i" else { return "gi + i" }
            candidates = [rest, "i" + rest]
            initialKind = "gi"
        case "g" where restLetters.first == "i":
            // "gì", "gìn": the i of "gi" is also the rhyme's vowel.
            candidates = [rest]
            initialKind = "gi"
        default:
            guard initial.isEmpty || initials.contains(initial) else { return "initial \(initial)" }
            candidates = [rest]
        }
        let finalK = rest.hasSuffix("k") && rest.dropLast().hasSuffix("ă")
        if finalK { candidates = candidates.map { String($0.dropLast()) + "c" } }
        guard let rhyme = candidates.first(where: { rhymes.contains($0) }) else {
            return "rhyme \(rest)"
        }

        let first = rhyme.first!
        let front = "eêiy".contains(first)
        switch initialKind {
        case "c", "g", "ng": if front { return "\(initialKind) before \(first)" }
        case "gh", "ngh": if !"eêi".contains(first) { return "\(initialKind) before \(first)" }
        default: break
        }
        if initialKind == "c"
            && ["oa", "oă", "oe", "uy", "uê", "uâ"].contains(where: rhyme.hasPrefix)
        {
            return "c before \(rhyme.prefix(2))"
        }
        if rhyme.hasPrefix("iê") && initial.isEmpty { return "iê without initial" }
        if rhyme.hasPrefix("yê") && !initial.isEmpty && initialKind != "qu" {
            return "yê after a consonant"
        }
        let stop = ["p", "t", "c", "ch"].contains(where: rhyme.hasSuffix)
        if stop && s.tone != .acute && s.tone != .dot { return "stop final with tone \(s.tone)" }
        return nil
    }
}
