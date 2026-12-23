import LynkKeyShared

/// What the menu of a text offers: the few things likely wanted for that text, and the rest behind
/// "More". What changes the tone or the length is offered once there is a result to judge.
public struct RefineOffer: Equatable, Sendable {
    /// The first one is what Return does.
    public var first: [RefineAction]
    public var more: [RefineAction]
    /// Has a line to type any request.
    public var takesRequest: Bool
    /// A copied text can be answered, or worked on where the app does not show the user's own; first
    /// when there is nothing to read.
    public var replies: Bool
    /// Of the text.
    public var words: Int

    /// Long enough that reading it takes time.
    static let longText = 80
    /// A selection this short is a word or a phrase, not a message.
    static let phrase = 3

    /// - Parameters:
    ///   - isSelected: the user selected the text; else it is the paragraph the caret is in.
    ///   - hasService: without one, this Mac corrects and does nothing else well enough.
    ///   - isChat: there may be a conversation above the field.
    public init(
        text: String, isSelected: Bool, hasService: Bool, hasCopied: Bool, isChat: Bool = false
    ) {
        words = text.split(whereSeparator: \.isWhitespace).count
        takesRequest = hasService
        replies = hasService && hasCopied
        more = []
        guard hasService, words > 0 else {
            first = words > 0 ? [.correct] : hasService && isChat ? [.replyHere(note: "")] : []
            return
        }
        let translation = RefineAction.defaultTranslation(of: text)
        if isSelected, words <= Self.phrase {
            first = [.otherWords, translation, .correct]
            replies = false
            return
        }
        first = [.correct, .clarify, translation]
        more = [.natural, .expand, .keyPoints, .compose, .readerView]
        if words >= Self.longText {
            first.append(.summarize)
        } else {
            more.insert(.summarize, at: 2)
        }
        if isChat, !isSelected { first.insert(.replyHere(note: ""), at: 1) }
    }

    /// What may be wanted next, the result of `action` being there.
    public static func next(after action: RefineAction?) -> [RefineAction] {
        switch action {
        case .clarify, .natural, .expand, .compose, .ask, .reply, .shorten, .friendly, .formal,
            .replyHere:
            [.shorten, .friendly, .formal].filter { $0 != action }
        case .summarize: [.keyPoints]
        case .keyPoints: [.summarize]
        default: []
        }
    }
}
