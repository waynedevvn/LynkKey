#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

#if canImport(NaturalLanguage)
    import NaturalLanguage
#endif

/// The two languages Lynk Key writes and translates between.
public enum RefineLanguage: String, Codable, Sendable {
    case vietnamese, english
}

/// What the user asks for one piece of text.
public enum RefineAction: Codable, Hashable, Sendable {
    /// Spelling, grammar and punctuation only.
    case correct
    case clarify
    case shorten
    case formal
    case friendly
    /// Fuller, with nothing invented.
    case expand
    /// As a person writes, not a machine.
    case natural
    case summarize
    case keyPoints
    /// The text says what to write: a note becomes the finished message.
    case compose
    case translate(RefineLanguage)
    /// What the user typed about the text, or about a text to write.
    case ask(String)
    /// An answer to `message`, which the user copied; `note` says what to answer, if anything.
    case reply(to: String, note: String)
    /// Other words for a short selection, one a line. Shown to choose from.
    case otherWords
    /// How a reader would take the text (`ReaderView`). Shown, never put in the text.
    case readerView

    /// The answer takes the place of the text by itself.
    public var replaces: Bool { self != .otherWords && self != .readerView }

    /// Vietnamese goes to English, anything else to Vietnamese.
    public static func defaultTranslation(of text: String) -> RefineAction {
        .translate(.toRead(text))
    }
}

extension RefineLanguage {
    /// Vietnamese is read in English, anything else in Vietnamese.
    public static func toRead(_ text: String) -> RefineLanguage {
        isVietnamese(text) ? .english : .vietnamese
    }

    /// The recognizer alone misses short Vietnamese mixed with English words, so a letter only
    /// Vietnamese has decides first.
    private static func isVietnamese(_ text: String) -> Bool {
        let composed = text.precomposedStringWithCanonicalMapping.lowercased().unicodeScalars
        if composed.contains(where: { scalar in
            switch scalar.value {
            case 0x103, 0x111, 0x1A1, 0x1B0, 0x1EA0...0x1EF9: true  // ă đ ơ ư, ạ to ỹ
            default: false
            }
        }) {
            return true
        }
        #if canImport(NaturalLanguage)
            return NLLanguageRecognizer.dominantLanguage(for: text) == .vietnamese
        #else
            return hasVietnameseWords(text)
        #endif
    }

    /// Where there is no recognizer: whether everyday words that only Vietnamese has, written with
    /// or without marks, are there twice, or once in a text of up to three words.
    static func hasVietnameseWords(_ text: String) -> Bool {
        let words = text.precomposedStringWithCanonicalMapping.lowercased()
            .split { !$0.isLetter }.map(String.init)
        let known = words.count {
            vietnameseWords.contains($0)
                || vietnameseWords.contains($0.withoutMarks)
        }
        return known >= (words.count > 3 ? 2 : 1)
    }

    private static let vietnameseWords: Set<String> = [
        "anh", "biet", "chua", "cua", "cung", "duoc", "em", "gui", "khong", "lam", "minh", "muon",
        "nay", "nguoi", "nha", "nhe", "nhieu", "nhu", "nhung", "phai", "roi", "thay", "toi", "vay",
        "viec", "vui", "xin",
        // Italian, Spanish or French has these without the marks.
        "còn", "mới", "nói", "với",
    ]
}
