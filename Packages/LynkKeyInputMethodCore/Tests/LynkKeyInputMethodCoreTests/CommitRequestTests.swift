import Foundation
import LynkKeyEngine
import LynkKeyShared
import Testing

@testable import LynkKeyInputMethodCore

/// A `FakeDocument` whose `selectedRange` right after a replacement answers the replaced
/// range, as a field that selects the range then types (`FieldReplacement`, D4).
private final class SelectingDocument: InPlaceClient {
    let doc: FakeDocument
    private var lastReplacement: NSRange?

    init(_ doc: FakeDocument) { self.doc = doc }

    func selectedRange() -> NSRange { doc.selectedRange() }
    func text(in range: NSRange) -> String? { doc.text(in: range) }
    func insertText(_ text: String, replacementRange: NSRange) {
        doc.insertText(text, replacementRange: replacementRange)
        lastReplacement = replacementRange.location == NSNotFound ? nil : replacementRange
    }
    func pause(_ seconds: TimeInterval) { doc.pause(seconds) }
    var waitClock: TimeInterval { doc.waitClock }
    func selectedRangeAfterReplacement() -> NSRange {
        doc.calls.append(.selectedRange)
        return lastReplacement ?? doc.selectedRange()
    }
}

/// The client calls of one step, for N3.
private struct Calls {
    var asks = 0, reads = 0, inserts = 0
    var none: Bool { asks == 0 && reads == 0 && inserts == 0 }

    init(_ calls: ArraySlice<FakeDocument.Call>) {
        for call in calls {
            switch call {
            case .selectedRange: asks += 1
            case .read: reads += 1
            case .insert: inserts += 1
            }
        }
    }
}

extension InPlaceSession {
    /// `commitComposition`, then the wait of `InPlaceComposer.commitSettle` with nothing in
    /// between; `appTypes`: what the app types for the key it kept, before the wait ends.
    fileprivate mutating func commit(appTypes typed: String? = nil) -> (
        end: InPlaceComposer.CommitEnd, calls: Calls
    ) {
        let before = doc.calls.count
        let waits = composer.commitRequested(engine: &engine)
        if let typed {
            doc.insertText(
                typed, replacementRange: NSRange(location: NSNotFound, length: NSNotFound))
            doc.calls.removeLast()
        }
        doc.now += InPlaceComposer.commitSettle
        let end = waits ? composer.endWordOnCommit(engine: &engine, client: doc) : .reset
        return (end, Calls(doc.calls[before...]))
    }
}

@Suite("InPlaceComposer: the app asks to end the word (commitComposition, D4)")
struct CommitRequestTests {
    @Test(
        "the caret still right after the word: restored as at a word boundary, one ask and one insertText"
    )
    func caretAfterWord() {
        var s = InPlaceSession()
        s.type("Sunrise")
        #expect(s.doc.text == "Sủnise")
        let (end, calls) = s.commit()
        #expect(end == .restored)
        #expect(s.doc.text == "Sunrise")
        #expect(calls.asks == 1 && calls.reads == 0 && calls.inserts == 1)
        #expect(!s.engine.isComposing)
    }

    @Test(
        "the app already typed the Tab or spaces it kept: the word is restored before them, one read",
        arguments: ["\t", "  ", "\n    "])
    func whitespaceTypedByApp(_ typed: String) {
        var s = InPlaceSession("Chào ")
        s.type("Sunrise")
        let (end, calls) = s.commit(appTypes: typed)
        #expect(end == .restoredBeforeWhitespace)
        #expect(s.doc.text == "Chào Sunrise" + typed)
        #expect(s.doc.cursor == s.doc.text.utf16.count)
        #expect(calls.asks == 1 && calls.reads == 1 && calls.inserts == 1)
        s.type("carr ")
        #expect(s.doc.text == "Chào Sunrise" + typed + "car ")
        #expect(s.overCalls == 0)
    }

    @Test("Sublime Text's case end to end: Sunrise, Tab kept by the app, carr")
    func sunriseTabCarr() {
        var s = InPlaceSession()
        s.type("Sunrise")
        _ = s.commit(appTypes: "\t")
        s.type("carr ")
        #expect(s.doc.text == "Sunrise\tcar ")
        #expect(s.overCalls == 0)
    }

    @Test("a click resets the word before the app's commit request: no call")
    func clickFirst() {
        var s = InPlaceSession()
        s.type("Sunrise")
        // The controller's mouse-down path.
        s.composer.reset(engine: &s.engine)
        s.composer.noteEvent(at: s.doc.now)
        let (end, calls) = s.commit()
        #expect(end == .reset)
        #expect(calls.none)
        #expect(s.doc.text == "Sủnise")
    }

