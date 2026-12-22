import Foundation

/// Why an AI tool gave no answer.
public enum RefineProblem: Codable, Equatable, Sendable {
    case noTool
    /// The tool's name.
    case signedOut(String)
    case failed
}

/// What the input method and the refine helper tell each other (`RefinePort`). Each request
/// has an ID of its own, and the input method takes an answer only for the ID it waits for.
public enum RefineMessage: Codable, Equatable, Sendable {
    // Input method → helper.
    /// The user may ask soon: start the AI tool. Carries no text.
    case prepare
    case refine(RefineRequest, RefineAction)
    /// The user paused: check the text, or suggest what comes next.
    case check(RefineRequest, WritingHelp)
    /// The user does not want this correction again.
    case ignore(Mistake)
    /// The answer is no longer wanted.
    case cancel(id: UUID)

    // Helper → input method.
    /// The new text. `changes` are its places that differ, each with the old words as `after`;
    /// only for `RefineAction.correct`.
    case answer(id: UUID, text: String, changes: [Mistake])
    case failed(id: UUID, RefineProblem)
    /// The mistakes in the text of request `id`; may come again with a better list.
    case found(id: UUID, [Mistake])
    case suggestion(id: UUID, text: String)
}

/// One correction of a text (D46).
public struct Mistake: Codable, Equatable, Sendable {
    /// Where `before` is, in UTF-16 units of the text checked.
    public var location: Int
    public var before: String
    public var after: String
    public var reason: String?
    /// The word is in no dictionary; else it is grammar, or a wrong word spelled right.
    public var isSpelling: Bool

    public init(
        location: Int, before: String, after: String, reason: String? = nil,
        isSpelling: Bool = false
    ) {
        self.location = location
        self.before = before
        self.after = after
        self.reason = reason
        self.isSpelling = isSpelling
    }

    public var length: Int { before.utf16.count }
}

/// What Dấu does by itself while the user writes (D46).
public struct WritingHelp: Codable, Equatable, Sendable {
    /// On this Mac.
    public var spelling: Bool
    /// These two send the text to the AI tool.
    public var grammar: Bool
    public var next: Bool

    public init(spelling: Bool = false, grammar: Bool = false, next: Bool = false) {
        self.spelling = spelling
        self.grammar = grammar
        self.next = next
    }

    public var isEmpty: Bool { self == WritingHelp() }
}

/// The text to refine and what surrounds it.
public struct RefineRequest: Codable, Equatable, Sendable {
    public var id: UUID
    /// The app's bundle ID; the helper finds its name.
    public var app: String
    public var before: String
    public var selection: String
    /// Where the caret is in `selection`, in UTF-16 units; nil when text is selected.
    public var caret: Int?
    public var after: String

    public init(
        id: UUID, app: String, before: String, selection: String, after: String,
        caret: Int? = nil
    ) {
        self.id = id
        self.app = app
        self.before = before
        self.selection = selection
        self.after = after
        self.caret = caret
    }
}
