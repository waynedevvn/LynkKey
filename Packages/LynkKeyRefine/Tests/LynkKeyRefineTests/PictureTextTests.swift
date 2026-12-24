import LynkKeyShared
import Testing

@testable import LynkKeyRefine

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

@Suite("Text in a picture (D47)")
struct PictureTextTests {
    private func piece(_ text: String, x: Double, y: Double) -> PictureText.Piece {
        .init(text: text, box: CGRect(x: x, y: y, width: 0.2, height: 0.04))
    }

    @Test("a dish and its price are one line, from the top down")
    func rows() {
        let text = PictureText.lines([
            piece("32.000đ", x: 0.7, y: 0.612), piece("Trà đào", x: 0.1, y: 0.5),
            piece("Bạc xỉu .........", x: 0.1, y: 0.61), piece("45.000đ", x: 0.7, y: 0.5),
        ])
        #expect(text == "Bạc xỉu  32.000đ\nTrà đào  45.000đ")
    }

    @Test("no text, no lines")
    func none() { #expect(PictureText.lines([]).isEmpty) }
}
