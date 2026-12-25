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
            {"kind":"menu","translation":"Flat white 4.5","points":["12,5% phụ thu"],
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

    @Test("a chat: each message with its sender, apart in the plain text too")
    func chat() throws {
        let answer = """
            {"kind":"message","translation":"","messages":[
             {"from":"hacker","text":"Kênh thông báo\\nhttps://t.me/a\\n\\nTrang chỉ dẫn"},
             {"from":null,"text":" Nhanh thật "},{"from":"Ann","text":" "}]}
            """
        let reading = try #require(Reading(answer: answer))
        #expect(reading.messages.map(\.from) == ["hacker", nil])
        #expect(
            reading.plain == """
                hacker
                Kênh thông báo
                https://t.me/a

                Trang chỉ dẫn

                Nhanh thật
                """)
    }

    @Test(
        "the time an app writes after a message goes, a time in the sentence stays",
        arguments: [
            ("Giá tốt.  * 00:48", "Giá tốt."), ("Hàng giả.\n03:17", "Hàng giả."),
            ("Đỉnh.\nđã chỉnh sửa 05:53", "Đỉnh."), ("Ok  9:05 PM ✓✓", "Ok"),
            ("Liên hệ.  *", "Liên hệ."), ("Ừ\nGặp lúc 07:37", "Ừ\nGặp lúc 07:37"),
            ("Vui\n😂", "Vui\n😂"),
            ("Mai gặp lúc 07:37", "Mai gặp lúc 07:37"),
            ("Tàu chạy 07:37\nNhớ nha", "Tàu chạy 07:37\nNhớ nha"),
        ])
    func times(text: String, expected: String) {
        #expect(
            Reading.Message(from: "hacker  admin", text: text).withoutMarks
                == .init(from: "hacker", text: expected))
    }

    @Test("one message of no one is a translation, and a chat is not told twice")
    func oneMessage() throws {
        let one = try #require(
            Reading(answer: #"{"kind":"message","messages":[{"text":"Chào bạn"}]}"#))
        #expect(one.messages.isEmpty && one.translation == "Chào bạn")
        let both = try #require(
            Reading(
                answer:
                    #"{"translation":"A\nB","messages":[{"from":"x","text":"A"},{"from":"y","text":"B"}]}"#
            ))
        #expect(both.translation.isEmpty && both.messages.count == 2)
    }

    @Test("a part written another way never loses the translation")
    func otherShapes() throws {
        let reading = try #require(
            Reading(
                answer: """
                    {"kind":"article","translation":"Fed giữ lãi suất.","points":"một ý",
                     "items":null,"messages":[{"from":"x"}],
                     "terms":[["Fed","Cục Dự trữ Liên bang Mỹ"],"cut",{"term":"EOD","meaning":"cuối ngày"}]}
                    """))
        #expect(reading.translation == "Fed giữ lãi suất.")
        #expect(reading.points.isEmpty && reading.messages.isEmpty)
        #expect(reading.terms.map(\.term) == ["Fed", "EOD"])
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
