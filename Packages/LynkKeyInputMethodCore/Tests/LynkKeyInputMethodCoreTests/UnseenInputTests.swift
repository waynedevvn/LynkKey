import Foundation
import Testing

@testable import LynkKeyInputMethodCore

@Suite("Keys and clicks a terminal keeps to itself (D43)")
struct UnseenInputTests {
    /// The system's counts, and an input method that sees some of what they count.
    private final class Desk {
        var now = 100.0
        var counts = UnseenInput.Reading(keys: .max, clicks: 7, lastKey: 0)
        var unseen = UnseenInput()

        func press() {
            counts.keys &+= 1
            counts.lastKey = now
        }
        func key(after wait: TimeInterval = 0.1, counted: Bool = true) -> Bool {
            pause(wait)
            let time = now
            if counted { press() }
            return unseen.key(at: time, counts)
        }
        func pause(_ time: TimeInterval) {
            // The input method looks once its keys have rested.
            if time > UnseenInput.settle {
                now += UnseenInput.settle
                unseen.rested(counts, at: now)
                now += time - UnseenInput.settle
            } else {
                now += time
            }
        }
    }

    @Test("typing, with pauses, and with a count that lags")
    func typing() {
        let desk = Desk()
        for wait in [0.1, 0.1, 2, 0.05, 0.6, 0.45] {
            let isUnseen = desk.key(after: wait)
            #expect(!isUnseen)
        }
        let isLate = desk.key(after: 1, counted: false)
        #expect(!isLate)
    }

    @Test("a shortcut the terminal's menu took")
    func shortcut() {
        for counted in [true, false] {
            let desk = Desk()
            _ = desk.key()
            desk.pause(1)
            desk.press()
            let isUnseen = desk.key(after: 0.3, counted: counted)
            #expect(isUnseen)
            let isAgain = desk.key(after: 1)
            #expect(!isAgain)
        }
    }

    @Test("asked too early, it tells how long is left")
    func early() {
        let desk = Desk()
        _ = desk.key()
        let left = desk.unseen.rested(desk.counts, at: desk.now + 0.1)
        #expect(left.map { abs($0 - 0.3) < 0.001 } == true)
        let none = desk.unseen.rested(desk.counts, at: desk.now + 0.4)
        #expect(none == nil)
    }

    @Test("a click, however soon")
    func click() {
        let desk = Desk()
        _ = desk.key()
        desk.counts.clicks += 1
        let isUnseen = desk.key(after: 0.05)
        #expect(isUnseen)
        let isAgain = desk.key(after: 0.05)
        #expect(!isAgain)
    }

    @Test("a key already typed behind this one is no unseen one")
    func typedAhead() {
        let desk = Desk()
        _ = desk.key()
        desk.pause(1)
        let time = desk.now
        desk.press()
        desk.now += 0.008
        desk.press()
        let isUnseen = desk.unseen.key(at: time, desk.counts)
        #expect(!isUnseen)
    }
}
