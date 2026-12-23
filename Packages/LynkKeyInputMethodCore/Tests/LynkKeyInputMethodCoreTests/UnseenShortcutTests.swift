import AppKit
import Testing

@testable import LynkKeyInputMethodCore

@Suite("UnseenShortcut: a ⌘ shortcut the app ran without the input method seeing the key (D11)")
struct UnseenShortcutTests {
    @Test("⌘ down then up with no key in between: a shortcut may have run")
    func commandWithNoKey() {
        var watch = UnseenShortcut()
        let ran1 = watch.modifiersChanged(.command)
        #expect(!ran1)
        let ran2 = watch.modifiersChanged([])
        #expect(ran2)
    }

    @Test("⌘ down, a ⌘ key the input method sees, ⌘ up: nothing more to do")
    func commandWithSeenKey() {
        var watch = UnseenShortcut()
        _ = watch.modifiersChanged(.command)
        watch.noteEvent(modifiers: .command)
        let ran3 = watch.modifiersChanged([])
        #expect(!ran3)
    }

    @Test("a key or click without ⌘ does not count, before ⌘ goes down or after the last ⌘ up")
    func eventWithoutCommand() {
        var watch = UnseenShortcut()
        watch.noteEvent(modifiers: [])
        watch.noteEvent(modifiers: .shift)
        _ = watch.modifiersChanged(.command)
        let ran4 = watch.modifiersChanged([])
        #expect(ran4)
    }

    @Test("Chrome order: the ⌘ key arrives before ⌘ goes down, and the next keys before ⌘ goes up")
    func lateModifierEvents() {
        var watch = UnseenShortcut()
        watch.noteEvent(modifiers: .command)
        _ = watch.modifiersChanged(.command)
        let first = watch.modifiersChanged([])
        #expect(!first)
        watch.noteEvent(modifiers: [.command, .shift])
        watch.noteEvent(modifiers: [])
        _ = watch.modifiersChanged([.command, .shift])
        let second = watch.modifiersChanged([])
        #expect(!second)
    }

    @Test("a seen ⌘ key counts for one ⌘ up only")
    func seenKeyCountsOnce() {
        var watch = UnseenShortcut()
        _ = watch.modifiersChanged(.command)
        watch.noteEvent(modifiers: .command)
        watch.noteEvent(modifiers: .command)
        _ = watch.modifiersChanged([])
        _ = watch.modifiersChanged(.command)
        let next = watch.modifiersChanged([])
        #expect(next)
    }

    @Test("⇧ alone never counts, and ⇧ going up while ⌘ stays down does not end the shortcut")
    func otherModifiers() {
        var watch = UnseenShortcut()
        let ran5 = watch.modifiersChanged(.shift)
        #expect(!ran5)
        let ran6 = watch.modifiersChanged([])
        #expect(!ran6)
        let ran7 = watch.modifiersChanged([.command, .shift])
        #expect(!ran7)
        let ran8 = watch.modifiersChanged(.command)
        #expect(!ran8)
        let ran9 = watch.modifiersChanged([])
        #expect(ran9)
    }

    @Test("⌘ held across an activation belongs to the other app")
    func resetForgetsHeldCommand() {
        var watch = UnseenShortcut()
        _ = watch.modifiersChanged(.command)
        watch.reset()
        let ran10 = watch.modifiersChanged([])
        #expect(!ran10)
    }
}
