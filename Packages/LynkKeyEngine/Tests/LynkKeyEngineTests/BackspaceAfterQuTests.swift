import LynkKeyEngine
import Testing

/// D32 × D31: ⌫ after "qu" or "gi" deletes the toned vowel with its tone.
@Suite("8b. Backspace after qu")
struct BackspaceAfterQuTests {
    @Test(arguments: [
        Case("quas⌫", "qu"), Case("quas⌫ ", "qu "), Case("qusa⌫", "qu"),
        Case("quas⌫a", "qua"), Case("gias⌫", "gi"), Case("gias⌫a", "gia"), Case("qus⌫", "q"),
    ])
    func backspace(_ c: Case) { expectTyped(c.keys, c.expected) }
}
