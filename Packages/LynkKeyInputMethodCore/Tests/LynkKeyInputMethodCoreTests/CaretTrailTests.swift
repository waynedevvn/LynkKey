import CoreGraphics
import Foundation
import Testing

@testable import LynkKeyInputMethodCore

@Suite("Where words are, told by the caret alone (D46)")
struct CaretTrailTests {
    private func caret(_ x: CGFloat, _ y: CGFloat) -> CGRect {
        CGRect(x: x, y: y, width: 1, height: 20)
    }

    /// "chị sem " on one line, "giúp" on the next.
    private func trail(secondLine y: CGFloat = 80) -> CaretTrail {
        var trail = CaretTrail()
        for (position, x) in [(0, 10.0), (3, 34), (4, 38), (7, 70)] {
            trail.note(position, caret(x, 100))
        }
        trail.note(8, caret(10, y))
        trail.note(12, caret(40, y))
        return trail
    }

    @Test("a word whose two ends were noted")
    func word() {
        let trail = trail()
        #expect(
            trail.rect(of: NSRange(location: 4, length: 3))
                == CGRect(x: 38, y: 100, width: 32, height: 20))
        #expect(trail.rect(of: NSRange(location: 8, length: 4))?.minY == 80)
        #expect(trail.rect(of: NSRange(location: 5, length: 2)) == nil)
        #expect(trail.rect(of: NSRange(location: 4, length: 8)) == nil)
    }

    @Test("the lines a text stands on")
    func lines() {
        #expect(
            trail().lines(of: NSRange(location: 0, length: 12)) == [
                CGRect(x: 10, y: 100, width: 61, height: 20),
                CGRect(x: 10, y: 80, width: 31, height: 20),
            ])
        #expect(trail().lines(of: NSRange(location: 20, length: 5)).isEmpty)
    }

    @Test("a field that grows upwards takes the lines before with it")
    func grows() {
        let trail = trail(secondLine: 100)
        #expect(trail.rect(of: NSRange(location: 4, length: 3))?.minY == 120)
        #expect(trail.rect(of: NSRange(location: 8, length: 4))?.minY == 100)
    }

    @Test("an edit drops what came after it")
    func edit() {
        var trail = trail()
        trail.note(3, caret(34, 100))
        #expect(trail.rect(of: NSRange(location: 0, length: 3)) != nil)
        #expect(trail.rect(of: NSRange(location: 4, length: 3)) == nil)
        #expect(trail.rect(of: NSRange(location: 8, length: 4)) == nil)
    }
}
