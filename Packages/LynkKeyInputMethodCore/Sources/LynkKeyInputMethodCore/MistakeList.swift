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

    /// Drops the marks whose words the app no longer shows.
    public mutating func verify(_ client: some InPlaceClient) {
        marks.removeAll { !Self.holds($0, client) }
    }

    /// Text is about to change at `position`: only what is before it stays in place.
    public mutating func edit(at position: Int) {
        marks.removeAll { $0.range.location + $0.range.length > position }
    }

    /// Return was pressed and the caret is at `caret` now. A new line moves it on, so words after it
    /// were sent, whatever the app still says it holds.
    public mutating func returned(caretAt caret: Int) { edit(at: caret) }

    /// Whether the app still shows the last mark; one call to it.
    public func stands(in client: some InPlaceClient) -> Bool {
        marks.last.map { Self.holds($0, client) } ?? true
    }

    /// Corrects mark `id` in the app and moves the later ones; false, with nothing sent, when the
    /// app shows other words there.
    @discardableResult
    public mutating func fix(_ id: UUID, in client: some InPlaceClient) -> Bool {
        guard let index = marks.firstIndex(where: { $0.id == id }) else { return false }
        let mark = marks.remove(at: index)
        guard Self.holds(mark, client) else { return false }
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

    private static func holds(_ mark: Mark, _ client: some InPlaceClient) -> Bool {
        guard let shown = client.text(in: mark.range) else { return false }
        return shown.utf16.elementsEqual(mark.mistake.before.utf16)
    }
}
