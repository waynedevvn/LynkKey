import Foundation
import LynkKeyShared
import Testing

@testable import LynkKey

@MainActor
@Suite("Shortcut drawn as keycaps in onboarding sentences (N5)")
struct ShortcutSentenceTests {
    let control = InputSourceShortcut(keys: ["⌃", "Space"], globeKey: false)
    let marker = ShortcutSentence.marker

    @Test("the Done sentence splits around the keys, in English and Vietnamese")
    func doneSentence() throws {
        let english = ChooseLynkKeyLine.sentence(englishLayout: "U.S.")
        let parts = try #require(ShortcutSentence.parts(of: english))
        #expect(
            parts
                == ShortcutSentence.Parts(
                    before: "Choose Lynk Key from the Input menu, or press",
                    after: "to switch between Lynk Key and “U.S.”.",
                    spaceBefore: true, spaceAfter: true))
        #expect(
            ShortcutSentence.spoken(english, shortcut: control)
                == "Choose Lynk Key from the Input menu, or press ⌃Space to switch between Lynk Key and “U.S.”."
        )
        let key =
            "Choose Lynk Key from the Input menu, or press %@ to switch between Lynk Key and “%@”."
        let vietnamese = String(format: Catalog.text(key, "vi"), marker, "U.S.")
        let vi = try #require(ShortcutSentence.parts(of: vietnamese))
        #expect(vi.before == "Chọn Lynk Key trên menu nguồn đầu vào hoặc nhấn")
        #expect(vi.after == "để chuyển giữa Lynk Key và “U.S.”.")
        // No English layout name: the other sentence, same split.
        let general = try #require(
            ShortcutSentence.parts(of: ChooseLynkKeyLine.sentence(englishLayout: nil)))
        #expect(general.after == "to switch between Lynk Key and an English keyboard.")
        // No placeholder line about the shortcut anywhere (N5).
        #expect(!english.contains("("))
    }

    @Test("the step 3 hint keeps the comma against the keys")
    func notActiveSentence() throws {
        let english = TypingStep.notActiveSentence(lynkKeyInputSource: "Lynk – Vietnamese")
        let parts = try #require(ShortcutSentence.parts(of: english))
        #expect(
            parts.before
                == "Lynk Key isn’t the current input source: choose “Lynk – Vietnamese” from the Input menu or press"
        )
        #expect(parts.after == ", then try typing.")
        #expect(parts.spaceBefore && !parts.spaceAfter)
        let key =
            "Lynk Key isn’t the current input source: choose “%@” from the Input menu or press %@, then try typing."
        let vietnamese = String(format: Catalog.text(key, "vi"), "Lynk – Tiếng Việt", marker)
        let vi = try #require(ShortcutSentence.parts(of: vietnamese))
        #expect(
            vi.before
                == "Lynk Key chưa phải nguồn đầu vào đang dùng: chọn “Lynk – Tiếng Việt” trên menu nguồn đầu vào hoặc nhấn"
        )
        #expect(vi.after == "rồi gõ thử.")
        #expect(vi.spaceBefore && vi.spaceAfter)
        #expect(ShortcutSentence.words(vi.after) == ["rồi", "gõ", "thử."])
    }

    @Test("a sentence without the marker is not split")
    func noMarker() {
        #expect(ShortcutSentence.parts(of: "Choose Lynk Key from the Input menu.") == nil)
    }
}
