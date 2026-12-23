import AppKit
import Testing

@testable import LynkKeyInputMethodCore

/// The Chrome sequences are those of the Debug logs of `regression.sh` in Chrome 159
/// (`docs/internal/research/ChromeShortcutOrder.md` section 1.3): each step is the key, the
/// event's modifiers, what the keyboard held as the input method handled it, and the time in ms.
/// The logs give the keyboard's ⌘ only; its ⇧ is inferred the same way.
@Suite(
    "ModifierCopies: modifier changes a client sends again, and the copy after a ⌘ shortcut (D11)")
struct ModifierCopiesTests {
    private static let command: UInt16 = 0x37
    private static let shift: UInt16 = 0x38
    private static let rightShift: UInt16 = 0x3C

    private typealias Step = (
        key: UInt16, flags: NSEvent.ModifierFlags, held: NSEvent.ModifierFlags, ms: Double
    )

    /// Lets `#expect` call the mutating methods.
    private final class Client {
        var copies = ModifierCopies()
        init() {}
        func changes(_ steps: [Step]) -> [ModifierCopies.Change] {
            var result: [ModifierCopies.Change] = []
            for step in steps {
                result.append(
                    copies.changed(
                        to: step.flags, keyCode: step.key, keyboardHolds: step.held,
                        at: step.ms / 1000))
            }
            return result
        }
        func shortcutKey() -> Bool { copies.shortcutKey() }
        var waits: Bool { copies.waitsForShortcut }
    }

