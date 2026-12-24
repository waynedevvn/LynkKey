import CoreGraphics
import LynkKeyShared
import Testing

@testable import LynkKeyInputMethodCore

@Suite("The selected text (D46)")
struct SelectedRangeTests {
    @Test("asking for a selection reads no text")
    func hasSelection() {
        let document = FakeDocument("Em gữi file")
        #expect(RefineSelection.selectedRange(document) == nil)
        document.selectionLength = 4
        #expect(RefineSelection.selectedRange(document)?.length == 4)
        #expect(document.calls == [.selectedRange, .selectedRange])
        document.noAccess = true
        #expect(RefineSelection.selectedRange(document) == nil)
    }

    @Test("a sent message is gone once the caret is, though the app still gives its text")
    func sent() throws {
        let document = FakeDocument("mai em nghỉ")
        document.cursor = document.text.utf16.count
        let read = try RefineSelection.read(document).get()
        #expect(read.stands(in: document))
        document.cursor = 0
        #expect(!read.stands(in: document))
        document.text = "mai em nghỉ nha"
        document.cursor = 11
        #expect(read.stands(in: document))
        document.text = "mai em đi làm"
        #expect(!read.stands(in: document))
    }
}

@Suite("Help while writing (D46)")
struct WritingHelpTests {
    private let all = WritingHelp(spelling: true, grammar: true, next: true)

    private func help(_ text: String, caret: Int? = nil, selected: Int = 0) throws -> WritingHelp? {
        let document = FakeDocument(text)
        document.cursor = caret ?? text.utf16.count
        document.selectionLength = selected
        return try RefineSelection.read(document).get().help(all)
    }

    @Test("next words only after a space at the end of a paragraph")
    func next() throws {
        #expect(try help("vì trời mưa ") == all)
        #expect(try help("vì trời mưa")?.next == false)
        #expect(try help("vì trời mưa to", caret: 12)?.next == false)
        #expect(try help("vì trời mưa \nxong", caret: 12)?.next == true)
    }

    @Test("other ways to say a message of two words, instead of the next words")
    func versions() throws {
        func help(_ text: String) throws -> WritingHelp? {
            let document = FakeDocument(text)
            document.cursor = text.utf16.count
            return try RefineSelection.read(document).get().help(
                WritingHelp(next: true, versions: true))
        }
        #expect(try help("mai em nghỉ ") == WritingHelp(versions: true))
        #expect(try help("mai em nghỉ") == WritingHelp(versions: true))
        #expect(try help("mai em ") == WritingHelp(versions: true))
    }

    @Test("nothing for one word or a selection")
    func nothing() throws {
        #expect(try help("chào ") == nil)
        #expect(try help("vì trời mưa", caret: 6, selected: 6) == nil)
    }

    @Test("a check at the end of the text asks the app few times (N3)")
    func calls() throws {
        let document = FakeDocument("vì trời mưa ")
        document.cursor = 12
        _ = try RefineSelection.read(document, reach: RefineSelection.checkReach).get()
        #expect(document.calls.count <= 5)
    }

    @Test("a suggestion is typed at the caret, unless it moved")
    func insert() throws {
        let document = FakeDocument("vì trời mưa ")
        document.cursor = 12
        let selection = try RefineSelection.read(document).get()
        #expect(selection.caretInText == 12)
        #expect(selection.insert("to quá", in: document))
        #expect(document.text == "vì trời mưa to quá")
        #expect(!selection.insert("to quá", in: document))
        // Another text with the caret at the same place.
        let other = FakeDocument("trời hôm nay")
        other.cursor = 12
        #expect(!selection.insert("to quá", in: other))
    }
}
