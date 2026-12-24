#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// Why an AI service gave no answer; a text is the service's name.
public enum RefineProblem: Codable, Equatable, Sendable {
    case noService
    case wrongKey(String)
    case noCredit(String)
    case offline
    case failed
}

/// What the input method and the refine helper tell each other (`RefinePort`). Each request
/// has an ID of its own, and the input method takes an answer only for the ID it waits for.
public enum RefineMessage: Codable, Equatable, Sendable {
    // Input method → helper.
    /// The user may ask soon: connect to the AI service. Carries no text.
    case prepare
    case refine(RefineRequest, RefineAction)
    /// The user paused: check the text, or suggest what comes next.
    case check(RefineRequest, WritingHelp)
    /// The user does not want this correction again.
    case ignore(Mistake)
    /// The answer is no longer wanted.
    case cancel(id: UUID)
    /// Let the user draw an area of the screen, and tell what it says (D47).
    case readScreen
    /// Tell what the text or the picture the user copied says, in a panel whose top edge has its
    /// middle at `under`, where the panel stood that this was chosen in.
    case readCopied(under: CGPoint?)
    /// Tell what the text selected in the app in front says.
    case readSelection
    /// `LynkKeySettings.offersAnywhere` is on: ask for the permission if it is missing. `isAsked`
    /// when the user has just turned it on.
    case offerAnywhere(isAsked: Bool)
    /// See whether a new version is out, and note it in the shared settings (D7).
    case lookForUpdate

    // Helper → input method.
    /// Whether the page in front in the browser `app` hides its text (`BrowserPages`). Its address
    /// stays in the helper.
    case page(app: String, hidesText: Bool)
    /// The new text. `changes` are its places that differ, each with the old words as `after`;
    /// only for `RefineAction.correct`.
    case answer(id: UUID, text: String, changes: [Mistake])
    case failed(id: UUID, RefineProblem)
    /// The mistakes in the text of request `id`; may come again with a better list.
    case found(id: UUID, [Mistake])
    case suggestion(id: UUID, text: String)
    /// Other ways to say the whole text of request `id`.
    case versions(id: UUID, [String])
}

/// One correction of a text (D46).
public struct Mistake: Codable, Equatable, Sendable {
    /// Where `before` is, in UTF-16 units of the text checked.
    public var location: Int
    public var before: String
    public var after: String
    /// The word is in no dictionary; else it is grammar, or a wrong word spelled right.
    public var isSpelling: Bool

    public init(
        location: Int, before: String, after: String, isSpelling: Bool = false
    ) {
        self.location = location
        self.before = before
        self.after = after
        self.isSpelling = isSpelling
    }

    public var length: Int { before.utf16.count }
}

/// What Lynk Key does by itself while the user writes (D46).
public struct WritingHelp: Codable, Equatable, Sendable {
    /// On this Mac.
    public var spelling: Bool
    /// These two send the text to the AI service.
    public var grammar: Bool
    public var next: Bool
    /// Other ways to say a chat message, with what is above it as context (D48).
    public var versions: Bool

    public init(
        spelling: Bool = false, grammar: Bool = false, next: Bool = false, versions: Bool = false
    ) {
        self.spelling = spelling
        self.grammar = grammar
        self.next = next
        self.versions = versions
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
