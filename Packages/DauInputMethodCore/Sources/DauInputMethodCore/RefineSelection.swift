import DauShared
import Foundation

/// The text the user wants refined: the selection, else the paragraph around the caret, as far
/// as the app lets an input method see it. Read once, when the user asks; never per key (N3).
public struct RefineSelection: Equatable {
    public enum Failure: Error, Equatable {
        /// Nothing written there, or the app does not show it.
        case nothingToRead
        case tooLong
    }

    /// Where `text` is in the app's document.
    public let range: NSRange
    public let text: String
    /// What surrounds `text`, for the meaning and the tone.
    public let before: String
    public let after: String
    /// The app's selection when the text was read.
    let selected: NSRange

    /// Where the panel points: the caret, or the start of the selection.
    public var caret: Int { selected.location }

    /// Longest text refined, in characters.
    static let textLimit = 4_000
    /// UTF-16 units of context on each side.
    static let contextLimit = 600
    /// UTF-16 units read on each side of the caret.
    public static let reach = 4_000
    /// The same for a check at a pause, which must be quick.
    public static let checkReach = 1_200
    /// A selection longer than this many UTF-16 units is not even read.
    static let selectionLimit = textLimit * 4

    /// What the app has selected, nil for nothing; asks for the range only.
    public static func selectedRange(_ client: some InPlaceClient) -> NSRange? {
        let selected = ClientRange.sanitized(client.selectedRange())
        return selected.location != NSNotFound && selected.length > 0 ? selected : nil
    }

    public static func read(
        _ client: some InPlaceClient, reach: Int = reach
    ) -> Result<RefineSelection, Failure> {
        let selected = ClientRange.sanitized(client.selectedRange())
        guard selected.location != NSNotFound else { return .failure(.nothingToRead) }
        guard selected.length <= selectionLimit else { return .failure(.tooLong) }
        let end = selected.location + selected.length
        var before = textBefore(selected.location, reach, in: client)
        var after = textAfter(end, reach, in: client)
        var start = selected.location
        let text: String
        if selected.length > 0 {
            guard let shown = client.text(in: selected), shown.utf16.count == selected.length else {
                return .failure(.nothingToRead)
            }
            text = shown
        } else {
            let head = lastParagraph(of: before.text, whole: before.whole)
            let tail = String(after.prefix { !$0.isNewline })
            before.text.removeLast(head.count)
            after.removeFirst(tail.count)
            start -= head.utf16.count
            text = head + tail
        }
        guard text.contains(where: { !$0.isWhitespace }) else { return .failure(.nothingToRead) }
        guard text.count <= textLimit else { return .failure(.tooLong) }
        return .success(
            RefineSelection(
                range: NSRange(location: start, length: text.utf16.count), text: text,
                before: clippedEnd(of: before.text), after: clippedStart(of: after),
                selected: selected))
    }

    /// Replaces the text in one `insertText`, as a key does; false, with nothing sent, when the
    /// text or the selection is no longer what `read` saw.
    public func replace(with new: String, in client: some InPlaceClient) -> Bool {
        guard ClientRange.sanitized(client.selectedRange()) == selected,
            let shown = client.text(in: range), shown.utf16.elementsEqual(text.utf16)
        else { return false }
        client.insertText(new, replacementRange: range)
        return true
    }

    /// What to do by itself about this text (D46), out of what the user turned on; nil for nothing.
    /// The next words are suggested after a space at the end of a paragraph only.
    public func help(_ wanted: WritingHelp) -> WritingHelp? {
        guard selected.length == 0,
            text.split(whereSeparator: \.isWhitespace).count >= 2
        else { return nil }
        var help = wanted
        let atEnd =
            selected.location == range.location + range.length
            && after.first.map(\.isNewline) ?? true
        help.next = wanted.next && atEnd && text.last?.isWhitespace == true
        return help.isEmpty ? nil : help
    }

    /// Where the caret is in `text`, in UTF-16 units.
    public var caretInText: Int { selected.location - range.location }

