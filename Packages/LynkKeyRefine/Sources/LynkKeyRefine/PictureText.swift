import LynkKeyShared

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

/// The text in a picture, read on this computer: the picture is sent nowhere.
public enum PictureText {
    /// A piece of text and where it is; from 0 to 1, up from the lower left.
    public struct Piece: Equatable, Sendable {
        public var text: String
        public var box: CGRect
        /// Of the pixels under `PictureText.lead(of:)` and under the letters after it; nil when not
        /// looked at.
        public var lead: Look?
        public var rest: Look?

        public init(text: String, box: CGRect, lead: Look? = nil, rest: Look? = nil) {
            (self.text, self.box, self.lead, self.rest) = (text, box, lead, rest)
        }
    }

    /// As a person reads: a dish and its price stand on one line, however far apart, and what stands
    /// apart, such as two messages of a chat, has an empty line between.
    public static func lines(_ pieces: [Piece]) -> String {
        var rows: [[Piece]] = []
        for piece in withoutCutPrint(pieces).sorted(by: { $0.box.midY > $1.box.midY }) {
            if let last = rows.last?.last,
                abs(last.box.midY - piece.box.midY) < min(last.box.height, piece.box.height) / 2
            {
                rows[rows.count - 1].append(piece)
            } else {
                rows.append([piece])
            }
        }
        let steps = zip(rows, rows.dropFirst()).map { above, below in
            above[0].box.midY - below[0].box.midY
        }
        // From one line to the next inside a paragraph: some steps are wider, few are narrower.
        let step = steps.sorted().dropFirst(steps.count / 4).first ?? 0
        var text = ""
        let ordered = withoutIcons(rows.map { row in row.sorted { $0.box.minX < $1.box.minX } })
        for (index, row) in ordered.enumerated() {
            let line =
                row
                // The dots that lead to a price.
                .map {
                    $0.replacing(/[.·•…_ ]{4,}/, with: "  ").trimmingCharacters(in: .whitespaces)
                }
                .filter { !$0.isEmpty }.joined(separator: "  ")
            guard !line.isEmpty else { continue }
            if !text.isEmpty { text += steps[index - 1] > step * 1.5 ? "\n\n" : "\n" }
            text += line
        }
        return text
    }

    /// Print much smaller than the rest that the edge of the picture cuts, such as the foot of a
    /// photo above the first message, is read as letters that say nothing.
    private static func withoutCutPrint(_ pieces: [Piece]) -> [Piece] {
        let heights = pieces.map(\.box.height).sorted()
        guard !heights.isEmpty else { return [] }
        let usual = heights[heights.count / 2]
        return pieces.filter { piece in
            piece.box.height >= usual / 2 || (piece.box.minY > 0.005 && piece.box.maxY < 0.995)
        }
    }
}
