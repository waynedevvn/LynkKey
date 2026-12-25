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
                        piece($0, found.boundingBox, in: picture)
                    }
                })
        }.value
    }

    private static func piece(
        _ text: VNRecognizedText, _ box: CGRect, in picture: CGImage
    ) -> Piece {
        var piece = Piece(text: text.string, box: box)
        guard let lead = lead(of: text.string),
            let place = (try? text.boundingBox(for: lead))??.boundingBox
        else { return piece }
        piece.lead = look(at: place, in: picture)
        if lead.upperBound < text.string.endIndex {
            let start = min(place.maxX, box.maxX)
            piece.rest = look(
                at: CGRect(x: start, y: box.minY, width: box.maxX - start, height: box.height),
                in: picture)
        }
        return piece
    }

    private static func look(at box: CGRect, in picture: CGImage) -> Look? {
        let (width, height) = (Double(picture.width), Double(picture.height))
        let place = CGRect(
            x: box.minX * width, y: (1 - box.maxY) * height, width: box.width * width,
            height: box.height * height
        ).integral
        guard let part = picture.cropping(to: place) else { return nil }
        var pixels = [UInt8](repeating: 0, count: part.width * part.height * 4)
        let isDrawn = pixels.withUnsafeMutableBytes { bytes in
            guard
                let canvas = CGContext(
                    data: bytes.baseAddress, width: part.width, height: part.height,
                    bitsPerComponent: 8, bytesPerRow: part.width * 4,
                    space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            canvas.draw(part, in: CGRect(x: 0, y: 0, width: part.width, height: part.height))
            return true
        }
        return isDrawn ? Look(pixels: pixels) : nil
    }
}
