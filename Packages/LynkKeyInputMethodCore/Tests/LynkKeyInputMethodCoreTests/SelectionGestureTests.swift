import CoreGraphics
import LynkKeyShared
import Testing

@testable import LynkKeyInputMethodCore

@Suite("A mouse gesture that selects text (D46)")
struct SelectionGestureTests {
    private func gesture(to x: CGFloat, _ y: CGFloat = 0, clicks: Int = 1) -> Bool {
        var gesture = SelectionGesture()
        gesture.mouseDown(at: .zero)
        return gesture.mouseUp(at: CGPoint(x: x, y: y), clickCount: clicks)
    }

    @Test("a drag either way and a double click, not a click with a shaking hand")
    func kinds() {
        #expect(gesture(to: 40))
        #expect(gesture(to: -40))
        #expect(gesture(to: 0, 18))
        #expect(gesture(to: 0, clicks: 2))
        #expect(gesture(to: 0, clicks: 3))
        #expect(!gesture(to: 3, 3))
    }

    @Test("a release whose press was not seen does not count")
    func releaseAlone() {
        var gesture = SelectionGesture()
        let alone = gesture.mouseUp(at: CGPoint(x: 90, y: 0), clickCount: 1)
        gesture.mouseDown(at: .zero)
        _ = gesture.mouseUp(at: CGPoint(x: 90, y: 0), clickCount: 1)
        let again = gesture.mouseUp(at: CGPoint(x: 200, y: 0), clickCount: 1)
        #expect(!alone && !again)
    }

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
