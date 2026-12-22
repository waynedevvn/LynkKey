import Testing

@testable import DauRefine

@Suite("Changes between the text and the answer")
struct TextChangesTests {
    typealias Reason = RefineAnswer.Reason

    @Test("a dropped word is one change, taken and refused on its own")
    func droppedWord() {
        var changes = TextChanges(from: "nhưng mà chưa", to: "nhưng chưa")
        #expect(changes.changes.map(\.before) == ["mà "])
        #expect(changes.changes.map(\.after) == [""])
        #expect(changes.text == "nhưng chưa")
        changes.toggle(changes.changes[0].id)
        #expect(changes.text == "nhưng mà chưa")
        changes.toggle(changes.changes[0].id)
        #expect(changes.text == "nhưng chưa")
    }

    static let pairs: [(String, String)] = [
        ("👨‍👩‍👧 đi  chơi", "👨‍👩‍👧 đi chơi 🎉"),
        ("I seen him, he dont know.\nBye", "I saw him, he doesn't know.\nBye"),
        ("To\u{302}i gữi file", "Tôi gửi file"),
        ("Em sẻ fix cái bug", "Em sẽ fix cái bug"),
        ("same", "same"),
        ("a b c", "x y z w"),
        ("", "new"),
        ("gone", ""),
    ]

    @Test("all taken gives the answer, all refused gives the original", arguments: pairs)
    func bothEnds(original: String, answer: String) {
        var changes = TextChanges(from: original, to: answer)
        #expect(changes.text == answer)
        for change in changes.changes { changes.toggle(change.id) }
        #expect(Array(changes.text.unicodeScalars) == Array(original.unicodeScalars))
    }

    @Test("two misspelled words in a row stay two changes")
    func neighbours() {
        let changes = TextChanges(from: "please recieve teh file", to: "please receive the file")
        #expect(changes.changes.map(\.before) == ["recieve", "teh"])
    }

    @Test("equal text has no change, in whatever Unicode form")
    func noChange() {
        #expect(TextChanges(from: "Tôi", to: "To\u{302}i").changes.isEmpty)
    }

    @Test("the spaces and line breaks around the text stay as they were")
    func outerSpace() {
        #expect(TextChanges(from: "  teh file\n", to: "the file").text == "  the file\n")
        #expect(TextChanges(from: "teh file", to: "the file\n").text == "the file")
    }

    @Test("a reason goes to the change it is about; an invented one goes nowhere")
    func reasons() {
        let changes = TextChanges(
            from: "he dont know the the plan", to: "he doesn't know the plan",
            reasons: [
                Reason(before: "banana", after: "apple", reason: "invented"),
                Reason(before: "dont", after: "doesn't", reason: "agreement"),
                Reason(before: "the the", after: "the", reason: "repeated"),
            ])
        #expect(changes.changes.map(\.reason) == ["agreement", "repeated"])
    }

    @Test("random edits: both ends hold")
    func randomEdits() {
        var random = SystemRandomNumberGenerator()
        let parts = ["em", " ", "  ", "\n", "đã", "gữi", "the", "🎉", ",", ".", "đi", "a\u{301}"]
        for _ in 0..<2_000 {
            func text() -> String {
                (0..<Int.random(in: 0...12, using: &random)).map { _ in
                    parts.randomElement(using: &random)!
                }.joined()
            }
            let original = "x" + text() + "x"
            let answer = "y" + text() + "y"
            var changes = TextChanges(from: original, to: answer)
            #expect(changes.text == answer)
            for change in changes.changes { changes.toggle(change.id) }
            #expect(Array(changes.text.unicodeScalars) == Array(original.unicodeScalars))
        }
    }

    @Test("a long text is compared quickly")
    func longText() {
        let words = (0..<800).map { "từ\($0 % 97)" }
        let original = words.joined(separator: " ")
        let answer = words.map { $0 == "từ5" ? "chữ" : $0 }.joined(separator: " ")
        let clock = ContinuousClock()
        let time = clock.measure { #expect(TextChanges(from: original, to: answer).text == answer) }
        #expect(time < .seconds(1))
    }
}
