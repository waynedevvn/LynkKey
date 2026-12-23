import Testing

@testable import LynkKeyShared

@Suite("Vietnamese told by its words, where there is no recognizer (D47)")
struct RefineLanguageTests {
    @Test(
        "with and without marks, mixed with English",
        arguments: [
            "Mai em xin off nha", "Còn ship cod không shop", "toi khong biet", "Em cam on anh",
            "không", "anh gui file cho em nhe",
        ])
    func vietnamese(_ text: String) { #expect(RefineLanguage.hasVietnameseWords(text)) }

    @Test(
        "other languages",
        arguments: [
            "The Fed held rates steady", "明日の打ち合わせ", "Can he go to the con on time?",
            "Je ne sais pas, moi non plus", "Voi siete qui con noi?", "", "OK",
        ])
    func others(_ text: String) { #expect(!RefineLanguage.hasVietnameseWords(text)) }
}
