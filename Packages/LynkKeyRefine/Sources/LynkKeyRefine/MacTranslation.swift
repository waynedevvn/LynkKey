import LynkKeyShared

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

#if canImport(NaturalLanguage)
    import NaturalLanguage
#endif
#if canImport(Translation)
    import Translation
#endif

/// The translator of macOS: free, on this Mac, in the languages the user has downloaded. It
/// translates and tells nothing more about a text.
public enum MacTranslation {
    public enum State: Sendable {
        case ready
        /// macOS can translate between the two once the user has downloaded them.
        case needsDownload
        case unavailable
    }

    /// The language of `text`, for the translator.
    public static func language(of text: String) -> Locale.Language? {
        #if canImport(NaturalLanguage)
            NLLanguageRecognizer.dominantLanguage(for: text).map { .init(identifier: $0.rawValue) }
        #else
            nil
        #endif
    }

    public static func state(for text: String, to language: RefineLanguage) async -> State {
        #if canImport(Translation)
            if #available(macOS 26, *), let source = self.language(of: text) {
                switch await LanguageAvailability().status(from: source, to: language.locale) {
                case .installed: return .ready
                case .supported: return .needsDownload
                default: return .unavailable
                }
            }
        #endif
        return .unavailable
    }

    static func translate(
        _ text: String, to language: RefineLanguage
    ) async throws(RefineError) -> String {
        #if canImport(Translation)
            if #available(macOS 26, *), let source = self.language(of: text) {
                guard await state(for: text, to: language) == .ready else { throw .noService }
                do {
                    return try await TranslationSession(
                        installedSource: source, target: language.locale
                    ).translate(text).targetText
                } catch {
                    throw Task.isCancelled ? .cancelled : .failed
                }
            }
        #endif
        throw .noService
    }
}

#if canImport(Translation)
    extension RefineLanguage {
        public var locale: Locale.Language {
            .init(identifier: self == .vietnamese ? "vi" : "en")
        }
    }
#endif
