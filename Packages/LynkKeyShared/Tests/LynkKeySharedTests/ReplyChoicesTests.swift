import Testing

@testable import LynkKeyShared

@Suite("Answers to choose from (D48)")
struct ReplyChoicesTests {
    @Test("the name and up to three answers, whatever else the AI says")
    func reads() {
        let choices = ReplyChoices(
            "Here you go:\nto: Lan\n- Được nha\n- \"Mình bận mất rồi\"\n- Được nha\n"
                + "- Mấy giờ vậy?\n- Bốn")
        #expect(choices?.name == "Lan")
        #expect(choices?.replies == ["Được nha", "Mình bận mất rồi", "Mấy giờ vậy?"])
        #expect(ReplyChoices("to: -\n- ok")?.name == nil)
        #expect(ReplyChoices("to: them\n- ok")?.name == nil)
        #expect(ReplyChoices("I cannot see a conversation.") == nil)
    }
}
