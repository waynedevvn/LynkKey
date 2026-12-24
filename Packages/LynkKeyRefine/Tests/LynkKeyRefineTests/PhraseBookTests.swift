import Testing

@testable import LynkKeyRefine

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

@Suite("Phrases a word list doubts")
struct PhraseBookTests {
    /// The list the helper ships.
    static let book = PhraseBook(
        list: try! String(
            contentsOf: URL(fileURLWithPath: #filePath)
                .deletingLastPathComponent().deletingLastPathComponent()
                .deletingLastPathComponent().deletingLastPathComponent()
                .deletingLastPathComponent()
                .appendingPathComponent("Apps/LynkKeyRefine/Resources/Viet74K.txt"), encoding: .utf8
        ))

    @Test(
        "a wrong syllable that is a real one, and the phrase meant",
        arguments: [
            ("tựu chung", "tựu trung"), ("sáng lạng", "xán lạn"), ("chỉnh chu", "chỉn chu"),
            ("xúc tích", "súc tích"), ("bổ xung", "bổ sung"), ("chuẩn đoán", "chẩn đoán"),
            ("đọc giả", "độc giả"), ("cọ sát", "cọ xát"), ("nổ lực", "nỗ lực"),
            ("lảng phí", "lãng phí"), ("trãi nghiệm", "trải nghiệm"), ("sử lý", "xử lý"),
            ("mạnh dạng", "mạnh dạn"), ("bắt trước", "bắt chước"),
        ])
    func mistakes(written: String, phrase: String) {
        let doubts = Self.book.doubts(in: written)
        #expect(doubts.map(\.written) == [written])
        #expect(
            doubts.first.map { PhraseBook.syllable($0.phrase) } == PhraseBook.syllable(phrase))
    }

    @Test(
        "right phrases, both ways to place a tone mark or write i and y, names and English",
        arguments: [
            "sử dụng", "bất kỳ", "bất kì", "ký tự", "kí tự", "hoà bình", "hòa bình", "dành cho",
            "nghiên cứu", "khám lại lần nữa", "gặp anh Sơn", "Chính Tả", "please check the server",
            "", "một",
        ])
    func right(text: String) {
        #expect(Self.book.doubts(in: text) == [])
    }

    @Test("the phrase takes the capital, and only whole words are replaced")
    func replacing() {
        let doubt = Self.book.doubts(in: "Tựu chung thì ổn.").first
        #expect(doubt == PhraseDoubt(written: "Tựu chung", phrase: "Tựu trung"))
        #expect(doubt?.corrected(in: "Tựu chung thì ổn.") == "Tựu trung thì ổn.")
        #expect(
            PhraseDoubt(written: "cọ sát", phrase: "cọ xát").corrected(in: "cọ sáta") == "cọ sáta")
    }

    @Test(
        "the phrase stands whatever the tool wrote there, and its other corrections stay",
        arguments: [
            ("Tóm lại thì khả quan hơn.", "Tựu trung lại thì khả quan hơn."),
            ("Tựu chung lại thì khả quan hơn.", "Tựu trung lại thì khả quan hơn."),
            ("Tựu trung lại thì khả quan hơn.", "Tựu trung lại thì khả quan hơn."),
        ])
    func settling(answer: String, right: String) {
        let doubt = PhraseDoubt(written: "Tựu chung", phrase: "Tựu trung")
        let text = "Tựu chung lại thì khả quang hơn."
        #expect(PhraseDoubt.settle([doubt], in: text, answer: answer) == right)
        #expect(PhraseDoubt.settle([], in: text, answer: answer) == answer)
    }

    @Test("two words across a comma or a line are not a phrase")
    func breaks() {
        #expect(Self.book.doubts(in: "tựu, chung") == [])
        #expect(Self.book.doubts(in: "tựu\nchung") == [])
    }

    @Test("only the letter B is a mistake")
    func answers() {
        #expect(RefinePrompt.isMistake(" b\n"))
        #expect(!RefinePrompt.isMistake("A"))
        #expect(!RefinePrompt.isMistake(nil))
    }
}
