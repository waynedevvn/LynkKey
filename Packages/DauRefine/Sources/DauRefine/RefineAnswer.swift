import Foundation

/// The answer to one request: the new text, then what the tool says about it.
public struct RefineAnswer: Equatable, Sendable {
    /// Why one change was made. The model's own list, so it may name a change that is not
    /// there: `TextChanges` compares the texts itself and only borrows the words.
    public struct Reason: Equatable, Sendable {
        public var before: String
        public var after: String
        public var reason: String

        public init(before: String, after: String, reason: String) {
            self.before = before
            self.after = after
            self.reason = reason
        }
    }

    public var text: String
    /// One short remark on a choice the context decided; empty when there is none.
    public var note: String
    public var reasons: [Reason]

    public init(text: String, note: String = "", reasons: [Reason] = []) {
        self.text = text
        self.note = note
        self.reasons = reasons
    }

    /// Stands between the text and the rest. Plain text with a mark takes models a fraction of
    /// the time that JSON after a schema does.
    static let mark = "<<<WHY>>>"

    /// Reads what `RefinePrompt` asks for: the text, `mark`, then one line per change, "before
    /// => after | reason", or a remark. Only the text must be there; nil without it.
    init?(parsing reply: String) {
        let parts = reply.components(separatedBy: Self.mark)
        let text = parts[0].trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        var note = ""
        var reasons: [Reason] = []
        for line in parts.dropFirst().joined(separator: "\n").split(whereSeparator: \.isNewline) {
            let line = line.trimmingCharacters(in: .whitespaces)
            if let bar = line.range(of: "|", options: .backwards),
                let arrow = line.range(of: "=>"), arrow.upperBound <= bar.lowerBound
            {
                func clean(_ s: Substring) -> String {
                    s.trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: "\"“”")))
                }
                reasons.append(
                    Reason(
                        before: clean(line[..<arrow.lowerBound]),
                        after: clean(line[arrow.upperBound..<bar.lowerBound]),
                        reason: clean(line[bar.upperBound...])
                            .filter { !"\"“”".contains($0) }))
            } else if note.isEmpty, reasons.isEmpty, line.contains(where: \.isLetter) {
                note = line
            }
        }
        self.init(text: text, note: note, reasons: reasons)
    }
}
