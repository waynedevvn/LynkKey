import Foundation
import LynkKeyShared
import Testing

@testable import LynkKeyService

@Suite("What the settings app on Windows asks")
struct ServiceTests {
    @Test("settings: broken ones are the defaults, others keep what they say")
    func settings() {
        #expect(Service.settings("") == .defaults)
        let vni = Service.settings(#"{"typingMethod":"vni","addMarksToTypedWords":false}"#)
        #expect(vni.typingMethod == .vni)
        #expect(Service.settings(Service.json(vni)) == vni)
        let options = Service.options(vni)
        #expect(options.engine.inputMethod == .vni && !options.marksTypedWords)
    }

    @Test("without a service nothing is sent")
    func noService() async {
        let keys = NoKeys()
        let service = Service(keys: keys)
        let job = #"{"action":"correct","text":"xin chao"}"#
        let reply = await service.run(job, settings: .defaults)
        #expect(reply == .init(problem: .noService))
        #expect(await service.run("{", settings: .defaults) == .init(problem: .failed))
    }

    @Test("actions go by name, and every one the menu offers has one")
    func actions() {
        for (name, action) in Service.actions {
            #expect(Service.action(.init(action: name, text: "a")) == action)
        }
        #expect(Service.action(.init(action: "ask", note: "b", text: "a")) == .ask("b"))
        #expect(
            Service.action(.init(action: "reply", note: "b", text: "a"))
                == .reply(to: "a", note: "b"))
        #expect(Service.action(.init(action: "translate", text: "đi")) == .translate(.english))
        #expect(Service.action(.init(action: "else", text: "a")) == nil)

        for words in [2, 10, 90] {
            let text = Array(repeating: "chữ", count: words).joined(separator: " ")
            let offer = RefineOffer(
                text: text, isSelected: true, hasService: true, hasCopied: false)
            #expect(
                Service.names(offer.first + offer.more).count == (offer.first + offer.more).count)
        }
    }

    @Test("without a service the menu offers nothing it cannot do")
    func offer() {
        let without = Service.offer("xin chao", hasCopied: true, settings: .defaults)
        #expect(without.first.isEmpty && !without.takesRequest && !without.replies)
        let service = AIService(id: "1", name: "A", address: "https://a.b", model: "m")
        let settings = LynkKeySettings(aiServices: [service], aiServiceID: "1")
        #expect(
            Service.offer("Tôi sem file rồi", settings: settings).first == [
                "correct", "clarify", "english",
            ])
        let blank = Service.offer("", isSelected: false, hasCopied: true, settings: settings)
        #expect(blank.first.isEmpty && blank.takesRequest && blank.replies)
    }

    @Test("an answer: what it corrects is counted, words and views are taken apart")
    func answers() {
        let corrected = Service.reply("Tôi xem tệp rồi", to: .correct, for: "Tôi sem file rồi ")
        #expect(corrected.text == "Tôi xem tệp rồi ")
        #expect(corrected.changes == 1 || corrected.changes == 2)
        #expect(Service.reply("a", to: .correct, for: "a").changes == 0)
        #expect(
            Service.reply("Chào anh", to: .clarify, for: "chao").next == [
                "shorten", "friendly", "formal",
            ])
        #expect(
            Service.reply("- vui\n\n mừng.\na", to: .otherWords, for: "a").words == ["vui", "mừng"])
        #expect(
            Service.reply("tone: warm", to: .readerView, for: "a").view == [
                .init(name: "tone", meaning: "warm")
            ])
        #expect(Service.reply("warm", to: .readerView, for: "a") == .init(problem: .failed))
    }
}
