import AppKit
import Testing

@testable import LynkKeyRefine

@Suite("Text read from a picture (D47)")
struct PictureTextRecognitionTests {
    @Test("reads Vietnamese from a picture of a menu")
    @MainActor
    func vietnamese() async throws {
        let image = NSImage(size: NSSize(width: 560, height: 160))
        image.lockFocus()
        NSColor.white.setFill()
        NSRect(origin: .zero, size: image.size).fill()
        for (index, line) in ["Cà phê sữa đá", "Nước mía tắc"].enumerated() {
            (line as NSString).draw(
                at: NSPoint(x: 24, y: 90 - 60 * index),
                withAttributes: [
                    .font: NSFont.systemFont(ofSize: 34), .foregroundColor: NSColor.black,
                ])
        }
        image.unlockFocus()
        let picture = try #require(image.cgImage(forProposedRect: nil, context: nil, hints: nil))
        #expect(try await PictureText.read(picture) == "Cà phê sữa đá\nNước mía tắc")
    }
}
