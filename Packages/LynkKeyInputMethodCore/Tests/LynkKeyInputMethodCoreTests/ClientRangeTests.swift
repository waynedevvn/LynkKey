import Foundation
import Testing

@testable import LynkKeyInputMethodCore

@Suite("Client ranges past the limit (D18: no overflow trap)")
struct ClientRangeTests {
    let notFound = NSRange(location: NSNotFound, length: NSNotFound)

    @Test(
        "negative, huge and NSNotFound answers are no document access; the limit itself is usable")
    func sanitized() {
        let limit = ClientRange.limit
        #expect(
            ClientRange.sanitized(NSRange(location: 5, length: 0))
                == NSRange(location: 5, length: 0))
        #expect(
            ClientRange.sanitized(NSRange(location: limit, length: 0))
                == NSRange(location: limit, length: 0))
        #expect(
            ClientRange.sanitized(NSRange(location: limit - 3, length: 3))
                == NSRange(location: limit - 3, length: 3))
        for odd in [
            NSRange(location: limit, length: 1), NSRange(location: limit + 1, length: 0),
            NSRange(location: 5, length: Int.max - 1), NSRange(location: 5, length: Int.max - 3),
            NSRange(location: Int.max - 1, length: 0), NSRange(location: -1, length: 0),
            NSRange(location: 3, length: -1), NSRange(location: Int.min, length: Int.max),
            NSRange(location: NSNotFound, length: 0), NSRange(location: 0, length: NSNotFound),
        ] {
            #expect(ClientRange.sanitized(odd) == notFound)
        }
    }

    @Test("saturating arithmetic clamps instead of trapping")
    func saturating() {
        #expect(Int.max.addingSaturated(1) == .max)
        #expect(Int.min.addingSaturated(-1) == .min)
        #expect(Int.min.subtractingSaturated(1) == .min)
        #expect(Int.max.subtractingSaturated(-1) == .max)
        #expect(5.addingSaturated(-7) == -2)
        #expect(5.subtractingSaturated(7) == -2)
    }

    @Test("plan: {5, Int.max-1} with deleteCount 2 is unsupported, not a trap")
    func hugeLength() {
        let t = CursorTracker()
        #expect(
            t.plan(selection: NSRange(location: 5, length: Int.max - 1), deleteCount: 2)
                == .unsupported)
        #expect(
            t.plan(selection: NSRange(location: 5, length: Int.max - 3), deleteCount: 1)
                == .unsupported)
        #expect(
            t.plan(selection: NSRange(location: Int.max - 1, length: 0), deleteCount: 1)
                == .unsupported)
        #expect(t.plan(selection: NSRange(location: -4, length: 0), deleteCount: 1) == .unsupported)
        // At the limit the arithmetic is still exact.
        let limit = ClientRange.limit
        #expect(
            t.plan(selection: NSRange(location: limit, length: 0), deleteCount: 2)
                == .replace(NSRange(location: limit - 2, length: 2)))
    }

    @Test("didReplace with {5, Int.max-3} forgets the position instead of trapping")
    func didReplaceHuge() {
        var t = CursorTracker()
        t.anchor(at: 5)
        t.didReplace(NSRange(location: 5, length: Int.max - 3), text: "â")
        #expect(t.followed.caret == nil && t.predictedCaret == nil && t.followed.edits.isEmpty)
        t.didReplace(NSRange(location: 2, length: 1), text: "a", cursor: Int.max)
        #expect(t.followed.caret == nil)
    }

    @Test("anchor at {Int.max-1} then two units typed: no trap, no position")
    func anchorHuge() {
        var t = CursorTracker()
        t.anchor(at: Int.max - 1)
        #expect(t.followed.caret == nil)
        t.typedAtCaret("a")
        t.typedAtCaret("b")
        #expect(t.followed.caret == nil && t.predictedCaret == nil)
    }

    @Test("a position pushed past the limit by an insertion is forgotten")
    func pastLimit() {
        var t = CursorTracker()
        let limit = ClientRange.limit
        guard
            case .replace(let range) = t.plan(
                selection: NSRange(location: limit, length: 0), deleteCount: 1)
        else {
            Issue.record("expected a replacement at the limit")
            return
        }
        t.didReplace(range, text: "ôô")
        #expect(t.followed.caret == nil)
        #expect(t.predictedCaret == nil)
        t.didInsertAtCursor("abc")
        #expect(t.predictedCaret == nil && t.followed.caret == nil)
    }

    @Test("rebuild with a huge answer proves nothing")
    func rebuildHuge() {
        var t = CursorTracker()
        t.anchor(at: 3)
        t.typedAtCaret("a")
        #expect(
            t.rebuild(
                Array("to".utf16), at: NSRange(location: Int.max - 1, length: 0),
                accept: { _ in true }) == nil)
        #expect(
            t.rebuild(
                Array("to".utf16), at: NSRange(location: Int.min, length: 0), accept: { _ in true })
                == nil)
    }
}
