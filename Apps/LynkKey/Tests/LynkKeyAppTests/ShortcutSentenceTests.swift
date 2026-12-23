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
                    before: "Choose Lynk from the Input menu, or press",
                    after: "to switch between Lynk and “U.S.”.",
                    spaceBefore: true, spaceAfter: true))
        #expect(
            ShortcutSentence.spoken(english, shortcut: control)
                == "Choose Lynk from the Input menu, or press ⌃Space to switch between Lynk and “U.S.”."
        )
        let key =
            "Choose Lynk from the Input menu, or press %@ to switch between Lynk and “%@”."
        let vietnamese = String(format: Catalog.text(key, "vi"), marker, "U.S.")
        let vi = try #require(ShortcutSentence.parts(of: vietnamese))
        #expect(vi.before == "Chọn Lynk trên menu nguồn đầu vào hoặc nhấn")
        #expect(vi.after == "để chuyển giữa Lynk và “U.S.”.")
        // No English layout name: the other sentence, same split.
        let general = try #require(
            ShortcutSentence.parts(of: ChooseLynkKeyLine.sentence(englishLayout: nil)))
        #expect(general.after == "to switch between Lynk and an English keyboard.")
        // No placeholder line about the shortcut anywhere (N5).
        #expect(!english.contains("("))
    }

    @Test("the step 3 hint keeps the comma against the keys")
    func notActiveSentence() throws {
        let english = TypingStep.notActiveSentence(lynkKeyInputSource: "Lynk – Vietnamese")
        let parts = try #require(ShortcutSentence.parts(of: english))
        #expect(
            parts.before
                == "Lynk isn’t the current input source: choose “Lynk – Vietnamese” from the Input menu or press"
        )
        #expect(parts.after == ", then try typing.")
        #expect(parts.spaceBefore && !parts.spaceAfter)
        let key =
            "Lynk isn’t the current input source: choose “%@” from the Input menu or press %@, then try typing."
        let vietnamese = String(format: Catalog.text(key, "vi"), "Lynk – Tiếng Việt", marker)
        let vi = try #require(ShortcutSentence.parts(of: vietnamese))
        #expect(
            vi.before
                == "Lynk chưa phải nguồn đầu vào đang dùng: chọn “Lynk – Tiếng Việt” trên menu nguồn đầu vào hoặc nhấn"
        )
        #expect(vi.after == "rồi gõ thử.")
        #expect(vi.spaceBefore && vi.spaceAfter)
        #expect(ShortcutSentence.words(vi.after) == ["rồi", "gõ", "thử."])
    }

    @Test("a sentence without the marker is not split")
    func noMarker() {
        #expect(ShortcutSentence.parts(of: "Choose Lynk from the Input menu.") == nil)
    }
}
