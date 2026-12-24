import Testing

@testable import LynkKeyShared

@Suite("What help a pause gives")
struct WritingHelpRulesTests {
    private let service = AIService(id: "1", name: "A", address: "https://a.b", model: "m")

    private func settings(allowed: [String] = [], refused: [String] = []) -> LynkKeySettings {
        LynkKeySettings(
            aiServices: [service], aiServiceID: "1", aiApps: allowed, refusedApps: refused)
    }

    @Test("next words after a space at the end, versions of three words instead of them")
    func fitting() {
        let all = WritingHelp(next: true, versions: true)
        #expect(all.fitting("mai em ", isAtEnd: true) == WritingHelp(next: true))
        #expect(all.fitting("mai em nghỉ", isAtEnd: true) == WritingHelp(versions: true))
        #expect(all.fitting("mai em nghỉ ", isAtEnd: false) == nil)
        #expect(all.fitting("chào ", isAtEnd: true) == nil)
        #expect(all.fitting("", isAtEnd: true) == nil)
        let long = String(repeating: "dài ", count: 200)
        #expect(all.fitting(long, isAtEnd: true) == WritingHelp(next: true))
    }

    @Test("versions only in a chat where the service may read, and nothing while the writer rests")
    func inApps() {
        let chat = settings(allowed: ["zalo.exe", "notepad.exe"])
        #expect(chat.writingHelp(in: "zalo.exe", suggests: true)?.versions == true)
        #expect(chat.writingHelp(in: "notepad.exe", suggests: true)?.versions == false)
        #expect(chat.writingHelp(in: "slack.exe", suggests: true)?.versions == false)
        let resting = chat.writingHelp(in: "zalo.exe", suggests: false)
        #expect(resting == WritingHelp(spelling: true, grammar: true))
    }

    @Test("asks about a chat app once, and only with a service")
    func asks() {
        #expect(settings().asksAboutChat(in: "zalo.exe"))
        #expect(settings().asksAboutChat(in: "com.vng.zalo"))
        #expect(!settings().asksAboutChat(in: "notepad.exe"))
        #expect(!settings(allowed: ["zalo.exe"]).asksAboutChat(in: "zalo.exe"))
        #expect(!settings(refused: ["zalo.exe"]).asksAboutChat(in: "zalo.exe"))
        #expect(!LynkKeySettings().asksAboutChat(in: "zalo.exe"))
    }
}
