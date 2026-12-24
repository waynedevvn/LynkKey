import LynkKeyShared
import Testing

@testable import LynkKeyRefine

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

@Suite("Which corrections are told while the user writes (D46)")
struct WorthTellingTests {
    private func found(
        _ text: String, _ corrected: String, misspelled: [NSRange] = [], ownWords: [String] = []
    ) -> [String] {
        WorthTelling(caret: text.utf16.count, misspelled: misspelled, ownWords: ownWords)
            .mistakes(in: text, corrected: corrected).map { "\($0.before)>\($0.after)" }
    }

    @Test("a wrong word is told, and whether it is spelling")
    func words() {
        #expect(found("mai sao em gửi", "Mai sau em gửi") == ["sao>sau"])
        let told = WorthTelling(
            caret: nil, misspelled: [NSRange(location: 4, length: 3)], ownWords: []
        ).mistakes(in: "chị sem giúp, anh sao em", corrected: "chị xem giúp, anh sau em")
        #expect(told.map(\.isSpelling) == [true, false])
    }

    @Test(
        "taste, soft endings and what is still being written are not",
        arguments: [
            ("vô Mimi nhìn qua nút này á", "Vô Mimi, nhìn qua nút này á."),
            ("đẹp á mà em", "đẹp mà em"), ("chị xem này nhé ", "chị xem này đi"),
            ("em gửi chị file", "em gửi chị file."), ("test giúp em nhé.", "test giúp em nhé!"),
            ("chờiii em nhé", "chờ em nhé"),
        ])
    func taste(text: String, corrected: String) { #expect(found(text, corrected).isEmpty) }

    @Test("nor are the user's own words, whatever their case")
    func own() {
        #expect(found("anh Sem đi chợ", "anh Xem đi chợ", ownWords: ["sem"]).isEmpty)
    }
}
