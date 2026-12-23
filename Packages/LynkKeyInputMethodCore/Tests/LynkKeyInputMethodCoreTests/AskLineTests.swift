import LynkKeyEngine
import Testing

@testable import LynkKeyInputMethodCore

@Suite("The request typed into the menu")
struct AskLineTests {
    private func typed(_ keys: String, _ options: EngineOptions? = EngineOptions()) -> AskLine {
        var line = AskLine(options: options)
        for key in keys.unicodeScalars { line.type(key) }
        return line
    }

    @Test("Vietnamese is typed as everywhere, English mode takes the keys as they are")
    func modes() {
        var line = typed("vieets cho seeps, duwowis 3 caau")
        #expect(line.finished() == "viết cho sếp, dưới 3 câu")
        var plain = typed("make it warmer", nil)
        #expect(plain.finished() == "make it warmer")
        // The last word is ended, which gives a foreign word back (D4).
        var foreign = typed("windows")
        #expect(foreign.finished() == "windows")
    }

    @Test("⌫ takes one letter, and the word can go on")
    func backspace() {
        var line = typed("vieet")
        line.backspace()
        #expect(line.text == "viê")
        for key in "ts".unicodeScalars { line.type(key) }
        #expect(line.finished() == "viết")
        line.clear()
        line.backspace()
        #expect(line.text.isEmpty)
    }

    @Test("no space first, and an end to it")
    func limits() {
        #expect(typed("  a").text == "a")
        #expect(typed(String(repeating: "1", count: 400)).text.count == AskLine.limit)
    }
}
