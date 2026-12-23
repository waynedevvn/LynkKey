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

    @Test("every action the app offers is known")
    func actions() {
        for name in [
            "correct", "clarify", "natural", "shorten", "formal", "friendly", "expand",
            "summarize", "keyPoints", "compose", "translate",
        ] { #expect(Service.action(.init(action: name, text: "a")) != nil, "\(name)") }
        #expect(Service.action(.init(action: "ask", note: "b", text: "a")) == .ask("b"))
        #expect(Service.action(.init(action: "else", text: "a")) == nil)
    }
}
