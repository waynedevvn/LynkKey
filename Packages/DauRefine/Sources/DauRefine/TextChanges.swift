import DauShared
import Foundation

/// The differences between a text and its corrected version, each of which the user takes or
/// refuses. Compared here rather than taken from the answer, so refusing every change always
/// gives the original back.
public struct TextChanges: Equatable, Sendable {
    public struct Change: Identifiable, Equatable, Sendable {
        public let id: Int
        public let before: String
        public let after: String
        public let reason: String?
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

    public init(from original: String, to answer: String, reasons: [RefineAnswer.Reason] = []) {
        let old = Self.tokens(original)
        let new = Self.tokens(Self.keepingOuterSpace(of: original, in: answer))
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
                        id: nextID, before: before, after: after,
                        reason: Self.reason(for: before, after, in: reasons)))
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
                        Change(id: change.id, before: before, after: after, reason: change.reason)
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
                location: $0.location, before: $0.change.before, after: $0.change.after,
                reason: $0.change.reason)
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

    /// `answer` with the spaces and line breaks around `original`, which models drop or add.
    private static func keepingOuterSpace(of original: String, in answer: String) -> String {
        let core = original.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !core.isEmpty else { return answer }
        let lead = String(original.prefix { $0.isWhitespace })
        let trail = String(original.reversed().prefix { $0.isWhitespace }.reversed())
        return lead + answer.trimmingCharacters(in: .whitespacesAndNewlines) + trail
    }

    private static func runs(from old: [String], to new: [String]) -> [Run] {
        var removed = Set<Int>()
        var inserted = Set<Int>()
        for step in new.difference(from: old) {
            switch step {
            case .remove(let offset, _, _): removed.insert(offset)
            case .insert(let offset, _, _): inserted.insert(offset)
            }
        }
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

    /// The reason whose words cover this change, the shortest one first.
    private static func reason(
        for before: String, _ after: String, in reasons: [RefineAnswer.Reason]
    ) -> String? {
        func core(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }
        func overlaps(_ a: String, _ b: String) -> Bool {
            let (a, b) = (core(a), core(b))
            if a.isEmpty || b.isEmpty { return a.isEmpty && b.isEmpty }
            return a.contains(b) || b.contains(a)
        }
        return
            reasons
            .filter { reason in
                guard !reason.reason.isEmpty else { return false }
                if core(before).isEmpty { return overlaps(reason.after, after) }
                if core(after).isEmpty { return overlaps(reason.before, before) }
                return overlaps(reason.before, before) && overlaps(reason.after, after)
            }
            .min { $0.before.count < $1.before.count }?.reason
    }
}