    @Test("idle page: each change comes again at once, and the ⌘ release copy ends the wait")
    func idlePage() {
        let c = Client()
        #expect(
            c.changes([
                (Self.command, .command, .command, 2465.5),
                (Self.command, .command, .command, 2466.2),
            ])
                == [.keyboard, .copy])
        #expect(c.shortcutKey())
        #expect(
            c.changes([(Self.command, [], [], 2543.0), (Self.command, [], [], 2543.7)])
                == [.keyboard, .copyAfterShortcut])
        #expect(!c.waits)
    }

    /// `select-all` with `--busy 900:1000`: the copies of the capital's ⇧ came 520 ms late, and
    /// "C" and "h" were typed before the page returned ⌘A.
    @Test(
        "busy page: late copies teach that the client sends copies, and only the ⌘ release after the key ends the wait"
    )
    func busyPage() {
        let c = Client()
        #expect(
            c.changes([
                (Self.shift, .shift, .shift, 0), (Self.shift, [], [], 28.6),
                (Self.shift, .shift, [], 550.7), (Self.shift, [], [], 551.5),
            ])
                == [.keyboard, .keyboard, .copy, .copy])
        #expect(c.changes([(Self.command, .command, .command, 2312.0)]) == [.keyboard])
        #expect(c.shortcutKey())
        #expect(
            c.changes([
                (Self.command, [], [], 2367.1), (Self.shift, .shift, .shift, 2373.2),
                (Self.shift, [], [], 2445.4),
            ]) == [.keyboard, .keyboard, .keyboard])
        #expect(c.changes([(Self.command, .command, [], 2551.7)]) == [.copy])
        #expect(c.waits)
        #expect(c.changes([(Self.command, [], [], 2554.0)]) == [.copyAfterShortcut])
        #expect(
            c.changes([(Self.shift, .shift, [], 2554.8), (Self.shift, [], [], 2555.5)]) == [
                .copy, .copy,
            ])
    }

    @Test("a ⇧ release copied after the shortcut key but typed before it does not end the wait")
    func copyOfEarlierRelease() {
        let c = Client()
        _ = c.changes([
            (Self.shift, .shift, .shift, 0), (Self.shift, .shift, .shift, 1),
            (Self.shift, [], [], 50),
            (Self.shift, [], [], 51), (Self.shift, .shift, .shift, 300), (Self.shift, [], [], 360),
            (Self.command, .command, .command, 400),
        ])
        #expect(c.shortcutKey())
        _ = c.changes([(Self.command, [], [], 480)])
        #expect(
            c.changes([
                (Self.shift, .shift, [], 700), (Self.shift, [], [], 701),
                (Self.command, .command, [], 702),
            ])
                == [.copy, .copy, .copy])
        #expect(c.waits)
        #expect(c.changes([(Self.command, [], [], 703)]) == [.copyAfterShortcut])
    }

    /// `undo-redo` at 10 ms: the keyboard state lags the events, and ⌘⇧Z follows ⌘Z.
    @Test("⌘Z then ⌘⇧Z at 10 ms: each wait ends at the copy of the ⌘ release after its own key")
    func undoThenRedo() {
        let c = Client()
        #expect(
            c.changes([
                (Self.command, .command, .command, 957.0),
                (Self.command, .command, .command, 958.6),
            ])
                == [.keyboard, .copy])
        #expect(c.shortcutKey())
        #expect(
            c.changes([(Self.command, [], .command, 965.6), (Self.command, [], [], 970.0)])
                == [.keyboard, .copyAfterShortcut])
        #expect(
            c.changes([
                (Self.command, .command, [], 972.7), (Self.shift, [.command, .shift], [], 973.3),
            ])
                == [.keyboard, .keyboard])
        #expect(c.shortcutKey())
        #expect(
            c.changes([
                (Self.command, .command, [], 975.7), (Self.shift, [.command, .shift], [], 976.3),
                (Self.shift, .command, [], 1023.8), (Self.command, [], [], 1024.6),
            ])
                == [.copy, .copy, .keyboard, .keyboard])
        #expect(
            c.changes([(Self.shift, .command, [], 1028.7), (Self.command, [], [], 1029.2)])
                == [.copy, .copyAfterShortcut])
    }

    /// `undo-redo` with `--busy 900:1000`: the ⌘ press of ⌘⇧Z is handled when the keyboard
    /// already holds ⇧ too, and every copy comes after the space.
    @Test(
        "busy page, ⌘Z then ⌘⇧Z: a ⌘ press handled behind the keyboard is the keyboard's, and the wait ends"
    )
    func undoThenRedoBusy() {
        let c = Client()
        _ = c.changes([
            (Self.shift, .shift, .shift, 0), (Self.shift, [], [], 32.7),
            (Self.shift, .shift, [], 760.3),
            (Self.shift, [], [], 761.1),
        ])
        #expect(c.changes([(Self.command, .command, .command, 2372.8)]) == [.keyboard])
        #expect(c.shortcutKey())
        #expect(
            c.changes([
                (Self.command, [], [], 2433.7),
                (Self.command, .command, [.command, .shift], 2448.2),
                (Self.shift, [.command, .shift], [.command, .shift], 2456.2),
            ])
                == [.keyboard, .keyboard, .keyboard])
        #expect(c.shortcutKey())
        #expect(
            c.changes([(Self.shift, .command, [], 2518.0), (Self.command, [], [], 2522.9)]) == [
                .keyboard, .keyboard,
            ])
        #expect(
            c.changes([
                (Self.command, .command, [], 2762.0), (Self.command, [], [], 2764.6),
                (Self.command, .command, [], 2765.4), (Self.shift, [.command, .shift], [], 2765.8),
                (Self.shift, .command, [], 2817.7), (Self.command, [], [], 2818.1),
            ])
                == [.copy, .copy, .copy, .copy, .copy, .copyAfterShortcut])
    }

    @Test("TextEdit sends nothing again: no wait")
    func noCopies() {
        let c = Client()
        #expect(
            c.changes([
                (Self.command, .command, .command, 0), (Self.command, [], [], 80),
                (Self.shift, .shift, .shift, 200), (Self.shift, [], [], 260),
            ])
                == [.keyboard, .keyboard, .keyboard, .keyboard])
        #expect(!c.copies.sendsCopies)
        #expect(!c.shortcutKey())
    }

    /// The 10 ms `undo-redo` sequence with Chrome's copies taken out, as TextEdit sends it, with
    /// the keyboard state a change late: every change is the keyboard's.
    @Test("TextEdit at 10 ms with the keyboard state lagging: nothing is a copy")
    func laggingKeyboardState() {
        let c = Client()
        #expect(
            c.changes([
                (Self.command, .command, .command, 957.0), (Self.command, [], .command, 965.6),
                (Self.command, .command, [], 972.7), (Self.shift, [.command, .shift], [], 973.3),
                (Self.shift, .command, [], 1023.8), (Self.command, [], [], 1024.6),
                (Self.command, .command, [], 1031.0), (Self.command, [], .command, 1038.0),
            ])
                == Array(repeating: .keyboard, count: 8))
        #expect(!c.copies.sendsCopies)
    }

    @Test("releasing one ⇧ while the other is held is the keyboard's")
    func overlappingShiftRelease() {
        let c = Client()
        #expect(
            c.changes([
                (Self.shift, .shift, .shift, 0), (Self.rightShift, .shift, .shift, 50),
                (Self.shift, .shift, .shift, 100), (Self.rightShift, [], [], 150),
            ])
                == Array(repeating: .keyboard, count: 4))
        #expect(!c.copies.sendsCopies)
    }

    @Test("TextEdit at 10 ms: a lagging ⇧ long after an earlier capital is the keyboard's")
    func laggingLongAfterEarlierChange() {
        let c = Client()
        #expect(
            c.changes([
                (Self.shift, .shift, .shift, 0), (Self.shift, [], [], 20),
                (Self.command, .command, .command, 200), (Self.command, [], [], 220),
                (Self.shift, .shift, [], 225),
            ])
                == Array(repeating: .keyboard, count: 5))
        #expect(!c.copies.sendsCopies)
    }

    /// Raw flags of a real keyboard: the class bit with the bit of the key's side.
    private static let leftShift = NSEvent.ModifierFlags(
        rawValue: NSEvent.ModifierFlags.shift.rawValue | 0x02)
    private static let rightShiftDown = NSEvent.ModifierFlags(
        rawValue: NSEvent.ModifierFlags.shift.rawValue | 0x04)
    private static let bothShifts = NSEvent.ModifierFlags(
        rawValue: NSEvent.ModifierFlags.shift.rawValue | 0x06)

    @Test("a real keyboard: releasing the left ⇧ while the right one is held is the keyboard's")
    func overlappingShiftsWithSides() {
        let c = Client()
        #expect(
            c.changes([
                (Self.shift, Self.leftShift, .shift, 0),
                (Self.rightShift, Self.bothShifts, .shift, 50),
                (Self.shift, Self.rightShiftDown, .shift, 100), (Self.rightShift, [], [], 150),
            ])
                == Array(repeating: .keyboard, count: 4))
        #expect(!c.copies.sendsCopies)
    }

    @Test("Caps Lock and Fn pressed twice are the keyboard's")
    func untrackedKeys() {
        let c = Client()
        #expect(
            c.changes([
                (0x39, .capsLock, .capsLock, 0), (0x39, [], [], 500),
                (0x3F, .function, .function, 1000),
                (0x3F, [], [], 1100), (0x3F, .function, .function, 1500),
            ])
                == Array(repeating: .keyboard, count: 5))
        #expect(!c.copies.sendsCopies)
    }

    /// ⌘⇧Z held 200 ms, ⌘ released 2 ms after ⇧: as the input method handles the ⇧ release, the
    /// keyboard already holds nothing.
    @Test("a ⇧ release handled after ⌘ went up is the keyboard's, at the second ⌘⇧Z too")
    func shiftReleaseBehindKeyboard() {
        let c = Client()
        let redo: [Step] = [
            (Self.command, .command, .command, 0),
            (Self.shift, [.command, .shift], [.command, .shift], 20),
            (Self.shift, .command, [], 222), (Self.command, [], [], 224),
        ]
        #expect(
            c.changes(redo + redo.map { ($0.key, $0.flags, $0.held, $0.ms + 1000) })
                == Array(repeating: .keyboard, count: 8))
        #expect(!c.copies.sendsCopies)
    }

    @Test(
        "the other ⇧ pressed while one is held is the keyboard's, even after an earlier press of it"
    )
    func bothShiftKeys() {
        let c = Client()
        #expect(
            c.changes([
                (Self.rightShift, .shift, .shift, 0), (Self.rightShift, [], [], 80),
                (Self.shift, .shift, .shift, 500), (Self.rightShift, .shift, .shift, 520),
            ])
                == Array(repeating: .keyboard, count: 4))
        #expect(!c.copies.sendsCopies)
    }

    @Test("a client that sends copies, seen first at the shortcut key: no wait for that shortcut")
    func notLearnedYet() {
        let c = Client()
        _ = c.changes([(Self.command, .command, .command, 0)])
        #expect(!c.shortcutKey())
    }

    @Test("a lost copy: the next copies still match, and the wait still ends")
    func lostCopy() {
        let c = Client()
        _ = c.changes([
            (Self.shift, .shift, .shift, 0), (Self.shift, .shift, .shift, 1),
            (Self.shift, [], [], 60),
            (Self.command, .command, .command, 500),
        ])
        #expect(c.shortcutKey())
        _ = c.changes([(Self.command, [], [], 580)])
        #expect(
            c.changes([(Self.command, .command, [], 800), (Self.command, [], [], 801)]) == [
                .copy, .copyAfterShortcut,
            ])
    }

    @Test("after a wait runs out, keys are held again only once a ⌘ change came again")
    func waitRanOut() {
        let c = Client()
        _ = c.changes([(Self.shift, .shift, .shift, 0), (Self.shift, .shift, .shift, 1)])
        #expect(c.shortcutKey())
        c.copies.waitRanOut()
        _ = c.changes([(Self.shift, [], [], 100), (Self.shift, [], [], 101)])
        #expect(!c.shortcutKey())
        _ = c.changes([
            (Self.command, .command, .command, 200), (Self.command, .command, .command, 201),
        ])
        #expect(c.shortcutKey())
    }

    @Test("copies still to come after a deactivation are the keyboard's")
    func deactivation() {
        let c = Client()
        _ = c.changes([
            (Self.shift, .shift, .shift, 0), (Self.shift, .shift, .shift, 1),
            (Self.command, .command, .command, 10),
        ])
        c.copies.deactivate()
        #expect(c.changes([(Self.command, .command, [], 20)]) == [.keyboard])
    }

    @Test(
        "a lost copy of a ⌘ release: the ⌘ release copy after the shortcut key still ends the wait")
    func lostCommandCopy() {
        let c = Client()
        _ = c.changes([
            (Self.shift, .shift, .shift, 0), (Self.shift, .shift, .shift, 1),
            (Self.command, .command, .command, 100), (Self.command, .command, .command, 101),
            (Self.command, [], [], 200), (Self.command, .command, .command, 400),
        ])
        #expect(c.shortcutKey())
        _ = c.changes([(Self.command, [], [], 480)])
        #expect(
            c.changes([(Self.command, .command, [], 700), (Self.command, [], [], 701)]) == [
                .copy, .copyAfterShortcut,
            ])
    }
}
