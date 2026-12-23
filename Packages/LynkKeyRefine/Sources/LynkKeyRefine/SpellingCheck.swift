import AppKit

/// Finds misspelled words in text that mixes Vietnamese and English, on this Mac only (D46).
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
    @MainActor
    public static func mistakes(in text: String) -> [Mistake] {
        let english = misspelled(text, "en")
        let vietnameseText = text.unicodeScalars.contains(where: isVietnamese)
        return misspelled(text, "vi").compactMap { range in
            let word = (text as NSString).substring(with: range)
            guard !isStretched(word) else { return nil }
            let marked = word.unicodeScalars.contains(where: isVietnamese)
            if marked {
                guard word.first?.isUppercase != true else { return nil }
            } else {
                guard english.contains(range) else { return nil }
            }
            let languages = marked ? ["vi"] : vietnameseText ? ["vi", "en"] : ["en"]
            for language in languages {
                let guesses =
                    checker.guesses(
                        forWordRange: range, in: text, language: language,
                        inSpellDocumentWithTag: 0) ?? []
                let mixedUp = language == "vi" ? mixUps(word).first(where: isVietnameseWord) : nil
                if let best = mixedUp ?? guesses.first {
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
    @MainActor
    public static func answer(for text: String, caret: Int?) -> RefineAnswer {
        let fixed = NSMutableString(string: text)
        for mistake in mistakes(in: text).reversed()
        where caret != mistake.range.location + mistake.range.length {
            fixed.replaceCharacters(in: mistake.range, with: mistake.suggestion)
        }
        return RefineAnswer(text: fixed as String)
    }

    @MainActor private static var checker: NSSpellChecker { .shared }

    @MainActor
    private static func misspelled(_ text: String, _ language: String) -> [NSRange] {
        let length = text.utf16.count
        var found: [NSRange] = []
        var start = 0
        while start < length {
            let range = checker.checkSpelling(
                of: text, startingAt: start, language: language, wrap: false,
                inSpellDocumentWithTag: 0, wordCount: nil)
            guard range.length > 0, range.location >= start else { break }
            found.append(range)
            start = range.location + range.length
        }
        return found
    }

    /// The words a Vietnamese writer mixes `word` up with, the commonest first: hỏi for ngã, then
    /// first letters that sound alike in some region. The order of the dictionary's own guesses
    /// differs between macOS versions.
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

    @MainActor
    private static func isVietnameseWord(_ word: String) -> Bool {
        misspelled(word, "vi").isEmpty
    }

    private static func swappingHoiAndNga(_ word: String) -> String {
        let (hoi, nga) = (Unicode.Scalar(0x0309 as UInt16)!, Unicode.Scalar(0x0303 as UInt16)!)
        var swapped = String.UnicodeScalarView()
        for scalar in word.decomposedStringWithCanonicalMapping.unicodeScalars {
            swapped.append(scalar == hoi ? nga : scalar == nga ? hoi : scalar)
        }
        return String(swapped).precomposedStringWithCanonicalMapping
    }

    /// Any letter past ASCII: Vietnamese marks, đ, and combining marks.
    private static func isVietnamese(_ scalar: Unicode.Scalar) -> Bool {
        !scalar.isASCII && (scalar.properties.isAlphabetic || scalar.properties.isDiacritic)
    }
}
