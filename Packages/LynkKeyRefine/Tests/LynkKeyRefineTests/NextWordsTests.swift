import Testing

@testable import LynkKeyRefine

@Suite("The next few words (D46)")
struct NextWordsTests {
    @Test("the sentence being written, without those before it")
    func sentence() {
        #expect(NextWords.sentence(endOf: "Xong rồi. Mai em ") == "Mai em")
        #expect(NextWords.sentence(endOf: "Dòng một\ngrammarly có thể ") == "grammarly có thể")
        #expect(NextWords.sentence(endOf: "bản 1.5 chạy ") == "bản 1.5 chạy")
        #expect(NextWords.sentence(endOf: "Xong rồi. Mai ") == nil)
        #expect(NextWords.sentence(endOf: "Xong rồi. ") == nil)
        let long = (1...40).map(String.init).joined(separator: " ")
        #expect(NextWords.sentence(endOf: long)?.hasPrefix("25 ") == true)
    }

    @Test("an answer to the text is not shown, only the text written on")
    func answers() {
        let text = "grammarly có thể"
        #expect(NextWords.added(by: "chắc chắn rồi.", to: text) == nil)
        #expect(NextWords.added(by: "Đúng rồi, grammarly có thể sửa lỗi", to: text) == nil)
        #expect(NextWords.added(by: "Grammarly có thể sửa lỗi.", to: text) == "sửa lỗi")
        #expect(NextWords.added(by: "“grammarly có thể dịch”\nmore", to: text) == "dịch")
        #expect(NextWords.added(by: text, to: text) == nil)
        #expect(NextWords.added(by: "grammarly có thể -", to: text) == nil)
        #expect(NextWords.added(by: "grammarly có", to: text) == nil)
        #expect(NextWords.added(by: "", to: text) == nil)
    }

    @Test("a misspelled word put right while copying is still the same sentence")
    func correctedWhileCopying() {
        #expect(NextWords.added(by: "Do trời mưa nên bị hoãn", to: "Do trời mua nên") == "bị hoãn")
        #expect(
            NextWords.added(by: "Anh sem giúp em file nhé", to: "Anh xem giúp em") == "file nhé")
        #expect(NextWords.added(by: "Bạn nhờ giúp em nhé", to: "Anh xem giúp em") == nil)
    }

    @Test("what makes no sense on its own is not shown")
    func senseless() {
        func added(_ rest: String, to text: String = "từ tiếp theo đang thiếu") -> String? {
            NextWords.added(by: "\(text) \(rest)", to: text)
        }
        #expect(added("là \"đã\"") == nil)
        #expect(added("là “đã”") == nil)
        #expect(added("là đã") == nil)
        #expect(added("hợp lý và") == "hợp lý")
        #expect(added("hợp lý (theo tôi") == nil)
        #expect(added("từ tiếp theo") == nil)
        #expect(added("thiếu") == "thiếu")
        #expect(added("hợp lý lắm") == "hợp lý lắm")
        #expect(added("your help with", to: "Thanks for") == "your help with")
    }

    @Test("long ones end where a reader would pause")
    func short() {
        func added(_ rest: String) -> String? { NextWords.added(by: "a b \(rest)", to: "a b") }
        #expect(added("file này nhé, có một số lỗi cần sửa") == "file này nhé")
        #expect(
            added("sẽ tìm một giải pháp khác để giải quyết vấn đề") == "sẽ tìm một giải pháp khác")
        #expect(
            added("the progress of the project and to discuss any challenges")
                == "the progress of the project")
        #expect(added("help me with this?") == "help me with this?")
        #expect(added("một hai ba bốn năm sáu bảy tám chín") == nil)
    }
}
