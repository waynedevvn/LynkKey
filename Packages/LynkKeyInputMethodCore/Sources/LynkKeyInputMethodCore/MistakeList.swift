import Foundation
import LynkKeyShared

/// The mistakes underlined in the field being written in (D46), at their places in the app's
/// document. The app does not tell when its text changes, so a place counts only while the app
/// still shows the wrong words there (`verify`, `fix`).
public struct MistakeList: Equatable {
    public struct Mark: Equatable, Identifiable {
        public let id: UUID
        public var range: NSRange
        public let mistake: Mistake
    }

    public private(set) var marks: [Mark] = []

    /// More are not underlined: each costs calls to the app at every pause.
    static let most = 24

    public init() {}

    /// The answer for the paragraph at `paragraph`. Marks before it stay; those after it may have
    /// moved and go.
    public mutating func set(_ mistakes: [Mistake], in paragraph: NSRange) {
        marks.removeAll { $0.range.location + $0.range.length > paragraph.location }
        marks += mistakes.map {
            Mark(
                id: UUID(),
                range: NSRange(
                    location: paragraph.location + $0.location, length: $0.length),
                mistake: $0)
        }
        marks = marks.suffix(Self.most)
    }

    /// Drops the marks whose words the app no longer shows. Those it does not tell stay.
    public mutating func verify(_ client: some InPlaceClient) {
        let shown = marks.map { Self.shows($0, client) }
        let tellsAny = !shown.contains(nil) || Self.tellsCaret(client)
        marks = zip(marks, shown).filter { $0.1 ?? tellsAny }.map(\.0)
    }

    /// Text is about to change at `position`: only what is before it stays in place.
    public mutating func edit(at position: Int) {
        marks.removeAll { $0.range.location + $0.range.length > position }
    }

    /// Return was pressed and the caret is at `caret` now. A new line moves it on, so words after it
    /// were sent, whatever the app still says it holds.
    public mutating func returned(caretAt caret: Int) { edit(at: caret) }

    /// Whether the app still shows the last mark; mostly one call to it.
    public func stands(in client: some InPlaceClient) -> Bool {
        marks.last.map { Self.shows($0, client) ?? Self.tellsCaret(client) } ?? true
    }

    /// Corrects mark `id` in the app and moves the later ones; false, with nothing sent, when the
    /// app shows other words there. A mark whose words the app does not tell stays.
    @discardableResult
    public mutating func fix(_ id: UUID, in client: some InPlaceClient) -> Bool {
        guard let index = marks.firstIndex(where: { $0.id == id }) else { return false }
        guard let isShown = Self.shows(marks[index], client) else { return false }
        let mark = marks.remove(at: index)
        guard isShown else { return false }
        client.insertText(mark.mistake.after, replacementRange: mark.range)
        let end = mark.range.location + mark.range.length
        let shift = mark.mistake.after.utf16.count - mark.range.length
        for other in marks.indices where marks[other].range.location >= end {
            marks[other].range.location += shift
        }
        return true
    }

    /// Corrects every mark, the last one first, so that no place moves before its turn.
    public mutating func fixAll(in client: some InPlaceClient) {
        for mark in marks.sorted(by: { $0.range.location > $1.range.location }) {
            fix(mark.id, in: client)
        }
    }

    public mutating func remove(_ id: UUID) { marks.removeAll { $0.id == id } }
    public mutating func removeAll() { marks = [] }

    /// Nil when the app does not tell: Chromium tells only the text around the caret, so a click
    /// far away hides the words from Lynk Key though they still stand.
    private static func shows(_ mark: Mark, _ client: some InPlaceClient) -> Bool? {
        client.text(in: mark.range)?.utf16.elementsEqual(mark.mistake.before.utf16)
    }

    /// Whether there is text beside the caret. An emptied field has none.
    private static func tellsCaret(_ client: some InPlaceClient) -> Bool {
        let selected = client.selectedRange()
        guard selected.location != NSNotFound else { return false }
        return [selected.location - 1, selected.location].contains { place in
            place >= 0
                && client.text(in: NSRange(location: place, length: 1))?.isEmpty == false
        }
    }
}
