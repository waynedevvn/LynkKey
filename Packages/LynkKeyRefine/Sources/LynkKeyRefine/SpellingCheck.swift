import LynkKeyShared

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// The languages a word may be in.
public enum SpellingLanguage: String, Sendable {
    case vietnamese = "vi"
    case english = "en"
}

/// What a dictionary answers; `SpellingCheck` decides what is a mistake. Ranges are in UTF-16 units.
public protocol SpellingDictionary {
    /// The words of `text` that are not in the dictionary of `language`; empty when there is none, as
    /// nothing is known to be wrong then.
    func misspelled(in text: String, _ language: SpellingLanguage) -> [NSRange]
    /// What may be meant by the word at `range`, the likeliest first.
    func guesses(for range: NSRange, in text: String, _ language: SpellingLanguage) -> [String]
    func has(_ word: String, _ language: SpellingLanguage) -> Bool
}

/// Finds misspelled words in text that mixes Vietnamese and English, on this device only (D46).
public enum SpellingCheck {
    public struct Mistake: Equatable, Sendable {
        /// In UTF-16 units of the text checked.
        public var range: NSRange
        public var word: String
        public var suggestion: String

        public init(range: NSRange, word: String, suggestion: String) {
            self.range = range
            self.word = word
            self.suggestion = suggestion
        }
    }

    /// A word is wrong when neither language has it, so "fix cái bug" is fine. One with a
    /// Vietnamese mark is judged by Vietnamese alone: the English dictionary lets such words
    /// pass. A capitalized one with a mark is taken for a name (Đắk Lắk). A word without a
    /// suggestion is not reported.
    public static func mistakes(
        in text: String, using dictionary: some SpellingDictionary
    ) -> [Mistake] {
        let english = dictionary.misspelled(in: text, .english)
        let vietnameseText = hasMarks(text)
        return dictionary.misspelled(in: text, .vietnamese).compactMap { range in
            let word = text.at(range)
            guard !isStretched(word) else { return nil }
            let marked = hasMarks(word)
            if marked {
                guard word.first?.isUppercase != true else { return nil }
            } else {
                guard english.contains(range) else { return nil }
            }
            let languages: [SpellingLanguage] =
                marked ? [.vietnamese] : vietnameseText ? [.vietnamese, .english] : [.english]
            for language in languages {
                let mixedUp =
                    language == .vietnamese
                    ? mixUps(word).first { dictionary.has($0, .vietnamese) } : nil
                if let best = mixedUp
                    ?? dictionary.guesses(for: range, in: text, language).first
                {
                    return Mistake(range: range, word: word, suggestion: best)
                }
            }
            return nil
        }
    }

    /// Whether `word` ends in a letter written three times or more, as in chats ("chờiii"): it is
    /// meant that way.
    public static func isStretched(_ word: String) -> Bool {
        guard let last = word.lowercased().last, last.isLetter else { return false }
        return word.lowercased().reversed().prefix { $0 == last }.count >= 3
    }

    /// `text` with every mistake corrected, as an AI tool would answer.
    ///
    /// - Parameter caret: in UTF-16 units; the word that ends there may be unfinished and is
    ///   left alone.
    public static func answer(
        for text: String, caret: Int?, using dictionary: some SpellingDictionary
    ) -> RefineAnswer {
        var fixed = text
        for mistake in mistakes(in: text, using: dictionary).reversed()
        where caret != mistake.range.location + mistake.range.length {
            fixed.replace(mistake.range, with: mistake.suggestion)
        }
        return RefineAnswer(text: fixed)
    }

    /// The words a Vietnamese writer mixes `word` up with, the commonest first: hỏi for ngã, then
    /// first letters that sound alike in some region. The order of a dictionary's own guesses
    /// differs between versions of the system.
    static func mixUps(_ word: String) -> [String] {
        let tone = swappingHoiAndNga(word)
        let first = alike.flatMap { group in
            group.filter { word.hasPrefix($0) }.flatMap { written in
                group.filter { $0 != written }.map { $0 + word.dropFirst(written.count) }
            }
        }
        return (tone == word ? [] : [tone]) + first
    }

    private static let alike = [["s", "x"], ["ch", "tr"], ["gi", "d", "r"], ["l", "n"]]

    private static func swappingHoiAndNga(_ word: String) -> String {
        let (hoi, nga) = (Unicode.Scalar(0x0309 as UInt16)!, Unicode.Scalar(0x0303 as UInt16)!)
        var swapped = String.UnicodeScalarView()
        for scalar in word.decomposedStringWithCanonicalMapping.unicodeScalars {
            swapped.append(scalar == hoi ? nga : scalar == nga ? hoi : scalar)
        }
        return String(swapped).precomposedStringWithCanonicalMapping
    }

    /// Any letter past ASCII: Vietnamese marks, đ, and combining marks.
    static func hasMarks(_ text: String) -> Bool {
        text.unicodeScalars.contains {
            !$0.isASCII && ($0.properties.isAlphabetic || $0.properties.isDiacritic)
        }
    }
}
