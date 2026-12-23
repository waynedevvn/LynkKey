import Foundation
import LynkKeyEngine
import Testing

@testable import LynkKeyInputMethodCore

@Suite("In-place mode with a client that answers huge ranges (D18)")
struct InPlaceOddRangeTests {
    static let odd = [
        NSRange(location: 5, length: Int.max - 1), NSRange(location: 5, length: Int.max - 3),
        NSRange(location: Int.max - 1, length: 0), NSRange(location: -3, length: 0),
    ]

    @Test(
        "replacement path: the key that replaces asks once, replaces nothing, does not trap",
        arguments: odd)
    func replacement(_ selection: NSRange) {
        var engine = VietEngine()
        var composer = InPlaceComposer()
        composer.addMarksEnabled = false  // no D20 read: the replacement path only
        let client = OddClient(selection: selection)
        var time = 1.0
        for c in "too".unicodeScalars {
            time += 0.2
            _ = composer.handle(.character(c), time: time, engine: &engine, client: client)
        }
        #expect(client.selectedRangeCalls == 1)
        #expect(client.rangedInserts.isEmpty)
        #expect(client.reads.isEmpty)
        #expect(composer.tracker.followed.caret == nil)
    }

    @Test(
        "reading the word before the caret: a mark key with no word asks once, reads nothing, does not trap (D20)",
        arguments: odd)
    func addMarks(_ selection: NSRange) {
        var engine = VietEngine()
        var composer = InPlaceComposer()
        let client = OddClient(selection: selection)
        let outcome = composer.handle(.character("s"), time: 1.0, engine: &engine, client: client)
        #expect(client.selectedRangeCalls == 1)
        #expect(client.reads.isEmpty)
        #expect(client.rangedInserts.isEmpty)
        #expect(composer.tracker.followed.caret == nil)
        // The key goes in as typed, at the caret (N3).
        #expect(outcome.consumed)
        #expect(client.inserts.map(\.0) == ["s"])
        // Later keys in the session keep working without a trap.
        for (i, c) in "aas ".unicodeScalars.enumerated() {
            _ = composer.handle(
                .character(c), time: 1.2 + Double(i) * 0.2, engine: &engine, client: client)
        }
        #expect(client.rangedInserts.isEmpty)
    }

    @Test("checked word path (D11 on a locked word): a huge answer is not read")
    func lockedWord() {
        var engine = VietEngine()
        var composer = InPlaceComposer()
        composer.addMarksEnabled = false
        let client = OddClient(selection: NSRange(location: 10, length: 0))
        var time = 1.0
        // "tk" is locked by spelling (D30); the next mark key checks the word once.
        for c in "tk".unicodeScalars {
            time += 0.2
            _ = composer.handle(.character(c), time: time, engine: &engine, client: client)
        }
        client.selection = NSRange(location: Int.max - 1, length: 0)
        #expect(engine.isSpellingLocked)
        time += 0.2
        _ = composer.handle(.character("s"), time: time, engine: &engine, client: client)
        #expect(client.reads.isEmpty)
        #expect(client.rangedInserts.isEmpty)
    }
}
