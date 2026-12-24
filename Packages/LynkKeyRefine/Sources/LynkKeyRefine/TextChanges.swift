import LynkKeyShared

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// The differences between a text and its corrected version, each of which the user takes or
/// refuses. Compared here rather than taken from the answer, so refusing every change always
/// gives the original back.
public struct TextChanges: Equatable, Sendable {
    public struct Change: Identifiable, Equatable, Sendable {
        public let id: Int
        public let before: String
        public let after: String
        public var accepted = true
    }

    /// The text in order, for a view that shows the changes in place.
    public enum Piece: Equatable, Sendable {
        case same(String)
        case change(Change)
    }

    public private(set) var pieces: [Piece]

    public var changes: [Change] {
        pieces.compactMap { if case .change(let change) = $0 { change } else { nil } }
    }

    /// The text with the accepted changes.
    public var text: String {
        pieces.map { piece in
            switch piece {
            case .same(let text): text
            case .change(let change): change.accepted ? change.after : change.before
            }
        }.joined()
    }

    public init(from original: String, to answer: String) {
        let old = Self.tokens(original)
        let new = Self.tokens(TextPieces.keepingOuterSpace(of: original, in: answer))
        var nextID = 0
        pieces = Self.merged(Self.runs(from: old, to: new)).map { run in
            switch run {
            case .same(let tokens):
                return .same(tokens.joined())
            case .change(let before, let after):
                defer { nextID += 1 }
                let (before, after) = (before.joined(), after.joined())
                return .change(
                    Change(
                        id: nextID, before: before, after: after))
            }
        }
    }

    /// The accepted changes as places in the original. An added word belongs to no place, so it
    /// comes with the word before it, else the one after.
    public var places: [(location: Int, change: Change)] {
        var result: [(Int, Change)] = []
        var location = 0
        for (index, piece) in pieces.enumerated() {
            guard case .change(let change) = piece else {
                if case .same(let text) = piece { location += text.utf16.count }
                continue
            }
            defer { location += change.before.utf16.count }
            guard change.accepted else { continue }
            guard change.before.allSatisfy(\.isWhitespace) else {
                result.append((location, change))
                continue
            }
            func grown(_ word: String, at start: Int, first: Bool) {
                let (before, after) =
                    first
                    ? (word + change.before, word + change.after)
                    : (change.before + word, change.after + word)
                result.append(
                    (
                        start,
                        Change(id: change.id, before: before, after: after)
                    ))
            }
            if index > 0, case .same(let text) = pieces[index - 1],
                let start = text.lastIndex(where: { !$0.isWhitespace }).map({ last in
                    text[...last].lastIndex(where: \.isWhitespace).map(text.index(after:))
                        ?? text.startIndex
                })
            {
                let word = String(text[start...])
                grown(word, at: location - word.utf16.count, first: true)
            } else if index + 1 < pieces.count, case .same(let text) = pieces[index + 1] {
                let lead = text.prefix(while: \.isWhitespace)
                let word = String(lead + text.dropFirst(lead.count).prefix { !$0.isWhitespace })
                if !word.isEmpty { grown(word, at: location, first: false) }
            }
        }
        return result
    }

    /// `places` as messages carry them.
    public var mistakes: [Mistake] {
        places.map {
            Mistake(
                location: $0.location, before: $0.change.before, after: $0.change.after)
        }
    }

    /// Takes a refused change, or refuses a taken one.
    public mutating func toggle(_ id: Int) {
        pieces = pieces.map { piece in
            guard case .change(var change) = piece, change.id == id else { return piece }
            change.accepted.toggle()
            return .change(change)
        }
    }

    /// The text with the accepted changes, except those `isRefused` names.
    public func text(refusing isRefused: (Change) -> Bool) -> String {
        var kept = self
        for change in changes where change.accepted && isRefused(change) { kept.toggle(change.id) }
        return kept.text
    }

    /// The text with the accepted changes that look like a corrected misspelling: few letters
    /// differ, marks aside. A small model also drops words, rewrites, or translates.
    var careful: String {
        var firstWord: Int?
        if case .change(let change)? = pieces.first { firstWord = change.id }
        return careful(firstWord)
    }

    private func careful(_ firstWord: Int?) -> String {
        text(refusing: { change in
            func letters(_ text: String) -> [Character] {
                Array(
                    text.trimmingCharacters(in: .whitespaces).lowercased()
                        .withoutMarks.replacing("đ", with: "d")
                        .filter { $0 != "'" && $0 != "’" })
            }
            let (before, after) = (letters(change.before), letters(change.after))
            // A word dropped, added, or only capitalized further on is a matter of taste.
            if before.isEmpty != after.isEmpty {
                return before.contains(where: \.isLetter) || after.contains(where: \.isLetter)
            }
            if change.id != firstWord, change.before.lowercased() == change.after.lowercased() {
                return true
            }
            let difference = after.difference(from: before)
            let distance = max(difference.insertions.count, difference.removals.count)
            return distance > max(2, max(before.count, after.count) / 3)
        })
    }

    // MARK: - Comparing

    private enum Run {
        case same([String])
        case change([String], [String])
    }

