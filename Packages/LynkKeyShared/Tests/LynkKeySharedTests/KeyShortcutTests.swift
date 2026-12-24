import Testing

@testable import LynkKeyShared

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

@Suite("Shortcuts the user can change (D47)")
struct KeyShortcutTests {
    private func key(_ code: UInt16, _ flags: KeyModifiers) -> KeyShortcut {
        KeyShortcut(keyCode: code, key: "X", flags: flags)
    }

    @Test("those keys and nothing else; Caps Lock does not matter")
    func matches() throws {
        let help = try #require(Shortcuts.standard[.help])
        #expect(help.caps == ["⌃", "⇧", "R"])
        // Of the R: each platform has its own codes.
        let code = help.keyCode
        #expect(help.matches(keyCode: code, flags: [.control, .shift]))
        #expect(help.matches(keyCode: code, flags: [.control, .shift, .capsLock]))
        for flags: KeyModifiers in [
            [], [.shift], [.control], [.control, .shift, .command], [.control, .shift, .option],
        ] {
            #expect(!help.matches(keyCode: code, flags: flags))
        }
        #expect(!help.matches(keyCode: code + 1, flags: [.control, .shift]))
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
    func refusals() throws {
        let all = Shortcuts.standard
        let help = try #require(all[.help]).keyCode
        #expect(all.refusal(of: key(8, []), for: .area) == .needsControl)
        #expect(all.refusal(of: key(8, [.shift, .option]), for: .area) == .needsControl)
        #expect(all.refusal(of: key(8, [.command]), for: .area) == .needsControl)
        #expect(all.refusal(of: key(8, [.command, .shift]), for: .area) == nil)
        #expect(all.refusal(of: key(8, [.command, .shift]), for: .help) == .needsControl)
        #expect(all.refusal(of: key(help, [.control, .shift]), for: .area) == .taken(.help))
        #expect(all.refusal(of: key(help, [.control, .shift]), for: .help) == nil)
    }
}
