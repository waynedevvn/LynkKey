import Testing

@testable import LynkKeyRefine

@Suite("Spelling in mixed Vietnamese and English (D46)")
@MainActor
struct SpellingCheckTests {
    private func found(_ text: String) -> [String] {
        SpellingCheck.mistakes(in: text).map { "\($0.word)>\($0.suggestion)" }
    }

    @Test("Vietnamese mistakes, those with marks too")
    func vietnamese() {
        #expect(
            found("Tôi đã gữi báo cáo cho chị nhưng chưa thấy chị phãn hồi, chị sem giúp tôi nhé.")
                == ["gữi>gửi", "phãn>phản", "sem>xem"])
    }

    @Test("what a Vietnamese writer mixes up, whatever the dictionary guesses first")
    func mixUps() {
        #expect(SpellingCheck.mixUps("sem") == ["xem"])
        #expect(SpellingCheck.mixUps("gữi") == ["gửi"])
        #expect(SpellingCheck.mixUps("chả") == ["chã", "trả"])
        #expect(SpellingCheck.mixUps("ofice").isEmpty)
    }

    @Test("English mistakes")
    func english() {
        #expect(
            found("I dont recieve it at the ofice.")
                == ["dont>don't", "recieve>receive", "ofice>office"])
    }

    @Test(
        "right sentences stay untouched",
        arguments: [
            "Em đã fix cái bug đó rồi nhưng nó vẫn fail, để em check lại.",
            "Chiều nay em deploy lên staging lúc 3 giờ, anh Minh test giúp em nhé.",
            "Khoẻ không? Quỳnh với Nguyễn Phúc vừa ghé Đắk Lắk.",
            "Anh merge PR giúp em, CI pass rồi, refactor xong cả module auth.",
            "Mai mình đi ăn bún bò Huế nha, ko cần đặt bàn đâu, đc ko?",
            "",
        ])
    func clean(_ text: String) { #expect(found(text) == []) }

    @Test("the corrected text leaves the word at the caret, which may be unfinished")
    func answer() {
        let text = "chị sem file ofice"
        #expect(SpellingCheck.answer(for: text, caret: nil).text != text)
        #expect(SpellingCheck.answer(for: text, caret: 18).text == "chị xem file ofice")
        let changes = TextChanges(from: "chị sem giúp", to: "chị xem giúp")
        #expect(changes.text(refusing: { $0.before == "sem" }) == "chị sem giúp")
        #expect(changes.text(refusing: { _ in false }) == "chị xem giúp")
    }

    @Test("changes as places in the original; an added word comes with its neighbour")
    func places() {
        func places(_ a: String, _ b: String) -> [String] {
            TextChanges(from: a, to: b).places.map {
                "\($0.location):\($0.change.before)>\($0.change.after)"
            }
        }
        #expect(places("👍 chị sem giúp", "👍 chị xem giúp") == ["7:sem>xem"])
        #expect(places("he go home", "he will go home") == ["0:he >he will "])
        #expect(places("it is a the plan", "it is the plan") == ["6:a >"])
        #expect(places("Chào chị em gửi", "Chào chị, em gửi") == ["5:chị>chị,"])
        #expect(places("em gửi", "Chị ơi em gửi").count == 1)
        #expect(places("same", "same").isEmpty)
    }

    @Test("the range is in UTF-16 units")
    func range() throws {
        let mistake = try #require(SpellingCheck.mistakes(in: "👍 chị sem nhé").first)
        #expect(mistake.range.location == 7 && mistake.range.length == 3)
    }

    @Test("words stretched in a chat are no mistakes")
    @MainActor
    func stretched() {
        #expect(SpellingCheck.mistakes(in: "chờiiii ơiiii trễ quáaaa").isEmpty)
        #expect(SpellingCheck.isStretched("Khôngggg"))
        #expect(!SpellingCheck.isStretched("roommate") && !SpellingCheck.isStretched("see"))
    }
}
