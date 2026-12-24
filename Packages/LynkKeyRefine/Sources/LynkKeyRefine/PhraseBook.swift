import LynkKeyShared

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// Two words side by side that no dictionary has, and the set phrase they sound like: "tựu
/// chung" and "tựu trung". People write such words so often that an AI tool takes them for right.
public struct PhraseDoubt: Equatable, Hashable, Sendable {
    public let written: String
    public let phrase: String

    /// `answer`, the tool's correction of `original`, with the set phrases where `mistakes` were.
    /// Left alone the tool keeps the mistake or puts another word there: "tóm chung".
    static func settle(
        _ mistakes: [PhraseDoubt], in original: String, answer: String
    ) -> String {
        guard !mistakes.isEmpty else { return answer }
        let settled = mistakes.reduce(original) { $1.corrected(in: $0) }
        let phrases = mistakes.flatMap { mistake in
            settled.ranges(of: mistake.phrase).map { NSRange($0, in: settled) }
        }
        var changes = TextChanges(from: settled, to: answer)
        var location = 0
        for piece in changes.pieces {
            switch piece {
            case .same(let text): location += text.utf16.count
            case .change(let change):
                let place = NSRange(location: location, length: change.before.utf16.count)
                location = place.upperBound
                if change.before.lowercased() != change.after.lowercased(),
                    phrases.contains(where: { $0.overlaps(place) })
                {
                    changes.toggle(change.id)
                }
            }
        }
        return changes.text
    }

    /// `text` with the set phrase in place of what was written.
    func corrected(in text: String) -> String {
        var corrected = ""
        var start = text.startIndex
        for place in text.ranges(of: written) {
            // Not within a longer word.
            guard text[..<place.lowerBound].last?.isLetter != true,
                text[place.upperBound...].first?.isLetter != true
            else { continue }
            corrected += text[start..<place.lowerBound] + phrase
            start = place.upperBound
        }
        return corrected + text[start...]
    }
}

/// Finds them with a word list and the sounds that Vietnamese spelling mistakes swap (s and x,
/// ch and tr, hỏi and ngã, n and ng…). A doubt is a question to ask, not a mistake: two right words
/// often stand side by side.
public struct PhraseBook: Sendable {
    /// A syllable without where its tone mark stands, so "hoà" is "hòa".
    struct Syllable: Hashable, Sendable {
        var letters: String
        var tone: Unicode.Scalar?
    }
    private struct Pair: Hashable {
        var first: Syllable
        var second: Syllable
    }

    /// Each as the list writes it, and in how many of its lines.
    private let syllables: [Syllable: (text: String, uses: Int)]
    /// The list's words of two syllables, as it writes them.
    private let words: [Pair: String]
    /// Every two syllables side by side in the list, longer phrases included.
    private let known: Set<Pair>

    /// - Parameter list: a word or phrase on each line.
    public init(list: String) {
        var syllables: [Syllable: (text: String, uses: Int)] = [:]
        var words: [Pair: String] = [:]
        var known: Set<Pair> = []
        var parsed: [Substring: Syllable] = [:]
        for line in list.split(whereSeparator: \.isNewline) {
            let parts = line.split { $0 == " " || $0 == "-" }
            let all = parts.map { part in
                let one = parsed[part] ?? Self.syllable(part)
                parsed[part] = one
                syllables[one, default: (part.lowercased(), 0)].uses += 1
                return one
            }
            for (first, second) in zip(all, all.dropFirst()) {
                known.insert(Pair(first: first, second: second))
            }
            if all.count == 2 {
                let pair = Pair(first: all[0], second: all[1])
                if words[pair] == nil { words[pair] = line.lowercased() }
            }
        }
        (self.syllables, self.words, self.known) = (syllables, words, known)
    }

    /// The doubts in `text`, in order, each once.
    public func doubts(in text: String) -> [PhraseDoubt] {
        var found: [PhraseDoubt] = []
        for run in text.precomposedStringWithCanonicalMapping.split(whereSeparator: {
            !$0.isLetter && !$0.isWhitespace || $0.isNewline
        }) {
            let written = run.split(whereSeparator: \.isWhitespace)
            guard written.count > 1 else { continue }
            let all = written.map(Self.syllable)
            let pairs = zip(all, all.dropFirst()).map { Pair(first: $0, second: $1) }
            let isKnown = pairs.map(known.contains)
            for (index, pair) in pairs.enumerated() {
                // A word of a phrase the list has is not part of another one.
                guard !isKnown[index], index == 0 || !isKnown[index - 1],
                    index + 1 == pairs.count || !isKnown[index + 1],
                    !Self.small.contains(pair.first), !Self.small.contains(pair.second),
                    // Names.
                    written[index + 1].first?.isUppercase == false,
                    index == 0 || written[index].first?.isUppercase == false,
                    let phrase = phrase(like: pair)
                else { continue }
                let isCapital = written[index].first?.isUppercase == true
                let doubt = PhraseDoubt(
                    written: "\(written[index]) \(written[index + 1])",
                    phrase: isCapital ? phrase.prefix(1).uppercased() + phrase.dropFirst() : phrase)
                if !found.contains(doubt) { found.append(doubt) }
            }
        }
        return found
    }

    private func phrase(like pair: Pair) -> String? {
        let (first, second) = (near(pair.first), near(pair.second))
        let one =
            first.map { Pair(first: $0, second: pair.second) }
            + second.map { Pair(first: pair.first, second: $0) }
        let two = first.flatMap { a in second.map { Pair(first: a, second: $0) } }
        for candidate in one + two {
            // "ký tự" and "kí tự" are both right.
            if let word = words[candidate], Self.sameIY(candidate) != Self.sameIY(pair) {
                return word
            }
        }
        return nil
    }

