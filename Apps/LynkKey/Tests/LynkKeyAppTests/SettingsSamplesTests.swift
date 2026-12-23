import Foundation
import LynkKeyShared
import Testing

@testable import LynkKey

/// Pins every "keys → result" the Settings window shows (computed by the engine at run
/// time) and the shortcut parsing, so the window says what its labels claim (N5).
/// Expected values follow Vietnamese spelling and Decisions.md.
@Suite("Settings samples")
struct SettingsSamplesTests {
    static let allSettings: [LynkKeySettings] = LynkKeySettings.TypingMethod.allCases.flatMap {
        method in
        LynkKeySettings.TonePlacement.allCases.flatMap { placement in
            [true, false].map {
                LynkKeySettings(typingMethod: method, tonePlacement: placement, freeMarking: $0)
            }
        }
    }

    @Test("preview types the mockup sentence in every configuration", arguments: allSettings)
    func preview(_ settings: LynkKeySettings) {
        let expected =
            settings.tonePlacement == .modern ? "hoà bình, tiếng Việt" : "hòa bình, tiếng Việt"
        #expect(SettingsSamples.preview(settings).result == expected)
    }

    @Test("preview keys follow the mockup for the default settings")
    func previewKeys() {
        #expect(SettingsSamples.preview(.defaults).keys == "hoaf binhf, tieengs Vieetj")
        #expect(
            SettingsSamples.preview(LynkKeySettings(typingMethod: .vni)).keys
                == "hoa2 binh2, tie61ng Vie65t")
    }

    @Test("preview output is precomposed (D3)", arguments: allSettings)
    func previewIsNFC(_ settings: LynkKeySettings) {
        #expect(
            !SettingsSamples.preview(settings).result.unicodeScalars.contains {
                (0x300...0x36F).contains($0.value)
            })
    }

    @Test(
        "restore: foreign words come back, Vietnamese stays (D4)",
        arguments: LynkKeySettings.TypingMethod.allCases)
    func restore(_ method: LynkKeySettings.TypingMethod) {
        #expect(SettingsSamples.restore(method).map(\.result) == ["windows", "Sunrise", "việt"])
    }

    @Test(
        "Vietnamese wins, doubling keeps the original (D4, D26, D36)",
        arguments: LynkKeySettings.TypingMethod.allCases)
    func winsAndKeep(_ method: LynkKeySettings.TypingMethod) {
        let wins = SettingsSamples.vietnameseWins(method)
        let keep = SettingsSamples.keepOriginal(method)
        if method == .vni {
            #expect((wins.keys, wins.result) == ("lan2", "làn"))
            #expect((keep.keys, keep.result) == ("lan22", "lan2"))
        } else {
            #expect((wins.keys, wins.result) == ("car", "cả"))
            #expect((keep.keys, keep.result) == ("carr", "car"))
        }
    }

    @Test("hoc + nặng → học (D20)", arguments: LynkKeySettings.TypingMethod.allCases)
    func addMarks(_ method: LynkKeySettings.TypingMethod) {
        let example = SettingsSamples.addMarks(method)
        #expect(example.displayed == "hoc" && example.result == "học")
    }
}
