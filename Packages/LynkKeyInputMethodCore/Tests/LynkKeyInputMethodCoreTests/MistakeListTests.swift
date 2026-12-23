import Foundation
import LynkKeyShared
import Testing

@testable import LynkKeyInputMethodCore

@Suite("The underlined mistakes (D46)")
struct MistakeListTests {
    private let text = "xong\nchị sem giúp, có gì sai sốt em sữa"
    private var paragraph: NSRange { NSRange(location: 5, length: text.utf16.count - 5) }

    private func list() -> MistakeList {
        var list = MistakeList()
        list.set(
            [
                Mistake(location: 4, before: "sem", after: "xem nào"),
                Mistake(location: 24, before: "sốt", after: "sót"),
                Mistake(location: 31, before: "sữa", after: "sửa"),
            ], in: paragraph)
        return list
    }

    @Test("fixing one moves the later ones, so each can be fixed in any order")
    func fix() {
        let document = FakeDocument(text)
        var list = list()
        let first = list.fix(list.marks[0].id, in: document)
        #expect(first)
        #expect(document.text == "xong\nchị xem nào giúp, có gì sai sốt em sữa")
        list.verify(document)
        #expect(list.marks.map(\.mistake.before) == ["sốt", "sữa"])
        let second = list.fix(list.marks[1].id, in: document)
        #expect(second)
        let third = list.fix(list.marks[0].id, in: document)
        #expect(third)
        #expect(document.text == "xong\nchị xem nào giúp, có gì sai sót em sửa")
        #expect(list.marks.isEmpty)
    }

    @Test("fixing all")
    func fixAll() {
        let document = FakeDocument(text)
        var list = list()
        list.fixAll(in: document)
        #expect(document.text == "xong\nchị xem nào giúp, có gì sai sót em sửa")
        #expect(list.marks.isEmpty)
    }

    @Test("other words at the place: nothing is replaced and the mark goes")
    func changed() {
        let document = FakeDocument("xong\nchị xem giúp, có gì sai sốt em sữa")
        var list = list()
        let fourth = list.fix(list.marks[0].id, in: document)
        #expect(!fourth)
        #expect(document.text == "xong\nchị xem giúp, có gì sai sốt em sữa")
        list.verify(FakeDocument(""))
        #expect(list.marks.isEmpty)
    }

    @Test("a new paragraph keeps the marks before it; an edit keeps those before the caret")
    func paragraphs() {
        var list = list()
        list.set(
            [Mistake(location: 0, before: "dc", after: "được")],
            in: NSRange(location: text.utf16.count + 1, length: 9))
        #expect(list.marks.count == 4)
        list.edit(at: 33)
        #expect(list.marks.map(\.mistake.before) == ["sem", "sốt"])
        list.set([], in: paragraph)
        #expect(list.marks.isEmpty)
    }

    @Test("a message sent with Return takes its marks along, though the app still gives its text")
    func sent() {
        let document = FakeDocument(text)
        var list = list()
        list.returned(caretAt: 0)
        #expect(list.marks.isEmpty)

        // A new line after the paragraph: the words are still there.
        var kept = self.list()
        kept.returned(caretAt: text.utf16.count + 1)
        #expect(kept.marks.count == 3)
        #expect(kept.stands(in: document))
        document.text = ""
        #expect(!kept.stands(in: document))
    }
}
