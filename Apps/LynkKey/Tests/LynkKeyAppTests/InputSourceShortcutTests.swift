import Foundation
import LynkKeyShared
import Testing

@testable import LynkKey

@Suite("Input source shortcut")
struct InputSourceShortcutTests {
    func entry(_ enabled: Bool, _ character: Int, _ keyCode: Int, _ flags: Int) -> [String: Any] {
        [
            "enabled": enabled,
            "value": ["parameters": [character, keyCode, flags], "type": "standard"],
        ]
    }

    @Test("⌃Space and ⌃⌥Space (macOS defaults for entries 60 and 61)")
    func defaults() {
        #expect(InputSourceShortcut.keycaps(from: entry(true, 32, 49, 262_144)) == ["⌃", "Space"])
        #expect(
            InputSourceShortcut.keycaps(from: entry(true, 32, 49, 786_432)) == ["⌃", "⌥", "Space"])
    }

    @Test("letters, modifiers order, disabled and malformed entries")
    func others() {
        #expect(
            InputSourceShortcut.keycaps(from: entry(true, 107, 40, 1_179_648)) == ["⇧", "⌘", "K"])
        #expect(InputSourceShortcut.keycaps(from: entry(false, 32, 49, 262_144)) == nil)
        #expect(InputSourceShortcut.keycaps(from: ["enabled": true]) == nil)
        #expect(InputSourceShortcut.keycaps(from: entry(true, 65_535, 999, 262_144)) == nil)
    }
}
