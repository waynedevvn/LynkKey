import LynkKeyShared
import Testing

@testable import LynkKeyRefine

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

@Suite("Spelling with the word list of Lynk Key and the dictionary of the system (D46)")
struct WordListDictionaryTests {
    private static let words = WordListDictionary.Words(
        PhraseBook(
            list: """
                báo cáo
                biết
                biệt
                các
                cái
                chào
                chị
                được
                đã
                đi
                em
                gửi
                hoà
                không
                lung
                nghe
                nước
                nước ngoài
                phản hồi
                sửa
                tôi
                trễ
                xem
                """))

    /// What English lacks, with a guess for each.
    private let english: WordListDictionary.Answers = [
        "en": [
            "sem": ["seem"], "ofice": ["office"], "khum": ["hum"], "recieve": ["receive"],
            "Recieve": ["Receive"], "khong": ["Hong"], "lun": ["lung"], "Shopee": ["Shopped"],
        ]
    ]

    private func found(_ text: String, _ answers: WordListDictionary.Answers? = nil) -> [String] {
        let dictionary = WordListDictionary(Self.words, answers: answers ?? english)
        return SpellingCheck.mistakes(in: text, using: dictionary)
            .map { "\($0.word)>\($0.suggestion)" }
    }

    @Test("mistakes in both languages, each once, with the right word first")
    func mistakes() {
        #expect(found("Tôi đã gữi, chị sem (phãn hồi).") == ["gữi>gửi", "sem>xem", "phãn>phản"])
        #expect(found("I recieve it at the ofice.") == ["recieve>receive", "ofice>office"])
        #expect(found("Recieve it") == ["Recieve>Receive"])
        #expect(found("Sem đã gửi", ["en": ["Sem": []]]) == ["Sem>Xem"])
    }

    @Test("a missing tone, only where one word is clearly meant")
    func tones() {
        #expect(found("em nươc đi") == ["nươc>nước"])
        #expect(found("em biêt không").isEmpty)
    }

    @Test(
        "right words stay as they are, and so do those nobody has a better one for",
        arguments: [
            "Hoà hòa báo cáo", "chờiii ơiii trễ quáaa", "café Đắk Lắk Quỳnh đc ko",
            "khum bít lun em ơi", "em gửi sem.pdf cho sem@ofice.com #ofice ofice2",
            "mua ở Shopee nhé",
            "toi khong biet", "",
        ])
    func right(_ text: String) { #expect(found(text).isEmpty) }

    @Test("without an English dictionary, a word without marks is not known to be wrong")
    func noEnglish() {
        #expect(found("Tôi sem deploy ofice, em gữi", [:]) == ["gữi>gửi"])
    }

    @Test("a word only the Vietnamese dictionary of the system has is right")
    func systemVietnamese() {
        #expect(found("em gữi phãn", ["vi": ["phãn": []]]) == ["phãn>phản"])
    }

    @Test("the system is asked only about words the list lacks, each once")
    func unknown() {
        #expect(
            WordListDictionary.unknown(in: "Tôi fix ofice, fix bug giúp chị", Self.words)
                == ["fix", "ofice", "bug", "giúp"])
    }

    @Test("ranges are in UTF-16 units, over lines and runs of spaces")
    func ranges() {
        let dictionary = WordListDictionary(Self.words, answers: english)
        let text = "👍  chị\r\nsem “gữi”"
        let ranges = SpellingCheck.mistakes(in: text, using: dictionary).map(\.range)
        #expect(ranges.map { text.at($0) } == ["sem", "gữi"])
    }
}
