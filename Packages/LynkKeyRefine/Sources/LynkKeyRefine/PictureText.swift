import CoreGraphics
import Foundation
import Vision

/// The text in a picture, read on this Mac: the picture is sent nowhere.
public enum PictureText {
    /// A piece of text and where it is; from 0 to 1, up from the lower left.
    struct Piece: Equatable, Sendable {
        var text: String
        var box: CGRect
    }

    /// Empty when there is none.
    public static func read(_ picture: CGImage) async throws -> String {
        try await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.automaticallyDetectsLanguage = true
            request.recognitionLanguages = ["vi-VT", "en-US"]
            try VNImageRequestHandler(cgImage: picture).perform([request])
            return lines(
                (request.results ?? []).compactMap { found in
                    found.topCandidates(1).first.map {
                        Piece(text: $0.string, box: found.boundingBox)
                    }
                })
        }.value
    }

    /// As a person reads: a dish and its price stand on one line, however far apart.
    static func lines(_ pieces: [Piece]) -> String {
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