    /// Types `new` at the caret; false, with nothing sent, when the caret has moved.
    public func insert(_ new: String, in client: some InPlaceClient) -> Bool {
        guard selected.length == 0, ClientRange.sanitized(client.selectedRange()) == selected,
            let shown = client.text(in: range), shown.utf16.elementsEqual(text.utf16)
        else { return false }
        client.insertText(new, replacementRange: NSRange(location: NSNotFound, length: 0))
        return true
    }

    // MARK: - Reading

    /// The text ending at `position`; `whole` when it goes back to the start of the document.
    private static func textBefore(
        _ position: Int, _ reach: Int, in client: some InPlaceClient
    ) -> (text: String, whole: Bool) {
        let (text, count) = longest(min(position, reach)) { count in
            let text = client.text(in: NSRange(location: position - count, length: count))
            // A shorter answer does not say which end is missing.
            return text?.utf16.count == count ? text : nil
        }
        return (text, count == position)
    }

    private static func textAfter(
        _ position: Int, _ reach: Int, in client: some InPlaceClient
    ) -> String {
        longest(reach) { client.text(in: NSRange(location: position, length: $0)) }.text
    }

    /// The longest text `read` gives for at most `limit` units: an app may answer nil for a
    /// range that reaches past what it shows (Chromium) or past the end of the document.
    private static func longest(_ limit: Int, _ read: (Int) -> String?) -> (
        text: String, count: Int
    ) {
        guard limit > 0 else { return ("", 0) }
        if let text = read(limit) { return (text, limit) }
        // Nothing at all is common: the caret is at the end of the text.
        guard let first = read(1), !first.isEmpty else { return ("", 0) }
        var best = (first, 1)
        var tooFar = limit
        while tooFar - best.1 > 1 {
            let middle = (best.1 + tooFar) / 2
            if let text = read(middle) { best = (text, middle) } else { tooFar = middle }
        }
        return best
    }

    /// The part of `text` after its last line break. With no break in a text that is not
    /// `whole`, its first word may be cut in half and is left out.
    private static func lastParagraph(of text: String, whole: Bool) -> String {
        if let line = text.lastIndex(where: \.isNewline) {
            return String(text[text.index(after: line)...])
        }
        guard !whole else { return text }
        guard let space = text.firstIndex(where: \.isWhitespace) else { return "" }
        return String(text[text.index(after: space)...])
    }

    private static func clippedEnd(of text: String) -> String {
        var units = 0
        return String(
            text.reversed().prefix {
                units += $0.utf16.count
                return units <= contextLimit
            }.reversed())
    }

    private static func clippedStart(of text: String) -> String {
        var units = 0
        return String(
            text.prefix {
                units += $0.utf16.count
                return units <= contextLimit
            })
    }
}

/// What a refine request replaces.
public enum RefineTarget: Equatable {
    case document(RefineSelection)
    /// The line typed in a terminal, whose text no input method can read (D43).
    case terminalLine(String)
}

/// The one refine request the input method waits for, and what a key does meanwhile.
public struct RefineSession {
    public enum KeyDecision: Equatable {
        case accept, cancel
        /// The user writes on: the panel closes and the key does what it always does.
        case closeAndPass
        /// No panel is open.
        case pass
    }

    private var waiting: (id: UUID, target: RefineTarget)?

    public init() {}

    public var id: UUID? { waiting?.id }

    /// A new request replaces the one before it.
    @discardableResult
    public mutating func begin(_ target: RefineTarget, id: UUID = UUID()) -> UUID {
        waiting = (id, target)
        return id
    }

    public func decide(_ route: KeyRoute, keyCode: UInt16) -> KeyDecision {
        guard waiting != nil else { return .pass }
        switch (route, keyCode) {
        case (.endWord, KeyRouter.keyReturn), (.endWord, KeyRouter.keyKeypadEnter): return .accept
        case (.ignore, KeyRouter.keyEscape): return .cancel
        default: return .closeAndPass
        }
    }

    /// What request `id` replaces, once; nil for any other ID.
    public mutating func take(_ id: UUID) -> RefineTarget? {
        guard let waiting, waiting.id == id else { return nil }
        self.waiting = nil
        return waiting.target
    }

    /// Stops waiting; the ID to tell the helper, nil when there was no request.
    public mutating func end() -> UUID? {
        defer { waiting = nil }
        return waiting?.id
    }
}
