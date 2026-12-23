import Foundation
import LynkKeyShared
import Testing

@testable import LynkKey

@Suite("Onboarding try-it hint")
struct TryItSampleTests {
    @Test(
        "the hint's keys type the mockup sentence (N5)",
        arguments: LynkKeySettings.TypingMethod.allCases)
    func tryIt(_ method: LynkKeySettings.TypingMethod) {
        #expect(SettingsSamples.tryIt(method).result == "tôi yêu tiếng Việt")
    }

    @Test(
        "the tone-fix hint removes and changes the tone as it says (N5)",
        arguments: LynkKeySettings.TypingMethod.allCases)
    func toneFix(_ method: LynkKeySettings.TypingMethod) {
        let fix = SettingsSamples.toneFix(method)
        #expect(
            TypingExample(
                keys: fix.typed, options: LynkKeySettings(typingMethod: method).engineOptions
            )
            .result == "toán")
        #expect(fix.removed.result == "toan")
        #expect(fix.changed.result == "toàn")
    }
}
