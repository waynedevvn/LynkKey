import Foundation
import LynkKeyShared
import Testing

@testable import LynkKeyInputMethodCore

/// N3 "Ngoại lệ gõ đè vùng chọn": a key the engine leaves unchanged over a selection the D20
/// ask found goes to the app; the next key waits for it as after a ⌫.
@Suite("InPlaceComposer: a key over a selection (N3)")
struct OvertypeTests {
    private static func selected(_ text: String, interval: TimeInterval = 0.12) -> InPlaceSession {
        var s = InPlaceSession(text)
        s.interval = interval
        s.doc.selectionLength = text.utf16.count
        return s
    }

    @Test("the word typed over a selection comes out whole; only the first key goes to the app")
    func wordOverSelection() {
        var s = Self.selected("Tiêu đề")
        s.type("vieetj ")
        #expect(s.doc.text == "việt ")
        #expect(s.kinds.first == .overtype)
        #expect(s.consumed == [false, true, true, true, true, true, true])
        #expect(s.overCalls == 0)
    }

    @Test("the key after the overtype asks one selectedRange; an app on time makes it wait no more")
    func nextKeyAsksOnce() {
        var s = Self.selected("abc")
        s.type("qk")
        #expect(s.doc.text == "qk")
        #expect(s.selectionCounts == [1, 1])
        #expect(s.waits.allSatisfy { $0 == nil })
    }

    @Test("an app that still holds the key: the next key waits until it is applied, then goes on")
    func nextKeyWaitsForApp() {
        var s = Self.selected("abc", interval: 0.01)
        s.doc.lag = 0.02
        s.type("qk")
        #expect((s.waits.last??.asks ?? 0) > 0)
        #expect(s.waits.last??.applied == true)
        #expect(s.doc.text == "qk")
        #expect(s.overCalls == 0)
    }

    @Test("a key later than the wait window asks nothing", arguments: [0.3, 0.5])
    func noAskAfterWindow(interval: TimeInterval) {
        var s = Self.selected("abc", interval: interval)
        s.type("qk")
        #expect(s.doc.text == "qk")
        #expect(s.selectionCounts == [1, 0])
    }

    @Test(
        "the caret is followed from the selection's start, the overtyped key and the word after it")
    func caretFollowed() {
        var s = Self.selected("Tiêu đề")
        s.type("H")
        #expect(s.composer.tracker.followed.caret == 1)
        s.type("ocj ")
        #expect(s.doc.text == "Học ")
        #expect(s.composer.tracker.followed.caret == 4)
        #expect(s.composer.tracker.followed.typedBeforeCaret == Array("Học ".utf16))
    }

    @Test("a click between the overtype and the next key: no wait")
    func clickClearsWait() {
        var s = Self.selected("abc", interval: 0.01)
        s.type("q")
        s.composer.noteEvent(at: s.doc.now + 0.005)
        s.type("k")
        #expect(s.selectionCounts == [1, 0])
    }

    @Test("D20 off: the selection is not asked, so Lynk Key types the key itself")
    func addMarksOff() {
        var settings = LynkKeySettings.defaults
        settings.addMarksToTypedWords = false
        var s = InPlaceSession("abc", settings: settings)
        s.doc.selectionLength = 3
        s.type("q")
        #expect(s.doc.calls == [.insert("q", nil)])
        #expect(s.consumed == [true])
    }

    @Test("a key the engine changes over a selection (Telex w → ư) is still sent by Lynk Key")
    func changedKeyStaysWithLynkKey() {
        var s = Self.selected("abc")
        s.type("w")
        #expect(s.consumed == [true])
        #expect(!s.kinds.contains(.overtype))
        #expect(s.doc.text == "ư")
    }

    @Test("no selection: the key is typed by Lynk Key as before")
    func noSelection() {
        var s = InPlaceSession("abc ")
        s.type("q")
        #expect(s.consumed == [true])
        #expect(!s.kinds.contains(.overtype))
    }
}
