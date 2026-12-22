import CoreGraphics
import Foundation

/// Why there is nothing to refine, shown in the refine panel.
public enum RefineNotice: String, Codable, Sendable {
    /// The field is empty, or the app does not let an input method read it.
    case nothingToRead
    case tooLong
}

/// What the input method and the refine helper tell each other (`RefinePort`). Each request
/// has an ID of its own, and the input method replaces text once, for the ID it waits for.
public enum RefineMessage: Codable, Equatable, Sendable {
    // Input method → helper.
    /// The user may ask soon: start the AI tool. Carries no text.
    case prepare
    case begin(RefineRequest)
    case show(RefineNotice)
    /// The user paused: check the text, or suggest what comes next.
    case check(RefineRequest, WritingHelp)
    /// The mistakes found for request `id` were clicked: show them.
    case open(id: UUID)
    /// Return was pressed while the panel is open.
    case accept(id: UUID)
    /// Esc was pressed, or the user went on writing.
    case cancel(id: UUID)
    /// Whether the text was replaced; false when it had changed since `begin`.
    case replaced(id: UUID, ok: Bool)

    // Helper → input method.
    case replace(id: UUID, text: String)
    case closed(id: UUID)
    /// The number of mistakes in the text of request `id`; may come again with a better one.
    case found(id: UUID, count: Int)
    case suggestion(id: UUID, text: String)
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
    /// The caret on the screen; nil when the app does not tell.
    public var anchor: CGRect?

    public init(
        id: UUID, app: String, before: String, selection: String, after: String,
        anchor: CGRect?, caret: Int? = nil
    ) {
        self.id = id
        self.app = app
        self.before = before
        self.selection = selection
        self.after = after
        self.anchor = anchor
        self.caret = caret
    }
}