    /// Words, runs of spaces, and every other character alone.
    static func tokens(_ text: String) -> [String] {
        enum Kind { case word, space, other }
        func kind(_ c: Character) -> Kind {
            if c.isLetter || c.isNumber || c == "'" || c == "’" { return .word }
            return c.isWhitespace && !c.isNewline ? .space : .other
        }
        var result: [String] = []
        var last = Kind.other
        for c in text {
            let k = kind(c)
            if k != .other, k == last {
                result[result.count - 1].append(c)
            } else {
                result.append(String(c))
            }
            last = k
        }
        return result
    }

    private static func runs(from old: [String], to new: [String]) -> [Run] {
        let (removed, inserted) = edits(from: old, to: new)
        var runs: [Run] = []
        var i = 0
        var j = 0
        while i < old.count || j < new.count {
            var before: [String] = []
            var after: [String] = []
            while removed.contains(i) {
                before.append(old[i])
                i += 1
            }
            while inserted.contains(j) {
                after.append(new[j])
                j += 1
            }
            if !before.isEmpty || !after.isEmpty { runs.append(.change(before, after)) }
            var same: [String] = []
            while i < old.count, j < new.count, !removed.contains(i), !inserted.contains(j) {
                same.append(old[i])
                i += 1
                j += 1
            }
            if !same.isEmpty { runs.append(.same(same)) }
        }
        return runs
    }

    /// The fewest tokens to remove and insert (Myers' algorithm, from the end of both texts).
    ///
    /// Not `difference(from:)`: which of several equal tokens it keeps, like the spaces, depends on
    /// the version of the standard library, so a text would be corrected differently per platform.
    private static func edits(
        from old: [String], to new: [String]
    ) -> (removed: Set<Int>, inserted: Set<Int>) {
        // For each number of edits, how far into the reversed `old` its diagonals get: from
        // -count to count, every other one.
        var trace: [[Int32]] = []
        /// The start on `diagonal` after `count` edits, and whether the last one is an insertion.
        func start(_ diagonal: Int, _ count: Int) -> (x: Int, isInsertion: Bool) {
            let index = (diagonal + count) / 2
            let reach = trace[count - 1]
            if index == 0 || (index < count && reach[index - 1] < reach[index]) {
                return (Int(reach[index]), true)
            }
            return (Int(reach[index - 1]) + 1, false)
        }
        search: for count in 0...(old.count + new.count) {
            var reach: [Int32] = []
            reach.reserveCapacity(count + 1)
            for diagonal in stride(from: -count, through: count, by: 2) {
                var x = count == 0 ? 0 : start(diagonal, count).x
                while x < old.count, x - diagonal < new.count,
                    old[old.count - 1 - x] == new[new.count - 1 - (x - diagonal)]
                { x += 1 }
                reach.append(Int32(x))
                if x >= old.count, x - diagonal >= new.count { break search }
            }
            trace.append(reach)
        }
        var removed = Set<Int>()
        var inserted = Set<Int>()
        var diagonal = old.count - new.count
        for count in stride(from: trace.count, to: 0, by: -1) {
            let (x, isInsertion) = start(diagonal, count)
            if isInsertion {
                inserted.insert(new.count - (x - diagonal))
                diagonal += 1
            } else {
                removed.insert(old.count - x)
                diagonal -= 1
            }
        }
        return (removed, inserted)
    }

    /// Joins the pieces of one edit: " mà" dropped after "nhưng" becomes "mà ", and changes
    /// with only a space between them become one, unless each replaces a single word.
    private static func merged(_ runs: [Run]) -> [Run] {
        var result: [Run] = []
        var pending = runs[...]
        while let run = pending.popFirst() {
            guard case .change(var before, var after) = run else {
                result.append(run)
                continue
            }
            // Slide a lone deletion or insertion right, past the space it starts with.
            if before.isEmpty != after.isEmpty, case .same(var next)? = pending.first,
                let space = (before.first ?? after.first), isSpace(space), next.first == space
            {
                next.removeFirst()
                if before.isEmpty {
                    after = after.dropFirst() + [space]
                } else {
                    before = before.dropFirst() + [space]
                }
                pending.removeFirst()
                if !next.isEmpty { pending.insert(.same(next), at: pending.startIndex) }
                appendSame([space], to: &result)
            }
            if result.count >= 2, case .same(let gap) = result[result.count - 1],
                gap.count == 1, isSpace(gap[0]),
                case .change(let oldBefore, let oldAfter) = result[result.count - 2],
                !(isOneWord(oldBefore, oldAfter) && isOneWord(before, after))
            {
                result.removeLast(2)
                result.append(.change(oldBefore + gap + before, oldAfter + gap + after))
            } else {
                result.append(.change(before, after))
            }
        }
        return result
    }

    private static func appendSame(_ tokens: [String], to runs: inout [Run]) {
        if case .same(let last)? = runs.last {
            runs[runs.count - 1] = .same(last + tokens)
        } else {
            runs.append(.same(tokens))
        }
    }

    private static func isSpace(_ token: String) -> Bool { token.allSatisfy(\.isWhitespace) }
    private static func isOneWord(_ before: [String], _ after: [String]) -> Bool {
        before.count == 1 && after.count == 1
    }
}
