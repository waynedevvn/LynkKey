import Foundation
import LynkKeyShared

/// The text the user wants refined: the selection, else the paragraph around the caret, as far
/// as the app lets an input method see it. Read once, when the user asks; never per key (N3).
public struct RefineSelection: Equatable, Sendable {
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

    /// The user selected it; else it is the paragraph around the caret.
    public var isSelected: Bool { selected.length > 0 }

    /// Longest text refined, in characters.
    public static let textLimit = 4_000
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
        // The text given there is not the user's.
        guard selected != NSRange(location: 1, length: 0) else { return .failure(.nothingToRead) }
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

    /// The empty place the caret is at, to write something new there; nil when text is selected or
    /// the app does not tell where the caret is.
    public static func blank(_ client: some InPlaceClient) -> RefineSelection? {
        let caret = ClientRange.sanitized(client.selectedRange())
        guard caret.location != NSNotFound, caret.length == 0 else { return nil }
        guard caret != NSRange(location: 1, length: 0) else {
            return RefineSelection(range: caret, text: "", before: "", after: "", selected: caret)
        }
        return RefineSelection(
            range: caret, text: "",
            before: clippedEnd(of: textBefore(caret.location, contextLimit, in: client).text),
            after: clippedStart(of: textAfter(caret.location, contextLimit, in: client)),
            selected: caret)
    }

    /// What is selected in an app that does not show its text; the user pastes the new text over it.
    public static let unseen = RefineSelection(
        range: NSRange(location: NSNotFound, length: 0), text: "", before: "", after: "",
        selected: NSRange(location: NSNotFound, length: 0))

    /// Replaces the text (`put`); false, with nothing sent, when the
    /// text or the selection is no longer what `read` saw.
    public func replace(with new: String, in client: some InPlaceClient) -> Bool {
        guard self != .unseen, ClientRange.sanitized(client.selectedRange()) == selected else {
            return false
        }
        // Asked for no characters, an app may answer nil.
        guard !text.isEmpty else {
            client.insertText(new, replacementRange: NSRange(location: NSNotFound, length: 0))
            return true
        }
        guard let shown = client.text(in: range), shown.utf16.elementsEqual(text.utf16) else {
            return false
        }
        Self.put(new, over: text, at: range.location, in: client)
        return true
    }

    /// In one `insertText`, or one for each stretch around the mentions of a chat (`ChatTokens`).
    fileprivate static func put(
        _ new: String, over old: String, at place: Int, in client: some InPlaceClient
    ) {
        let whole = ChatTokens.Edit(
            range: NSRange(location: 0, length: old.utf16.count), text: new)
        for edit in ChatTokens.edits(from: old, to: new) ?? [whole] {
            client.insertText(
                edit.text,
                replacementRange: NSRange(
                    location: place + edit.range.location, length: edit.range.length))
        }
    }

    /// Replaces an answer that stands where the text was; false when it is no longer there.
    public func replace(
        _ applied: AppliedText, with new: String, in client: some InPlaceClient
    ) -> Bool {
        guard let shown = client.text(in: applied.range),
            shown.utf16.elementsEqual(applied.current.utf16)
        else { return false }
        Self.put(new, over: applied.current, at: applied.range.location, in: client)
        return true
    }

    /// What to do by itself about this text (D46), out of what the user turned on; nil for nothing.
    public func help(_ wanted: WritingHelp) -> WritingHelp? {
        guard selected.length == 0 else { return nil }
        return wanted.fitting(
            text,
            isAtEnd: selected.location == range.location + range.length
                && after.first.map(\.isNewline) ?? true)
    }

    /// Where the caret is in `text`, in UTF-16 units.
    public var caretInText: Int { selected.location - range.location }

    /// Whether the text and the caret are as `read` saw them. The caret is asked first: an app may go
    /// on giving the text of a message it has just sent.
    public func stands(in client: some InPlaceClient) -> Bool {
        guard ClientRange.sanitized(client.selectedRange()) == selected,
            let shown = client.text(in: range)
        else { return false }
        return shown.utf16.elementsEqual(text.utf16)
    }

    /// Types `new` at the caret; false, with nothing sent, when the caret has moved.
    public func insert(_ new: String, in client: some InPlaceClient) -> Bool {
        guard selected.length == 0, stands(in: client) else { return false }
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

/// Text the AI tool gave, standing in the app's document in place of the user's own (D46).
public struct AppliedText: Equatable {
    public private(set) var range: NSRange
    public private(set) var current: String
    /// What to put back; the new text while the original shows.
    public private(set) var other: String

    public init(_ selection: RefineSelection, new: String) {
        range = NSRange(location: selection.range.location, length: new.utf16.count)
        current = new
        other = selection.text
    }

    /// The app shows the text where it was put.
    public func stands(in client: some InPlaceClient) -> Bool {
        client.text(in: range)?.utf16.elementsEqual(current.utf16) == true
    }

    /// Exchanges the two texts; false, with nothing sent, when the app shows another text.
    public mutating func swap(in client: some InPlaceClient) -> Bool {
        guard let shown = client.text(in: range), shown.utf16.elementsEqual(current.utf16) else {
            return false
        }
        RefineSelection.put(other, over: current, at: range.location, in: client)
        (current, other) = (other, current)
        range.length = current.utf16.count
        return true
    }

    /// One change was taken back, which made the text longer by `shift`.
    public mutating func reread(_ shift: Int, in client: some InPlaceClient) {
        range.length = max(0, range.length + shift)
        if let shown = client.text(in: range) { current = shown }
    }
}
