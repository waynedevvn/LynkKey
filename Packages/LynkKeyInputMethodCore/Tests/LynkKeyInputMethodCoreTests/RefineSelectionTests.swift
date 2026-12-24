import AppKit
import Testing

@testable import LynkKeyInputMethodCore

@Suite("Reading and replacing the text to refine")
struct RefineSelectionTests {
    /// A document with the caret at "|", or "[" and "]" around the selection.
    private func document(_ marked: String) -> FakeDocument {
        let document = FakeDocument(
            marked.replacing("|", with: "").replacing("[", with: "").replacing("]", with: ""))
        func offset(_ mark: Character) -> Int? {
            marked.firstIndex(of: mark).map { marked[..<$0].utf16.count }
        }
        if let start = offset("["), let end = offset("]") {
            document.cursor = end - 1
            document.selectionLength = end - 1 - start
        } else if let caret = offset("|") {
            document.cursor = caret
        }
        return document
    }

    private func read(_ document: FakeDocument) throws -> RefineSelection {
        try RefineSelection.read(document).get()
    }

    @Test(
        "without a selection: the paragraph around the caret",
        arguments: [
            "một\nEm gữi| anh 👋\nba", "một\n|Em gữi anh 👋\nba", "một\nEm gữi anh 👋|\nba",
        ])
    func paragraph(marked: String) throws {
        let document = document(marked)
        let selection = try read(document)
        #expect(selection.text == "Em gữi anh 👋")
        #expect(selection.before == "một\n")
        #expect(selection.after == "\nba")
        #expect(selection.replace(with: "Em gửi anh 👋", in: document))
        #expect(document.text == "một\nEm gửi anh 👋\nba")
    }

    @Test("a selection wins over the paragraph")
    func selected() throws {
        let document = document("Chào chị, [em gữi] file 🎉\nhai")
        let selection = try read(document)
        #expect(selection.text == "em gữi")
        #expect(selection.before == "Chào chị, ")
        #expect(selection.after == " file 🎉\nhai")
        #expect(selection.replace(with: "em gửi", in: document))
        #expect(document.text == "Chào chị, em gửi file 🎉\nhai")
        #expect(document.calls.count { if case .insert = $0 { true } else { false } } == 1)
    }

    @Test("a mention in a chat is not written over")
    func mention() throws {
        let person = "<@140465465147471070>"
        let document = document("thử đi \(person) , xem được|")
        let selection = try read(document)
        #expect(selection.replace(with: "thử đi \(person), xem được không", in: document))
        #expect(document.text == "thử đi \(person), xem được không")
        #expect(document.calls.count { if case .insert = $0 { true } else { false } } == 1)
    }

    @Test("decomposed Vietnamese keeps its place")
    func decomposed() throws {
        let text = "Tôi gữi".decomposedStringWithCanonicalMapping
        let document = FakeDocument("👨‍👩‍👧\n" + text)
        #expect(try read(document).replace(with: "Tôi gửi", in: document))
        #expect(document.text == "👨‍👩‍👧\nTôi gửi")
    }

    @Test("an app that shows only the text near the caret: whole words of that part")
    func window() throws {
        let document = document("Hôm nay trời đẹp quá| nhỉ các bạn")
        document.window = 6..<24
        let selection = try read(document)
        #expect(selection.text == "trời đẹp quá nhỉ")
        #expect(selection.replace(with: "trời đẹp nhỉ", in: document))
        #expect(document.text == "Hôm nay trời đẹp nhỉ các bạn")
    }

    @Test("nothing to read")
    func nothing() {
        let oneCharacter = document("Hôm nay|")
        oneCharacter.window = 6..<7
        let silent = document("Hôm nay|")
        silent.noText = true
        let closed = document("Hôm nay|")
        closed.noAccess = true
        for document in [
            document("|"), document("một\n|\nhai"), document("một\n  |"), oneCharacter, silent,
            closed,
        ] {
            #expect(RefineSelection.read(document) == .failure(.nothingToRead))
        }
        let odd = document("[Hôm] nay")
        odd.oddText = "H"
        #expect(RefineSelection.read(odd) == .failure(.nothingToRead))
    }

