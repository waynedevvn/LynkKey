import Testing

@testable import LynkKeyInputMethodCore

@Suite("Leaving the writer alone (D48)")
struct HintRestTests {
    private func allows(_ text: String, _ rest: inout HintRest) -> Bool { rest.allows(text) }

    @Test("after Esc nothing for this message, longer or shorter; again for the next one")
    func refused() {
        var rest = HintRest()
        let is1 = allows("t bận òi, để", &rest)
        #expect(is1)
        rest.refuse("t bận òi, để")
        for text in ["t bận òi, để", "t bận òi, để hôm khác nha", "t bận òi", "t b"] {
            let is2 = allows(text, &rest)
            #expect(!is2)
        }
        let is3 = allows("mai đi không", &rest)
        #expect(is3)
        let is4 = allows("t bận òi, để", &rest)
        #expect(is4)
    }

    @Test("Return ends the message, even when the next one begins the same")
    func sent() {
        var rest = HintRest()
        rest.refuse("dạ em gửi")
        rest.sent()
        let is5 = allows("dạ em gửi rồi", &rest)
        #expect(is5)
    }

    @Test("a version just taken gets no versions of its own until more is written")
    func taken() {
        var rest = HintRest()
        rest.take("Mai em xin nghỉ ạ")
        let is6 = allows("Mai em xin nghỉ ạ ", &rest)
        #expect(!is6)
        let is7 = allows("Mai em xin nghỉ ạ, con em", &rest)
        #expect(is7)
    }
}
