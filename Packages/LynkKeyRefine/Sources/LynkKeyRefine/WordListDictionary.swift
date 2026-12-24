import LynkKeyShared

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// Vietnamese from the word list Lynk Key ships, for a system without a Vietnamese dictionary, and
/// English from the dictionary of that system.
///
/// It is careful, as a mark under a right word costs more trust than a missed mistake: a word is
/// wrong only when one common mistake leads to a real one, or the English dictionary has a guess.
public struct WordListDictionary: Sendable {
    /// The word list, read once.
    public struct Words: Sendable {
        let book: PhraseBook
        let unmarked: Set<String>

        public init(_ book: PhraseBook) { (self.book, unmarked) = (book, book.unmarked) }
    }

    /// Words the dictionaries of the system lack, each with its guesses. A language is missing here
    /// when the system has no dictionary for it.
    public typealias Answers = [String: [String: [String]]]

    private let words: Words
    private let answers: Answers

    public init(_ words: Words, answers: Answers) {
        (self.words, self.answers) = (words, answers)
    }

    // MARK: - What to ask the system

    /// The words of `text` the list lacks: those the dictionaries of the system are to be asked about,
    /// each once.
    public static func unknown(in text: String, _ words: Words) -> [String] {
        var seen: Set<String> = []
        return candidates(in: text, words).map(\.word).filter { seen.insert($0).inserted }
    }

    private struct Word {
        var word: String
        var range: NSRange
    }

    /// The words that may be mistakes.
    private static func candidates(in text: String, _ words: Words) -> [Word] {
        let isMarked = SpellingCheck.hasMarks(text)
        // Vietnamese typed without marks is written that way knowingly.
        if !isMarked, RefineLanguage.toRead(text) == .english { return [] }
        return self.words(in: text).filter { one in
            !words.book.has(one.word) && !chatWords.contains(one.word.lowercased())
                && (isMarked || !words.unmarked.contains(one.word.lowercased()))
        }
    }

    /// The words of `text` that are plainly words: no addresses, file names, tags, codes, names
    /// ("GitHub", "Shopee") or abbreviations ("đc").
    private static func words(in text: String) -> [Word] {
        var found: [Word] = []
        var startsSentence = true
        for chunk in text.split(whereSeparator: \.isWhitespace) {
            if !isAddress(chunk) {
                var start = chunk.startIndex
                while let from = chunk[start...].firstIndex(where: isLetter) {
                    let end = chunk[from...].firstIndex { !isLetter($0) && !"'’".contains($0) }
                    var word = chunk[from..<(end ?? chunk.endIndex)]
                    start = word.endIndex
                    while let last = word.last, !isLetter(last) { word.removeLast() }
                    if isPlain(word, startsSentence: startsSentence) {
                        found.append(
                            Word(
                                word: String(word),
                                range: NSRange(word.startIndex..<word.endIndex, in: text)))
                    }
                    startsSentence = false
                }
            }
            startsSentence =
                ".!?…:".contains(chunk.last!)
                || (startsSentence && !chunk.contains(where: isLetter))
        }
        return found
    }

    private static func isLetter(_ character: Character) -> Bool { character.isLetter }

    private static func isAddress(_ chunk: Substring) -> Bool {
        if chunk.contains(where: { $0.isNumber || "@#/\\_=<>{}[]|~$%^*+&".contains($0) }) {
            return true
        }
        // "report.pdf", "v.v": a mark with letters on both sides.
        let inside = chunk.drop { !$0.isLetter }.reversed().drop { !$0.isLetter }
        return inside.contains { ".:".contains($0) }
    }

    private static func isPlain(_ word: Substring, startsSentence: Bool) -> Bool {
        guard word.count > 1, !word.dropFirst().contains(where: \.isUppercase),
            startsSentence || word.first?.isUppercase == false
        else { return false }
        return PhraseBook.unmarked(word).contains { "aeiouy".contains($0) }
    }

    /// Written this way knowingly in chats, though each is one common mistake away from a real word.
    private static let chatWords: Set<String> = [
        "dui", "gòi", "hichic", "lun", "okela", "rùi", "đựt",
    ]

    /// Shorter words that neither language has are chat words in a Vietnamese text ("khum", "bik").
    private static let shortestEnglish = 5
}

extension WordListDictionary: SpellingDictionary {
    public func misspelled(in text: String, _ language: SpellingLanguage) -> [NSRange] {
        guard let lacking = answers[language.rawValue] else {
            // The list is the Vietnamese dictionary; nothing takes the place of an English one.
            return language == .vietnamese ? Self.candidates(in: text, words).map(\.range) : []
        }
        return Self.candidates(in: text, words).filter { lacking[$0.word] != nil }.map(\.range)
    }

    public func guesses(
        for range: NSRange, in text: String, _ language: SpellingLanguage
    ) -> [String] {
        let word = text.at(range)
        guard language == .vietnamese else {
            if SpellingCheck.hasMarks(text), word.count < Self.shortestEnglish { return [] }
            return answers[language.rawValue]?[word] ?? []
        }
        let isCapital = word.first?.isUppercase == true
        return words.book.near(word)
            .map { isCapital ? $0.prefix(1).uppercased() + $0.dropFirst() : $0 }
    }

    public func has(_ word: String, _ language: SpellingLanguage) -> Bool {
        language == .vietnamese ? words.book.has(word) : answers["en"]?[word] == nil
    }
}
