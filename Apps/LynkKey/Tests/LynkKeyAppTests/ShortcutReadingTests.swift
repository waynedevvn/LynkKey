import Foundation
import LynkKeyShared
import Testing

@testable import LynkKey

@Suite("Input source shortcut reading (N5)")
struct ShortcutReadingTests {
    func entry(_ enabled: Bool) -> [String: Any] {
        ["enabled": enabled, "value": ["parameters": [32, 49, 262_144], "type": "standard"]]
    }

    @Test("shortcut, none, unknown")
    func readings() {
        let control = InputSourceShortcut(keys: ["⌃", "Space"], globeKey: false)
        #expect(
            InputSourceShortcut.reading(hotKeys: ["60": entry(true)], fnUsage: nil)
                == .shortcut(control))
        #expect(
            InputSourceShortcut.reading(
                hotKeys: ["60": entry(false), "61": entry(false)], fnUsage: 2) == .none)
        // The 🌐 key alone is a shortcut.
        #expect(
            InputSourceShortcut.reading(
                hotKeys: ["60": entry(false), "61": entry(false)], fnUsage: 1)
                == .shortcut(InputSourceShortcut(keys: [], globeKey: true)))
        // Entries missing: the system default applies, which is not guessed.
        #expect(InputSourceShortcut.reading(hotKeys: [:], fnUsage: 2) == .unknown)
        #expect(InputSourceShortcut.reading(hotKeys: ["60": entry(false)], fnUsage: 2) == .unknown)
        // The 🌐 setting unknown: it may switch input sources.
        #expect(
            InputSourceShortcut.reading(
                hotKeys: ["60": entry(false), "61": entry(false)], fnUsage: nil) == .unknown)
        #expect(InputSourceShortcut.reading(hotKeys: nil, fnUsage: nil) == .unknown)
    }

    @Test("inline text for running sentences")
    func inline() {
        #expect(InputSourceShortcut(keys: ["⌃", "Space"], globeKey: false).inlineText == "⌃Space")
        #expect(InputSourceShortcut(keys: [], globeKey: true).inlineText == "🌐")
        #expect(
            InputSourceShortcut(keys: ["⌃", "Space"], globeKey: true).inlineText == "⌃Space or 🌐")
        #expect(String(format: Catalog.text("%@ or 🌐", "vi"), "⌃Space") == "⌃Space hoặc 🌐")
    }
}
