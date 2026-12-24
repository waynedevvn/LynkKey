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

        public init(text: String, box: CGRect) { (self.text, self.box) = (text, box) }
    }

    /// As a person reads: a dish and its price stand on one line, however far apart.
    public static func lines(_ pieces: [Piece]) -> String {
        var rows: [[Piece]] = []
        for piece in pieces.sorted(by: { $0.box.midY > $1.box.midY }) {
            if let last = rows.last?.last,
                abs(last.box.midY - piece.box.midY) < min(last.box.height, piece.box.height) / 2
            {
                rows[rows.count - 1].append(piece)
            } else {
                rows.append([piece])
            }
        }
        return rows.map { row in
            row.sorted { $0.box.minX < $1.box.minX }.map(\.text)
                // The dots that lead to a price.
                .map {
                    $0.replacing(/[.·•…_ ]{4,}/, with: "  ").trimmingCharacters(in: .whitespaces)
                }
                .filter { !$0.isEmpty }.joined(separator: "  ")
        }.filter { !$0.isEmpty }.joined(separator: "\n")
    }
}
