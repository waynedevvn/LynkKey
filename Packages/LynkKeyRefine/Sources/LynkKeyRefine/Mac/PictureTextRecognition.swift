import CoreGraphics
import Vision

extension PictureText {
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
}
