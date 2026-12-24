extension WritingHelp {
    /// Longer texts are not chat messages.
    private static let longestMessage = 600

    /// What of this makes sense for a paragraph whose caret is at `isAtEnd` of it, with nothing
    /// selected (D46); nil for nothing. The next words come after a space at the end only, and never
    /// where versions do: one field shows one kind of suggestion.
    public func fitting(_ text: String, isAtEnd: Bool) -> WritingHelp? {
        let words = text.split(whereSeparator: \.isWhitespace).count
        guard words >= 2 else { return nil }
        var help = self
        help.next = next && !versions && isAtEnd && text.last?.isWhitespace == true
        help.versions = versions && isAtEnd && text.count <= Self.longestMessage
        return help.isEmpty ? nil : help
    }
}

extension LynkKeySettings {
    /// What to do by itself about a text in `app`. In a chat, whole sentences take the place of the
    /// next words, where the user let the service read by itself (D48).
    ///
    /// - Parameter suggests: false while the writer wants no suggestions (`HintRest`).
    public func writingHelp(in app: String, suggests: Bool) -> WritingHelp? {
        guard var help = writingHelp else { return nil }
        help.next = help.next && suggests
        help.versions =
            help.versions && suggests && ChatApps.contains(app) && reader(in: app) != nil
        return help.isEmpty ? nil : help
    }

    /// Whether to ask, once, if the service may read in this chat app by itself (D48).
    public func asksAboutChat(in app: String) -> Bool {
        suggestVersions && aiService != nil && ChatApps.contains(app) && !aiApps.contains(app)
            && !refusedApps.contains(app)
    }
}
