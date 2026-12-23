import Foundation
import Testing

@testable import LynkKeyInputMethodCore

/// A word typed without its tone, Space, ⌫ back over the Space, then the mark key: the
/// mark reaches the word ("học", not "hocj") at any pace and after a read that got
/// nothing. Late answers are in `LateAnswerTests` and `LateBackspaceMarkTests`.
@Suite("InPlaceComposer: ⌫ over Space, then a mark key")
struct BackspaceThenMarkTests {
    @Test(
        "1: ⌫ then the mark key under 50 ms: the mark applies (D20 does not wait)",
        arguments: [0.005, 0.03])
    func fastMarkAfterBackspace(_ interval: Double) {
        var s = InPlaceSession("Tôi ")
        s.interval = interval
        s.type("hoc ⌫j")
        #expect(s.doc.text == "Tôi học")
        #expect(s.overCalls == 0)
    }

    /// One odd answer to a read (no position: NSTextInputClient allows `{NSNotFound, 0}`
    /// when there is no selection; or no text) costs that key only, not every later D20
    /// read until the next activation (D20, "Phạm vi").
    @Test(
        "2: one read that got no position or no text costs only that key (D18, D20)",
        arguments: [false, true])
    func oneOddAnswer(_ nilText: Bool) {
        var s = InPlaceSession("Xin chao ")
        if nilText { s.doc.noText = true } else { s.doc.noAccess = true }
        s.type("b")  // the first key of the session reads (D20) and gets nothing
        #expect(!s.composer.readUnavailable)
        s.doc.noText = false
        s.doc.noAccess = false
        s.type("an hoc ⌫j")
        #expect(s.doc.text == "Xin chao ban học")
        #expect(s.overCalls == 0)
    }

    @Test("2: two reads in a row that got nothing stop D20 until activation (N3)")
    func twoOddAnswers() {
        var s = InPlaceSession("Xin chao ")
        s.doc.noText = true
        s.type("b⌫b")
        #expect(s.composer.readUnavailable)
        s.doc.noText = false
        s.type("an hoc ⌫j")
        #expect(s.doc.text == "Xin chao ban hocj")
        s.composer.activate()
        s.type("⌫j")
        #expect(s.doc.text == "Xin chao ban học")
    }

    /// The Claude app: "khuyến" right, then "cao␣⌫s" gave "caos", ⌫⌫ gave "ca", s gave
    /// "cas". At 150 ms between keys, only an earlier read that got nothing explains all of it.
    @Test("2: the reported keys — khuyeens cao␣⌫s after one earlier read that got nothing")
    func reportedKeys() {
        var s = InPlaceSession("Hello ")
        s.doc.noText = true
        s.type("x⌫")  // some earlier key whose read got no text
        s.doc.noText = false
        s.interval = 0.15
        s.type("khuyeens cao ⌫s")
        #expect(s.doc.text == "Hello khuyến cáo")
        #expect(s.overCalls == 0)
    }
}
