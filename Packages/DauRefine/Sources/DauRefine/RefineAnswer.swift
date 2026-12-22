/// The answer to one request (`RefinePrompt.schema`).
public struct RefineAnswer: Decodable, Equatable, Sendable {
    /// Why one change was made. The model's own list, so it may name a change that is not
    /// there: `TextChanges` compares the texts itself and only borrows the words.
    public struct Reason: Decodable, Equatable, Sendable {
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
}
