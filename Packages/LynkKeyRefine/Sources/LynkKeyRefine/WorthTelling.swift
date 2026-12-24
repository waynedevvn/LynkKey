import LynkKeyShared

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// Which corrections of a text are worth stopping its writer for (D46).
public struct WorthTelling: Sendable {
    /// Of the caret, in UTF-16 units; nil when the user is not writing in the text.
    var caret: Int?
    /// The words no dictionary has.
    var misspelled: [NSRange]
    /// Right as the user writes them.
    var ownWords: [String]

    public init(caret: Int?, misspelled: [NSRange], ownWords: [String]) {
        self.caret = caret
        self.misspelled = misspelled
        self.ownWords = ownWords
    }

    /// - Parameter corrected: `text` as a dictionary or an AI tool corrected it.
    public func mistakes(in text: String, corrected: String) -> [Mistake] {
        TextChanges(from: text, to: corrected).mistakes.map { mistake in
            var mistake = mistake
            let place = NSRange(location: mistake.location, length: mistake.length)
            mistake.isSpelling = misspelled.contains { $0.overlaps(place) }
            return mistake
        }.filter { isWorthTelling($0, in: text) }
    }

    private func isWorthTelling(_ mistake: Mistake, in text: String) -> Bool {
        let end = text.utf16.count
        let (before, after) = (Self.words(mistake.before), Self.words(mistake.after))
        // Words or a full stop added at the end: the user is still writing there. One mark for
        // another, "." for "!", is taste.
        let addsAtEnd =
            mistake.location + mistake.length == end && mistake.after.hasPrefix(mistake.before)
        let isOwn = ownWords.contains { $0.lowercased() == mistake.before.lowercased() }
        // A capital or a comma: nothing to stop the writer for. "Fix Mistakes" does them.
        let isTaste = !mistake.isSpelling && before == after
        // The last word is still being written, and a word that ends a sentence softly is no
        // mistake.
        let isEnd =
            !mistake.isSpelling && caret == end
            && text.dropFirstUnits(mistake.location + mistake.length).allSatisfy { !$0.isLetter }
        let dropsParticle =
            before.count == 1 && after.isEmpty && Self.particles.contains(before.joined())
        let isStretched = before.contains { SpellingCheck.isStretched(String($0)) }
        return !isOwn && !isStretched && !addsAtEnd && !isTaste && !isEnd && !dropsParticle
            && !(Self.isMark(mistake.before) && Self.isMark(mistake.after))
    }

    private static func isMark(_ text: String) -> Bool {
        !text.isEmpty && text.allSatisfy(\.isPunctuation)
    }

    private static let particles: Set<String> = [
        "á", "à", "ạ", "nhé", "nha", "nhá", "nhỉ", "hen", "nè", "hả", "hở", "đó", "đấy", "mà",
        "luôn",
        "vậy", "thôi", "đi",
    ]

    /// Without capitals and marks; an apostrophe makes another word ("its", "it's").
    private static func words(_ text: String) -> [Substring] {
        text.lowercased().split { !$0.isLetter && !$0.isNumber && !"'’-".contains($0) }
    }
}

extension String {
    fileprivate func dropFirstUnits(_ count: Int) -> Substring {
        self[(String.Index(utf16Offset: count, in: self))...]
    }
}
