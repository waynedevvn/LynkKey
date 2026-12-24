#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// The text the user is writing and what surrounds it, which decides meaning and tone.
public struct RefineInput: Codable, Equatable, Sendable {
    /// The app's name.
    public var app: String
    public var before: String
    public var selection: String
    public var after: String
    /// What the user typed for `RefineAction.ask`, or the note for `reply`.
    public var request: String?
    /// The message `RefineAction.reply` answers.
    public var message: String?

    public init(app: String, before: String, selection: String, after: String) {
        self.app = app
        self.before = before
        self.selection = selection
        self.after = after
    }
}
