#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// What Discord tells of a mention, a channel or an emoji of its own in the message being written:
/// a code such as `<@123456789012345678>` where the user sees a name. Text put over the code takes
/// the mention away, so what is written around it is changed and the code is not.
public enum ChatTokens {
    /// One stretch of a text to replace; the range counts in UTF-16 units, once the edits before it
    /// are made.
    public struct Edit: Equatable, Sendable {
        public var range: NSRange
        public var text: String

        public init(range: NSRange, text: String) {
            self.range = range
            self.text = text
        }
    }

    /// `text` as a person can read it; the name is not known.
    public static func shown(_ text: String) -> String {
        let (words, tokens) = split(text)
        return zip(words, tokens.map(short) + [""]).map { $0 + $1 }.joined()
    }

    /// Whether `new` has the codes of `old`, in the same order.
    public static func areKept(from old: String, in new: String) -> Bool {
        split(old).tokens == split(new).tokens
    }

    /// Makes `old` into `new` around the codes; nil when there are none, or not the same ones. The
    /// last edit is at the end of the text where it can be, as the caret stays there.
    public static func edits(from old: String, to new: String) -> [Edit]? {
        let (before, after) = (split(old), split(new))
        guard !before.tokens.isEmpty, before.tokens == after.tokens else { return nil }
        var edits: [Edit] = []
        var place = 0
        for (index, (was, now)) in zip(before.words, after.words).enumerated() {
            let isLast = index == before.tokens.count
            if was != now || (isLast && !edits.isEmpty && !now.isEmpty) {
                edits.append(
                    Edit(range: NSRange(location: place, length: was.utf16.count), text: now))
            }
            place += now.utf16.count
            if !isLast { place += before.tokens[index].utf16.count }
        }
        return edits
    }

    /// The words around the codes, one more than there are codes.
    private static func split(_ text: String) -> (words: [String], tokens: [String]) {
        var (words, tokens): ([String], [String]) = ([], [])
        var start = text.startIndex
        for match in text.matches(of: /<(?:@[!&]?|#|a?:\w+:)\d{15,}>/) {
            words.append(String(text[start..<match.range.lowerBound]))
            tokens.append(String(text[match.range]))
            start = match.range.upperBound
        }
        return (words + [String(text[start...])], tokens)
    }

    private static func short(_ token: String) -> String {
        let parts = token.split(separator: ":")
        return parts.count == 3 ? ":\(parts[1]):" : token.contains("#") ? "#…" : "@…"
    }
}
