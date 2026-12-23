import AppKit
import Testing

@testable import LynkKeyShared

@Suite("Shortcuts the user can change (D47)")
struct KeyShortcutTests {
    private func key(_ code: UInt16, _ flags: NSEvent.ModifierFlags) -> KeyShortcut {
        KeyShortcut(keyCode: code, key: "X", flags: flags)
    }

    @Test("those keys and nothing else; Caps Lock does not matter")
    func matches() throws {
        let help = try #require(Shortcuts.standard[.help])
        #expect(help.caps == ["⌃", "⇧", "R"])
        #expect(help.matches(keyCode: 0x0F, flags: [.control, .shift]))
        #expect(help.matches(keyCode: 0x0F, flags: [.control, .shift, .capsLock]))
        for flags: NSEvent.ModifierFlags in [
            [], [.shift], [.control], [.control, .shift, .command], [.control, .shift, .option],
        ] {
            #expect(!help.matches(keyCode: 0x0F, flags: flags))
        }
        #expect(!help.matches(keyCode: 0x0E, flags: [.control, .shift]))
    }

    @Test("one off stays off; a missing or broken one is the standard one")
    func coding() throws {
        var shortcuts = Shortcuts.standard
        shortcuts[.area] = nil
        shortcuts[.help] = key(7, [.control, .option])
        let saved = try JSONEncoder().encode(shortcuts)
        #expect(try JSONDecoder().decode(Shortcuts.self, from: saved) == shortcuts)
        let broken = Data(#"{"help":3,"area":null}"#.utf8)
        let read = try JSONDecoder().decode(Shortcuts.self, from: broken)
        #expect(read[.help] == Shortcuts.standard[.help])
        #expect(read[.translate] == Shortcuts.standard[.translate])
        #expect(read[.area] == nil)
    }

    @Test("keys that type, copy or do another job of Lynk Key are refused")
    func refusals() {
        let all = Shortcuts.standard
        #expect(all.refusal(of: key(8, []), for: .area) == .needsControl)
        #expect(all.refusal(of: key(8, [.shift, .option]), for: .area) == .needsControl)
        #expect(all.refusal(of: key(8, [.command]), for: .area) == .needsControl)
        #expect(all.refusal(of: key(8, [.command, .shift]), for: .area) == nil)
        #expect(all.refusal(of: key(8, [.command, .shift]), for: .help) == .needsControl)
        #expect(all.refusal(of: key(0x0F, [.control, .shift]), for: .area) == .taken(.help))
        #expect(all.refusal(of: key(0x0F, [.control, .shift]), for: .help) == nil)
    }
}
