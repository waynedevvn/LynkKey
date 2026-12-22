import AppKit
import Testing

@testable import DauInputMethodCore

@Suite("Refine shortcut and the English source")
struct RefineTriggerTests {
    @Test("⌃⇧R and nothing else; Caps Lock does not matter")
    func shortcut() {
        #expect(RefineShortcut.matches(keyCode: 0x0F, modifiers: [.control, .shift]))
        #expect(RefineShortcut.matches(keyCode: 0x0F, modifiers: [.control, .shift, .capsLock]))
        for modifiers: NSEvent.ModifierFlags in [
            [], [.shift], [.control], [.control, .shift, .command], [.control, .shift, .option],
        ] {
            #expect(!RefineShortcut.matches(keyCode: 0x0F, modifiers: modifiers))
        }
        #expect(!RefineShortcut.matches(keyCode: 0x0E, modifiers: [.control, .shift]))
    }

    @Test("only the English mode passes keys; an unknown mode types Vietnamese (D18)")
    func mode() {
        let dau = "com.codefastlabs.dau.inputmethod.Dau"
        #expect(InputMode.passesKeys(dau + ".en"))
        for id in [dau + ".vi", dau, "", "garbage", nil] { #expect(!InputMode.passesKeys(id)) }
    }
}
