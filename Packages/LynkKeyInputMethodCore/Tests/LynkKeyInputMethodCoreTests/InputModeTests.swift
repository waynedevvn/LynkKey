import Testing

@testable import LynkKeyInputMethodCore

@Suite("Input modes (D2)")
struct InputModeTests {
    @Test("only the English mode passes keys; an unknown mode types Vietnamese (D18)")
    func mode() {
        let lynkkey = "com.waynedevvn.lynkkey.inputmethod.LynkKey"
        #expect(InputMode.passesKeys(lynkkey + ".en"))
        for id in [lynkkey + ".vi", lynkkey, "", "garbage", nil] {
            #expect(!InputMode.passesKeys(id))
        }
    }
}
