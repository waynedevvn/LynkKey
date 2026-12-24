import AppKit

/// The dictionaries of macOS. They belong to the main thread, where everything here is called.
struct SystemDictionary: SpellingDictionary {
    func misspelled(in text: String, _ language: SpellingLanguage) -> [NSRange] {
        MainActor.assumeIsolated {
            let length = text.utf16.count
            var found: [NSRange] = []
            var start = 0
            while start < length {
                let range = NSSpellChecker.shared.checkSpelling(
                    of: text, startingAt: start, language: language.rawValue, wrap: false,
                    inSpellDocumentWithTag: 0, wordCount: nil)
                guard range.length > 0, range.location >= start else { break }
                found.append(range)
                start = range.location + range.length
            }
            return found
        }
    }

    func guesses(for range: NSRange, in text: String, _ language: SpellingLanguage) -> [String] {
        MainActor.assumeIsolated {
            NSSpellChecker.shared.guesses(
                forWordRange: range, in: text, language: language.rawValue,
                inSpellDocumentWithTag: 0) ?? []
        }
    }

    func has(_ word: String, _ language: SpellingLanguage) -> Bool {
        misspelled(in: word, language).isEmpty
    }
}

extension SpellingCheck {
    /// `mistakes(in:using:)` with the dictionaries of macOS.
    @MainActor
    public static func mistakes(in text: String) -> [Mistake] {
        mistakes(in: text, using: SystemDictionary())
    }

    @MainActor
    public static func answer(for text: String, caret: Int?) -> RefineAnswer {
        answer(for: text, caret: caret, using: SystemDictionary())
    }
}
