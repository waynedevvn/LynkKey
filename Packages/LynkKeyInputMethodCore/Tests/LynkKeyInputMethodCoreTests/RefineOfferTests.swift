import LynkKeyShared
import Testing

@testable import LynkKeyInputMethodCore

@Suite("What the menu of a text offers")
struct RefineOfferTests {
    private func offer(
        _ text: String, selected: Bool = false, service: Bool = true, copied: Bool = true
    ) -> RefineOffer {
        RefineOffer(text: text, isSelected: selected, hasService: service, hasCopied: copied)
    }

    @Test("a message: correct, better, the other language; the rest behind More")
    func message() {
        let vietnamese = offer("Em đã gửi báo cáo cho chị rồi ạ")
        #expect(vietnamese.first == [.correct, .clarify, .translate(.english)])
        #expect(vietnamese.more.contains(.summarize) && vietnamese.replies)
        #expect(offer("I sent you the report").first.last == .translate(.vietnamese))
    }

    @Test("a long text can be summarized at once; a word has other words; nothing can be written")
    func others() {
        let long = offer(String(repeating: "chữ ", count: 80))
        #expect(long.first.last == .summarize && !long.more.contains(.summarize))
        #expect(offer("quan trọng", selected: true).first.first == .otherWords)
        #expect(offer("quan trọng").first.first == .correct)
        let blank = offer("")
        #expect(blank.first.isEmpty && blank.takesRequest && blank.replies)
    }

    @Test("without a service this Mac corrects, and that is all it offers")
    func noService() {
        let offer = offer("Em gữi chị", service: false)
        #expect(offer.first == [.correct] && offer.more.isEmpty)
        #expect(!offer.takesRequest && !offer.replies)
    }

    @Test("tone and length come after a result, never the one just done")
    func next() {
        #expect(RefineOffer.next(after: .clarify) == [.shorten, .friendly, .formal])
        #expect(RefineOffer.next(after: .shorten) == [.friendly, .formal])
        #expect(RefineOffer.next(after: .correct).isEmpty)
    }

    @Test(
        "under a conversation, answering it is offered: first in an empty field, second to a draft")
    func chat() {
        func offer(_ text: String, isSelected: Bool = false, hasService: Bool = true) -> RefineOffer
        {
            RefineOffer(
                text: text, isSelected: isSelected, hasService: hasService, hasCopied: false,
                isChat: true)
        }
        #expect(offer("").first == [.replyHere(note: "")])
        #expect(offer("Dạ em sẽ gửi").first.prefix(2) == [.correct, .replyHere(note: "")])
        #expect(!offer("Dạ em sẽ gửi", isSelected: true).first.contains(.replyHere(note: "")))
        #expect(offer("", hasService: false).first.isEmpty)
    }
}
