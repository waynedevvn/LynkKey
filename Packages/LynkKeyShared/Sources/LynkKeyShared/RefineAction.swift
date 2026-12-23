import Foundation
import NaturalLanguage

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
    case translate(RefineLanguage)

    /// Vietnamese goes to English, anything else to Vietnamese.
    public static func defaultTranslation(of text: String) -> RefineAction {
        .translate(isVietnamese(text) ? .english : .vietnamese)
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
        return NLLanguageRecognizer.dominantLanguage(for: text) == .vietnamese
    }
}
