import Testing

@testable import LynkKeyShared

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

@Suite("Mentions in a chat message (D48)")
struct ChatTokensTests {
    private let person = "<@140465465147471070>"
    private let emoji = "<a:party:140465465147471071>"

    /// Makes the edits one after the other, as an app does.
    private func result(_ old: String, _ new: String) -> String? {
        ChatTokens.edits(from: old, to: new).map { edits in
            var text = old
            for edit in edits { text.replace(edit.range, with: edit.text) }
            return text
        }
    }

    @Test("only what is around the mention changes")
    func around() {
        let old = "thử đi \(person) , xem được"
        let new = "thử đi \(person), xem được không"
        #expect(
            ChatTokens.edits(from: old, to: new) == [
                .init(range: NSRange(location: 28, length: 11), text: ", xem được không")
            ])
        #expect(result(old, new) == new)
    }

    @Test("several places, the caret last")
    func several() {
        let old = "👋 chào \(person) và \(emoji) nhé"
        let new = "Chào \(person), \(emoji) nhé"
        #expect(result(old, new) == new)
        #expect(ChatTokens.edits(from: old, to: new)?.last?.text == " nhé")
        #expect(result("\(person)", "\(person) ơi") == "\(person) ơi")
    }

    @Test("a mention lost, twice or out of order")
    func lost() {
        for new in ["thử đi", "\(person) \(person)", "\(emoji) \(person)"] {
            #expect(ChatTokens.edits(from: "\(person) \(emoji)", to: new) == nil)
            #expect(!ChatTokens.areKept(from: "\(person) \(emoji)", in: new))
        }
        #expect(ChatTokens.edits(from: "a < b", to: "a > b") == nil)
        #expect(ChatTokens.areKept(from: "a <@1>", in: "b"))
    }

    @Test("shown without the numbers")
    func shown() {
        #expect(
            ChatTokens.shown("hỏi \(person) ở <#140465465147471072> \(emoji)!")
                == "hỏi @… ở #… :party:!")
    }
}
