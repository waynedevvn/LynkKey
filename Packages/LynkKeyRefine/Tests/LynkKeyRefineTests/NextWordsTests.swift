import Testing

@testable import LynkKeyRefine

@Suite("The next few words (D46)")
struct NextWordsTests {
    @Test("one short line, without quotes, and not what is already there")
    func cleaned() {
        #expect(NextWords.cleaned("bị hoãn lại rồi", after: "nên trận đấu ") == "bị hoãn lại rồi")
        #expect(NextWords.cleaned(" \"next week.\"\nmore", after: "moved to ") == "next week.")
        #expect(NextWords.cleaned("trận đấu bị hoãn", after: "mưa nên trận đấu ") == "bị hoãn")
        #expect(NextWords.cleaned("Trận đấu", after: "mưa nên trận đấu ") == nil)
        #expect(NextWords.cleaned("-", after: "a ") == nil)
        #expect(NextWords.cleaned("", after: "a ") == nil)
        #expect(NextWords.cleaned("one two three four five six seven eight nine", after: "") == nil)
    }
}
