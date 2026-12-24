import LynkKeyShared
import Testing

@testable import LynkKeyService

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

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
        let service = Service(keys: NoKeys())
        let job = #"{"action":"clarify","text":"xin chao"}"#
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

    /// `phrases` is the word list the app ships.
    private let withWords = Service(
        keys: NoKeys(),
        phrases: URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../../../Apps/LynkKeyRefine/Resources/Viet74K.txt").path)

    @Test("without a service, spelling is still corrected, and the user's own words are not")
    func correctsSpelling() async {
        let job =
            #"{"action":"correct","text":"Tôi gữi chị sem ","answers":{"en":{"sem":["seem"]}}}"#
        #expect(await withWords.unknown(in: "Tôi gữi chị sem file") == ["gữi", "sem", "file"])
        let reply = await withWords.run(job, settings: .defaults)
        #expect(reply == .init(text: "Tôi gửi chị xem ", changes: 2, next: []))
        let own = await withWords.run(job, settings: LynkKeySettings(ownWords: ["Sem"]))
        #expect(own.text == "Tôi gửi chị sem ")
    }

    private func check(
        _ text: String, usesService: Bool = false, refused: String = "", _ settings: LynkKeySettings
    ) async -> [Mistake]? {
        let json = """
            {"text":"\(text)","before":"","after":"","caret":\(text.utf16.count),"app":"a.exe",
            "appName":"A","answers":{"en":{"sem":[]}},"refused":[\(refused)],"usesService":\(usesService)}
            """
        return await withWords.mistakes(json, settings: settings)
    }

    @Test("mistakes while writing: as the settings say, without those refused or the last word")
    func mistakes() async {
        let text = "chị sem giúp file gữi"
        let sem = Mistake(location: 4, before: "sem", after: "xem", isSpelling: true)
        #expect(await check(text, .defaults) == [sem])
        #expect(await check(text, refused: #"{"before":"sem","after":"xem"}"#, .defaults) == [])
        #expect(await check(text, LynkKeySettings(ownWords: ["sem"])) == [])
        #expect(await check(text, LynkKeySettings(checkSpelling: false)) == nil)
        #expect(await check("sem", .defaults) == nil)
    }

    @Test("the service reads only in the apps where the user let it")
    func reads() async {
        let service = AIService(id: "1", name: "A", address: "http://localhost:9", model: "m")
        let elsewhere = LynkKeySettings(aiServices: [service], aiServiceID: "1", aiApps: ["b.exe"])
        #expect(await check("he go home now", usesService: true, elsewhere) == nil)
        #expect(await check("he go home now", usesService: true, .defaults) == nil)
    }

    @Test("without a service the menu offers nothing it cannot do")
    func offer() {
        let without = Service.offer("xin chao", hasCopied: true, settings: .defaults)
        #expect(without.first == ["correct"] && without.more.isEmpty)
        #expect(!without.takesRequest && !without.replies)
        #expect(Service.offer("", isSelected: false, settings: .defaults).first.isEmpty)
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
