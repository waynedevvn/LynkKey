import LynkKeyShared
import Testing

@testable import LynkKeyService

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

@Suite("Hints while writing on Windows (D46, D48)")
struct HintsTests {
    private func settings(_ allowed: [String]) -> LynkKeySettings {
        LynkKeySettings(
            aiServices: [AIService(id: "1", name: "A", address: "https://a.b", model: "m")],
            aiServiceID: "1", aiApps: allowed)
    }

    private func field(
        _ text: String, in app: String = "zalo.exe", caret: Int? = nil, after: String = "",
        turn: Int = 0
    ) -> Hints.Field {
        .init(
            app: app, name: "Zalo", text: text, caret: caret ?? text.utf16.count, before: "",
            after: after, turn: turn)
    }

    @Test("a text is read only where something could be suggested")
    func wanted() {
        let all = settings(["notepad.exe", "zalo.exe"])
        #expect(Hints.isWanted(in: "notepad.exe", settings: all))
        #expect(Hints.isWanted(in: "slack.exe", settings: all))
        #expect(!Hints.isWanted(in: "word.exe", settings: all))
        #expect(!Hints.isWanted(in: "zalo.exe", settings: .defaults))
        var none = all
        (none.suggestNext, none.suggestVersions) = (false, false)
        #expect(!Hints.isWanted(in: "zalo.exe", settings: none))
    }

    @Test("next words where the service may read, versions in a chat, a question in a new one")
    func kinds() {
        let hints = Hints()
        let settings = settings(["notepad.exe", "zalo.exe"])
        func kind(_ field: Hints.Field) -> Hints.Kind? {
            hints.plan(for: field, settings: settings).kind
        }
        #expect(kind(field("vì trời mưa ", in: "notepad.exe")) == .next)
        #expect(kind(field("vì trời mưa ", in: "notepad.exe", after: "\r\nxong")) == .next)
        #expect(kind(field("vì trời mưa ", in: "notepad.exe", caret: 3)) == nil)
        #expect(kind(field("vì trời mưa ", in: "word.exe")) == nil)
        #expect(kind(field("mai em nghỉ")) == .versions)
        #expect(kind(field("mai em ")) == .versions)
        #expect(kind(field("mai em nghỉ", in: "slack.exe")) == .question)
        #expect(kind(field("mai em ", in: "slack.exe")) == .question)
        let plan = hints.plan(for: field("mai em nghỉ"), settings: .defaults)
        #expect(plan == Hints.Plan())
    }

    @Test("Esc is for this message; an empty field begins another")
    func refused() {
        let hints = Hints()
        let settings = settings(["zalo.exe"])
        hints.end(.refused, before: 1, text: "dạ em gửi")
        #expect(hints.plan(for: field("dạ em gửi rồi"), settings: settings).kind == nil)
        #expect(hints.plan(for: field("\u{FEFF}\n"), settings: settings).kind == nil)
        #expect(hints.plan(for: field("dạ em gửi rồi"), settings: settings).kind == .versions)
        hints.end(.taken, before: 2, text: "Dạ em gửi rồi ạ")
        #expect(hints.plan(for: field("Dạ em gửi rồi ạ"), settings: settings).kind == nil)
    }

    @Test("a key or a newer request makes an older one count no more")
    func turns() async {
        let hints = Hints()
        let slow: @Sendable () async -> [String] = {
            try? await Task.sleep(for: .seconds(30))
            return Task.isCancelled ? ["late"] : ["never"]
        }
        async let old = hints.texts(.next, for: field("a b ", turn: 1), asking: slow)
        try? await Task.sleep(for: .milliseconds(100))
        #expect(await hints.texts(.next, for: field("a b c ", turn: 2)) { ["d"] } == ["d"])
        #expect(await old == [])
        hints.end(.typed, before: 3, text: "")
        #expect(await hints.texts(.next, for: field("a b c ", turn: 2)) { ["d"] } == [])
        #expect(await hints.texts(.next, for: field("a b c ", turn: 3)) { ["d"] } == ["d"])
    }

    @Test("versions of the same text are asked for once")
    func known() async {
        let hints = Hints()
        #expect(await hints.texts(.versions, for: field("a b c", turn: 1)) { ["x"] } == ["x"])
        #expect(await hints.texts(.versions, for: field("a b c", turn: 2)) { ["y"] } == ["x"])
        #expect(await hints.texts(.versions, for: field("a b d", turn: 3)) { ["y"] } == ["y"])
    }

    @Test("what the app sends: the conversation above the field, with the user at the right")
    func conversation() throws {
        let json = """
            {"app":"zalo.exe","name":"Zalo","text":"mai em","caret":6,"before":"","after":"","turn":4,
            "frame":{"x":300,"y":700,"width":600,"height":40},"pieces":[
            {"frame":{"x":300,"y":500,"width":200,"height":20},"text":"Mai đi làm không"},
            {"frame":{"x":760,"y":560,"width":140,"height":20},"text":"dạ có"}]}
            """
        let field = try JSONDecoder().decode(Hints.Field.self, from: Data(json.utf8))
        let talk = try #require(field.conversation(user: ""))
        #expect(talk.lines.map(\.speaker) == [.other, .user])
        #expect(Service.json(Hints.Plan()) == "{}")
    }
}
