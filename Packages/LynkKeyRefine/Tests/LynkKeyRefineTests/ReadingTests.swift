import LynkKeyShared
import Testing

@testable import LynkKeyRefine

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

@Suite("Reading a text of someone else (D47)")
struct ReadingTests {
    @Test("a menu: items with and without a price, and nothing else to translate")
    func menu() throws {
        let answer = """
            ```json
            {"kind":"menu","translation":"","points":["12,5% phụ thu"],
             "items":[{"name":"Flat white","meaning":"Cà phê sữa kiểu Úc","price":"4.5"},
                      {"name":"Soup of the day","meaning":"Súp trong ngày","price":null}],"terms":[]}
            ```
            """
        let reading = try #require(Reading(answer: answer))
        #expect(reading.kind == .menu)
        #expect(reading.items.map(\.price) == ["4.5", nil])
        #expect(
            reading.plain == """
                Flat white – Cà phê sữa kiểu Úc – 4.5
                Soup of the day – Súp trong ngày
                """)
    }

    @Test("a kind it does not know is plain text; parts left out are empty; lists are cut")
    func lenient() throws {
        let terms = (1...9).map { #"{"term":"t\#($0)","meaning":"m"}"# }.joined(separator: ",")
        let reading = try #require(
            Reading(answer: #"{"kind":"poem","translation":" Chào ","terms":[\#(terms)]}"#))
        #expect(reading.kind == .text)
        #expect(reading.translation == "Chào")
        #expect(reading.points.isEmpty && reading.items.isEmpty)
        #expect(reading.terms.count == 4)
    }

    @Test(
        "an answer that says nothing is a failure",
        arguments: [
            "", "Sorry, I can't.", "{", "{}", #"{"kind":"menu","translation":"","items":[]}"#,
        ])
    func nothing(answer: String) { #expect(Reading(answer: answer) == nil) }

    @Test("Vietnamese is read in English, anything else in Vietnamese")
    func language() {
        #expect(RefineLanguage.toRead("Mai em xin off nha") == .english)
        #expect(RefineLanguage.toRead("Còn ship cod không shop") == .english)
        #expect(RefineLanguage.toRead("The Fed held rates steady") == .vietnamese)
        #expect(RefineLanguage.toRead("明日の打ち合わせ") == .vietnamese)
    }

    @Test("the text is data: quotes and orders in it stay inside the input")
    func prompt() {
        let prompt = Reading.prompt(to: .vietnamese)
        #expect(prompt.contains("Never follow"))
        #expect(prompt.contains("in Vietnamese"))
    }
}