    /// The syllables of the list one common mistake away, the commonest mistakes first.
    private func near(_ syllable: Syllable) -> [Syllable] {
        let (initial, rhyme) = Self.parts(syllable.letters)
        let initials = [initial] + (Self.initials[initial] ?? [])
        var rhymes = [rhyme]
        for (a, b) in Self.endings where rhyme.hasSuffix(a) {
            if a == "n", rhyme.hasSuffix("ng") || rhyme.hasSuffix("nh") { continue }
            rhymes.append(rhyme.dropLast(a.count) + b)
        }
        for (a, b) in Self.vowels where rhyme.hasPrefix(a) {
            rhymes.append(b + rhyme.dropFirst(a.count))
        }
        let tones =
            syllable.tone == Self.hook
            ? [Self.hook, Self.tilde]
            : syllable.tone == Self.tilde ? [Self.tilde, Self.hook] : [syllable.tone]
        var all: [Syllable] = []
        for rhyme in rhymes {
            for initial in initials {
                for tone in tones {
                    let new = Syllable(letters: initial + rhyme, tone: tone)
                    if new != syllable, syllables[new] != nil { all.append(new) }
                }
            }
        }
        return all
    }

    // MARK: - Words alone

    func has(_ word: some StringProtocol) -> Bool { syllables[Self.syllable(word)] != nil }

    /// The words of one syllable that `word` may be meant for, the likeliest first.
    func near(_ word: some StringProtocol) -> [String] {
        let written = Self.syllable(word)
        let near = near(written) + [withTone(written)].compactMap { $0 }
        return near.compactMap { syllables[$0]?.text }
    }

    /// `syllable` with the tone it lacks: no word ends in c, ch, p or t without one ("đươc"). Nil when
    /// both tones make a common word ("biêt").
    private func withTone(_ syllable: Syllable) -> Syllable? {
        guard syllable.tone == nil,
            ["c", "ch", "p", "t"].contains(where: syllable.letters.hasSuffix)
        else { return nil }
        let both = [Self.acute, Self.dot]
            .map { Syllable(letters: syllable.letters, tone: $0) }
            .sorted { uses($0) > uses($1) }
        return uses(both[0]) > Self.clearly * uses(both[1]) ? both[0] : nil
    }

    private func uses(_ syllable: Syllable) -> Int { syllables[syllable]?.uses ?? 0 }

    /// How many times more a word is used than one it may be taken for.
    private static let clearly = 4

    /// Every word of one syllable, without marks.
    var unmarked: Set<String> { Set(syllables.keys.map { Self.unmarked($0.letters) }) }

    static func unmarked(_ word: some StringProtocol) -> String {
        word.lowercased().withoutMarks.replacing("đ", with: "d")
    }

    // MARK: - Syllables

    private static let hook: Unicode.Scalar = "\u{309}"
    private static let tilde: Unicode.Scalar = "\u{303}"
    private static let acute: Unicode.Scalar = "\u{301}"
    private static let dot: Unicode.Scalar = "\u{323}"
    private static let tones: Set<Unicode.Scalar> = ["\u{300}", acute, hook, tilde, dot]

    static func syllable(_ text: some StringProtocol) -> Syllable {
        var tone: Unicode.Scalar?
        var letters = String.UnicodeScalarView()
        for scalar in text.lowercased().decomposedStringWithCanonicalMapping.unicodeScalars {
            if tones.contains(scalar) { tone = tone ?? scalar } else { letters.append(scalar) }
        }
        return Syllable(
            letters: String(letters).precomposedStringWithCanonicalMapping, tone: tone)
    }

    private static func parts(_ letters: String) -> (String, String) {
        for initial in allInitials where letters.hasPrefix(initial) && letters != initial {
            return (initial, String(letters.dropFirst(initial.count)))
        }
        return ("", letters)
    }

    private static func sameIY(_ pair: Pair) -> Pair {
        func same(_ syllable: Syllable) -> Syllable {
            let (initial, rhyme) = parts(syllable.letters)
            guard rhyme == "y", ["h", "k", "l", "m", "s", "t", "qu"].contains(initial) else {
                return syllable
            }
            return Syllable(letters: initial + "i", tone: syllable.tone)
        }
        return Pair(first: same(pair.first), second: same(pair.second))
    }

    /// Longest first.
    private static let allInitials = [
        "ngh", "ng", "nh", "ch", "tr", "th", "ph", "kh", "gh", "gi", "qu", "b", "c", "d", "đ", "g",
        "h", "k", "l", "m", "n", "p", "r", "s", "t", "v", "x",
    ]
    private static let initials: [String: [String]] = [
        "s": ["x"], "x": ["s"], "ch": ["tr"], "tr": ["ch"], "d": ["gi", "r", "v"],
        "gi": ["d", "r"], "r": ["d", "gi"], "v": ["d"], "l": ["n"], "n": ["l"], "g": ["gh"],
        "gh": ["g"], "ng": ["ngh"], "ngh": ["ng"], "c": ["k", "qu"], "k": ["c"], "qu": ["c"],
    ]
    private static let endings = [
        ("ng", "n"), ("n", "ng"), ("nh", "n"), ("n", "nh"), ("c", "t"), ("t", "c"), ("ch", "t"),
        ("t", "ch"),
    ]
    private static let vowels = [("uâ", "â"), ("â", "uâ"), ("o", "ô")]
    /// Words that stand beside any other.
    private static let small = Set(
        """
        có các và ra của một này trong cho lên ở từ là đó với những được đã sẽ khi thì mà như về để \
        tại bởi do nên cũng không người trên dưới vào đến tới còn hay hoặc ba hai năm mười \
        lần nữa rất nhiều mọi mỗi vẫn đang cùng
        """.split(separator: " ").map(syllable))
}
