import CoreGraphics
import Foundation

/// Where the caret was at the edges of the words just typed. Chromium tells an input method where
/// the caret is and nothing else, so this is how Lynk Key knows where a word stands there (D46).
public struct CaretTrail: Equatable {
    private struct Note: Equatable {
        var position: Int
        var rect: CGRect
    }

    private var notes: [Note] = []
    /// Enough for a long paragraph.
    static let most = 600

    public init() {}

    /// The caret is at `position`, drawn at `rect`. A position before the last one means the text
    /// was edited there, so what came after has moved.
    public mutating func note(_ position: Int, _ rect: CGRect) {
        guard rect.height > 0 else { return }
        notes.removeAll { $0.position >= position }
        if let last = notes.last, rect.minX < last.rect.minX {
            // A new line. When the caret did not go down by one, the field grew or scrolled, and
            // everything before went up.
            let down = last.rect.minY - rect.minY
            let shift = rect.height - down
            if down < rect.height * 0.5, shift > 0 {
                for index in notes.indices { notes[index].rect.origin.y += shift }
            }
        }
        notes.append(Note(position: position, rect: rect))
        if notes.count > Self.most { notes.removeFirst(notes.count - Self.most) }
    }

    /// Where `range` is, when both its ends were noted on one line.
    public func rect(of range: NSRange) -> CGRect? {
        guard let start = notes.first(where: { $0.position == range.location }),
            let end = notes.first(where: { $0.position == range.location + range.length }),
            abs(start.rect.minY - end.rect.minY) < 2, end.rect.minX > start.rect.minX
        else { return nil }
        return CGRect(
            x: start.rect.minX, y: start.rect.minY, width: end.rect.minX - start.rect.minX,
            height: start.rect.height)
    }

    /// The lines the noted part of `range` stands on.
    public func lines(of range: NSRange) -> [CGRect] {
        var lines: [CGRect] = []
        for note in notes
        where note.position >= range.location && note.position <= range.location + range.length {
            if let last = lines.last, abs(last.minY - note.rect.minY) < 2 {
                lines[lines.count - 1] = last.union(note.rect)
            } else {
                lines.append(note.rect)
            }
        }
        return lines
    }

    public var isEmpty: Bool { notes.isEmpty }

    public mutating func clear() { notes = [] }
}
