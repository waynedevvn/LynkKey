import LynkKeyShared

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// The conversation a window shows above the field the user writes in (D48).
public struct Conversation: Equatable, Sendable {
    /// A text on the screen. Frames count from the top of the screen.
    public struct Piece: Equatable, Sendable {
        public var frame: CGRect
        public var text: String
        /// Told by some apps with the message.
        public var sender: String?

        public init(_ frame: CGRect, _ text: String, sender: String? = nil) {
            self.frame = frame
            self.text = text
            self.sender = sender
        }
    }

    public enum Speaker: Equatable, Sendable {
        case user, other
        case named(String)
        /// The app puts everybody's messages at the same edge.
        case unknown
    }

    public struct Line: Equatable, Sendable {
        public var speaker: Speaker
        public var text: String

        public init(speaker: Speaker, text: String) {
            self.speaker = speaker
            self.text = text
        }
    }

    public private(set) var lines: [Line] = []

    public init(lines: [Line]) { self.lines = lines }

    static let mostCharacters = 4000
    /// Lower than any line of text: apps hide what only VoiceOver reads this way.
    private static let leastHeight: CGFloat = 8
    /// How far the messages may stand out from the field on both sides.
    private static let margin: CGFloat = 110

    /// - Parameters:
    ///   - field: the frame of the field the user writes in.
    ///   - name: the user's, compared with the names shown; it goes nowhere.
    public init(_ pieces: [Piece], above field: CGRect, user name: String = "") {
        let near = pieces.filter {
            $0.frame.height >= Self.leastHeight && $0.frame.midY < field.minY
                && $0.frame.midX > field.minX - Self.margin
                && $0.frame.midX < field.maxX + Self.margin
                && $0.text.contains { !$0.isWhitespace }
        }
        let rows = Self.rows(near)
        let left = rows.map(\.frame.minX).min() ?? 0
        let right = rows.map(\.frame.maxX).max() ?? 0
        func isAtRight(_ frame: CGRect) -> Bool {
            let (before, after) = (frame.minX - left, right - frame.maxX)
            return before > (right - left) * 0.2 && before > after * 2
        }
        let sidesTell = rows.contains { $0.sender == nil && isAtRight($0.frame) }
        var count = 0
        for row in rows.reversed() {
            count += row.text.count
            guard count <= Self.mostCharacters else { break }
            let speaker: Speaker =
                if let sender = row.sender {
                    Self.isSame(sender, name) ? .user : .named(sender)
                } else if sidesTell {
                    isAtRight(row.frame) ? .user : .other
                } else {
                    .unknown
                }
            let isName = speaker == .unknown && Self.isSame(row.text, name)
            lines.append(Line(speaker: speaker, text: isName ? "me" : row.text))
        }
        lines.reverse()
    }

    private static func isSame(_ shown: String, _ name: String) -> Bool {
        !name.isEmpty && shown.lowercased().withoutMarks == name.lowercased().withoutMarks
    }

    /// Pieces that stand on one line are one text: pages cut it at every link and emoji.
    private static func rows(_ pieces: [Piece]) -> [Piece] {
        var rows: [Piece] = []
        for piece in pieces.sorted(by: { $0.frame.minY < $1.frame.minY }) {
            let text = piece.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if let index = rows.lastIndex(where: { joins($0, piece) }), index >= rows.count - 3 {
                let isBefore = piece.frame.minX < rows[index].frame.minX
                rows[index].text =
                    isBefore ? "\(text) \(rows[index].text)" : "\(rows[index].text) \(text)"
                rows[index].frame = rows[index].frame.union(piece.frame)
            } else {
                rows.append(Piece(piece.frame, text, sender: piece.sender))
            }
        }
        return rows
    }

    private static func joins(_ row: Piece, _ piece: Piece) -> Bool {
        let gap = max(
            piece.frame.minX - row.frame.maxX, row.frame.minX - piece.frame.maxX)
        let apart = abs(row.frame.midY - piece.frame.midY)
        return row.sender == nil && piece.sender == nil && gap < 24
            && apart < min(row.frame.height, piece.frame.height) / 2
    }

    /// For the AI; a line of a message never looks like another speaker's.
    var script: String {
        lines.map { line in
            let speaker =
                switch line.speaker {
                case .user: "me"
                case .other: "them"
                case .named(let name): name.replacing(/[\[\]\n]/, with: " ")
                case .unknown: "?"
                }
            return "[\(speaker)] \(line.text.replacing(/\s*\n\s*/, with: " / "))"
        }.joined(separator: "\n")
    }
}