    @Test("a focus or source change resets the word while the commit waits: no call")
    func deactivateDuringWait() {
        var s = InPlaceSession()
        s.type("Sunrise")
        let before = s.doc.calls.count
        let waits = s.composer.commitRequested(engine: &s.engine)
        s.composer.reset(engine: &s.engine)  // deactivateServer
        let end = s.composer.endWordOnCommit(engine: &s.engine, client: s.doc)
        #expect(waits)
        #expect(end == InPlaceComposer.CommitEnd.none)
        #expect(s.doc.calls.count == before)
        #expect(s.doc.text == "Sủnise")
    }

    @Test(
        "a key while the commit waits: the word ends without a restore, as if the commit had reset it"
    )
    func keyDuringWait() {
        var waited = InPlaceSession()
        waited.type("Sunrise")
        let waits = waited.composer.commitRequested(engine: &waited.engine)
        waited.type("c")
        let end = waited.composer.endWordOnCommit(engine: &waited.engine, client: waited.doc)
        #expect(waits)
        #expect(end == InPlaceComposer.CommitEnd.none)

        var reset = InPlaceSession()
        reset.type("Sunrise")
        reset.composer.reset(engine: &reset.engine)
        reset.type("c")
        #expect(waited.doc.text == reset.doc.text)
        #expect(waited.doc.calls == reset.doc.calls)
    }

    @Test("the caret moved where Lynk Key did not see: reset, no insertText")
    func caretMoved() {
        var s = InPlaceSession()
        s.type("Sunrise")
        s.doc.cursor = 2
        let (end, calls) = s.commit()
        #expect(end == .reset)
        #expect(calls.inserts == 0 && calls.reads == 0)
        #expect(s.doc.text == "Sủnise")
    }

    @Test(
        "the app typed more than whitespace after the word: reset, no insertText",
        arguments: ["\tx", "x", " .", "\u{00A0}"])
    func notOnlyWhitespace(_ typed: String) {
        var s = InPlaceSession()
        s.type("Sunrise")
        let (end, calls) = s.commit(appTypes: typed)
        #expect(end == .reset)
        #expect(calls.inserts == 0 && calls.asks == 1 && calls.reads <= 1)
        #expect(s.doc.text == "Sủnise" + typed)
    }

    @Test("the text before the whitespace is not the word: reset, no insertText")
    func wordChangedBehind() {
        var s = InPlaceSession()
        s.type("Sunrise")
        s.doc.text = "Sủnisf"
        let (end, calls) = s.commit(appTypes: "\t")
        #expect(end == .reset)
        #expect(calls.inserts == 0 && calls.reads == 1)
    }

    @Test("a client that gives no text: reset after the ask, no insertText")
    func noTextAfterWhitespace() {
        var s = InPlaceSession()
        s.type("Sunrise")
        s.doc.noText = true
        let (end, calls) = s.commit(appTypes: "\t")
        #expect(end == .reset)
        #expect(calls.inserts == 0)
        #expect(s.doc.text == "Sủnise\t")
    }

    @Test(
        "a field that selects the range then types: no restore and no call (D4 \"Ô chọn rồi gõ\")")
    func selectsThenTypes() {
        let doc = FakeDocument()
        let client = SelectingDocument(doc)
        var engine = VietEngine(options: LynkKeySettings.defaults.engineOptions)
        var composer = InPlaceComposer()
        var now: TimeInterval = 0
        for key in "Sunrise".unicodeScalars {
            now += 0.2
            _ = composer.handle(.character(key), time: now, engine: &engine, client: client)
        }
        #expect(composer.field.classification == .selectsThenTypes)
        let before = doc.calls.count
        let waits = composer.commitRequested(engine: &engine)
        let end = composer.endWordOnCommit(engine: &engine, client: client)
        #expect(!waits)
        #expect(end == InPlaceComposer.CommitEnd.none)
        #expect(doc.calls.count == before)
        #expect(doc.text == "Sủnise")
        #expect(!engine.isComposing)
    }

    @Test(
        "a word that does not change at its end: reset now, no call",
        arguments: ["Vieetj", "car", "Sun", "carr"])
    func wordUnchanged(_ keys: String) {
        var s = InPlaceSession()
        s.type(keys)
        let shown = s.doc.text
        let (end, calls) = s.commit()
        #expect(end == .reset)
        #expect(calls.none)
        #expect(s.doc.text == shown)
        #expect(!s.engine.isComposing)
    }

    @Test("no word: no call")
    func noWord() {
        var s = InPlaceSession()
        s.type("Sunrise ")
        let (end, calls) = s.commit()
        #expect(end == .reset)
        #expect(calls.none)
        #expect(s.doc.text == "Sunrise ")
    }
}