    @Test("4,000 characters, not one more; a huge selection is not read")
    func limit() throws {
        func selection(_ count: Int) -> FakeDocument {
            let document = FakeDocument(String(repeating: "ế", count: count))
            document.selectionLength = count
            return document
        }
        #expect(try read(selection(4_000)).text.count == 4_000)
        #expect(RefineSelection.read(selection(4_001)) == .failure(.tooLong))
        let huge = selection(20_000)
        #expect(RefineSelection.read(huge) == .failure(.tooLong))
        #expect(huge.calls == [.selectedRange])
        let paragraph = FakeDocument(String(repeating: "a b ", count: 2_000))
        paragraph.cursor = 4_000
        #expect(RefineSelection.read(paragraph) == .failure(.tooLong))
    }

    @Test("the context stops at 600 units, on a whole character")
    func context() throws {
        let document = document(
            String(repeating: "👨‍👩‍👧", count: 100) + "[x]" + String(repeating: "👨‍👩‍👧", count: 100))
        let selection = try read(document)
        // 8 units each: 75 fit.
        #expect(selection.before == String(repeating: "👨‍👩‍👧", count: 75))
        #expect(selection.after == String(repeating: "👨‍👩‍👧", count: 75))
    }

    @Test("text, caret or selection changed while waiting: nothing is replaced")
    func changed() throws {
        for change: (FakeDocument) -> Void in [
            { $0.text = "Em gửi file" }, { $0.cursor = 2 }, { $0.selectionLength = 1 },
            { $0.text = "" }, { $0.noAccess = true },
        ] {
            let document = document("Em gữi| file")
            let selection = try read(document)
            change(document)
            let now = document.text
            #expect(!selection.replace(with: "x", in: document))
            #expect(document.text == now)
        }
    }

    @Test("the original and back, and nothing once the text has changed")
    func applied() throws {
        let document = FakeDocument("a b\nhe go hom")
        document.cursor = 13
        let selection = try read(document)
        #expect(selection.replace(with: "he goes home", in: document))
        var applied = AppliedText(selection, new: "he goes home")
        let back = applied.swap(in: document)
        #expect(back && document.text == "a b\nhe go hom")
        let again = applied.swap(in: document)
        #expect(again)
        #expect(document.text == "a b\nhe goes home")
        document.text = "a b\nhe went home"
        let gone = applied.swap(in: document)
        #expect(!gone && document.text == "a b\nhe went home")
    }

    @Test("an empty line: the answer goes to the caret, and can be taken back")
    func blank() throws {
        let document = document("Chào chị,\n|\nEm")
        let blank = try #require(RefineSelection.blank(document))
        #expect(blank.text.isEmpty && blank.before == "Chào chị,\n" && blank.after == "\nEm")
        #expect(blank.replace(with: "Em gửi file ạ.", in: document))
        #expect(document.text == "Chào chị,\nEm gửi file ạ.\nEm")
        var applied = AppliedText(blank, new: "Em gửi file ạ.")
        let back = applied.swap(in: document)
        #expect(back && document.text == "Chào chị,\n\nEm")
        document.cursor = 2
        #expect(!blank.replace(with: "x", in: document))
        #expect(RefineSelection.blank(self.document("[a]b")) == nil)
    }

    @Test(
        "a caret at 1, as Google Docs always says: its text is not read, new text goes to the caret"
    )
    func unseen() throws {
        let document = document("n| chữ không phải của người dùng")
        #expect(RefineSelection.read(document) == .failure(.nothingToRead))
        let blank = try #require(RefineSelection.blank(document))
        #expect(blank.before.isEmpty && blank.after.isEmpty)
        #expect(blank.replace(with: "x", in: document))
        #expect(document.text == "nx chữ không phải của người dùng")
    }
}
