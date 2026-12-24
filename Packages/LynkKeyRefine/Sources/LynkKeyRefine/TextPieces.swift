import LynkKeyShared

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// A long text in pieces of whole sentences, corrected side by side: each takes about as long as
/// one sentence, and a sentence that has not changed is not asked about again.
enum TextPieces {
    /// Characters after which a piece is full.
    static let size = 160

    /// The pieces, which together are `text`.
    static func split(_ text: String) -> [String] {
        var pieces = [""]
        for sentence in sentences(of: text) {
            if pieces[pieces.count - 1].count >= size { pieces.append("") }
            pieces[pieces.count - 1] += sentence
        }
        return pieces.joined() == text ? pieces : [text]
    }

    /// The sentences of `text`, each with the space after it.
    private static func sentences(of text: String) -> [Substring] {
        #if canImport(Darwin)
            var sentences: [Substring] = []
            text.enumerateSubstrings(in: text.startIndex..., options: [.bySentences]) {
                _, _, place, _ in sentences.append(text[place])
            }
            return sentences
        #else
            // Foundation finds sentences only on Apple's systems.
            var sentences: [Substring] = []
            var start = text.startIndex
            for end in text.matches(of: /[.?!…]+["'”’)\]]*\s+|\n\s*/).map(\.range.upperBound) {
                sentences.append(text[start..<end])
                start = end
            }
            return start < text.endIndex ? sentences + [text[start...]] : sentences
        #endif
    }

    /// `answer` with the spaces and line breaks around `original`, which models drop or add.
    static func keepingOuterSpace(of original: String, in answer: String) -> String {
        let core = original.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !core.isEmpty else { return answer }
        let lead = String(original.prefix { $0.isWhitespace })
        let trail = String(original.reversed().prefix { $0.isWhitespace }.reversed())
        return lead + answer.trimmingCharacters(in: .whitespacesAndNewlines) + trail
    }
}
