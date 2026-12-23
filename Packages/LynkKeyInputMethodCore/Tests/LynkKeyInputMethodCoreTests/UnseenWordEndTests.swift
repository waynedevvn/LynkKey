import Foundation
import LynkKeyEngine
import LynkKeyShared
import Testing

@testable import LynkKeyInputMethodCore

/// An app that runs Return or Tab itself without giving the key to the input method, like
/// Zed: the newline lands between two keys Lynk Key typed at the caret, so the engine still holds
/// one word across it. A read Lynk Key already makes shows the boundary, and Lynk Key ends the word
/// before it as D4 does at Return (D4 "Ranh giới từ không tới bộ gõ").
@Suite("In-place mode after a word end the input method never saw (D4)")
struct UnseenWordEndTests {
    /// Types `before`, lets the app insert `unseen` at the caret on its own, then types `after`.
    static func session(
        _ before: String, unseen: String = "\n", _ after: String,
        interval: TimeInterval = 0.08
    ) -> InPlaceSession {
        var s = InPlaceSession()
        s.interval = interval
        s.type(before)
        s.doc.endWordText = unseen
        s.doc.defaultAction(.endWord)
        s.type(after)
        return s
    }

    @Test(
        "Return the app ran itself ends the word before it, which D4 restores",
        arguments: [
            ("Quans Sunrise", "Raats ngon ", "Quán Sunrise\nRất ngon "),
            ("windows", "carr ", "windows\ncar "),
            ("Sunrise", "ok ", "Sunrise\nok "),
            // The keys after the newline went in unchanged on "Sủnise"; a new word marks them.
            ("Sunrise", "tooi ", "Sunrise\ntôi "),
        ])
    func restoresWordBeforeUnseenReturn(_ before: String, _ after: String, _ expected: String) {
        let s = Self.session(before, after)
        #expect(s.doc.text == expected)
        #expect(s.kinds.contains(.unseenWordEnd))
        #expect(s.overCalls == 0)
    }

    @Test(
        "a Vietnamese word before the newline stays as shown",
        arguments: [
            ("Xin chaof", "cacs banj ", "Xin chào\ncác bạn "),
            ("tooi", "ddi ", "tôi\nđi "),
        ])
    func keepsVietnameseWordBeforeUnseenReturn(
        _ before: String, _ after: String, _ expected: String
    ) {
        let s = Self.session(before, after)
        #expect(s.doc.text == expected)
        #expect(s.overCalls == 0)
    }

    @Test("a pause inside a long word changes nothing")
    func pauseInLongWord() {
        var s = InPlaceSession()
        s.interval = 0.4
        s.type("translates words ")
        #expect(s.doc.text == "translates words ")
    }

    /// Discord runs ⇧Return itself. "s" in "translate" already read the text once.
    @Test(
        "a foreign word that was checked is checked again after a pause: Return may have come then",
        arguments: [
            ("google translate", "cungx nhuw ", "google translate\ncũng như "),
            ("google translate", "h⌫cungx nhuw ", "google translate\ncũng như "),
            ("server", "guiwx ", "server\ngữi "),
            ("keyboard", "ddung roofi ", "keyboard\nđung rồi "),
        ])
    func checkedWord(_ before: String, _ after: String, _ expected: String) {
        var s = InPlaceSession()
        s.interval = 0.1
        s.type(before)
        s.doc.endWordText = "\n"
        s.doc.defaultAction(.endWord)
        s.interval = 0.4
        s.type(String(after.prefix(1)))
        s.interval = 0.1
        s.type(String(after.dropFirst()))
        #expect(s.doc.text == expected)
    }

    @Test("Tab the app turned into spaces ends the word too")
    func unseenTabAsSpaces() {
        let s = Self.session("Sunrise", unseen: "    ", "carr ")
        #expect(s.doc.text == "Sunrise    car ")
        #expect(s.overCalls == 0)
    }

    @Test("a newline with the indentation the app added ends the word")
    func unseenReturnWithIndent() {
        let s = Self.session("Sunrise", unseen: "\n  ", "Raats ")
        #expect(s.doc.text == "Sunrise\n  Rất ")
        #expect(s.overCalls == 0)
    }

    @Test(
        "keys in a burst split at the unseen newline as well",
        arguments: [
            ("Quans Sunrise", "Raats ngon ", "Quán Sunrise\nRất ngon "),
            // The check of a word past valid (D11 "Từ đã hết hợp lệ") reads at the first "d".
            ("tooi", "ddi ", "tôi\nđi "),
        ])
    func burst(_ before: String, _ after: String, _ expected: String) {
        let s = Self.session(before, after, interval: 0.02)
        #expect(s.doc.text == expected)
        #expect(s.overCalls == 0)
    }

    // MARK: Guards against a false split

    @Test("punctuation the app inserted is not a word end Lynk Key missed")
    func punctuationIsNotSplit() {
        let s = Self.session("Sunrise", unseen: "-", "Raats ")
        #expect(!s.kinds.contains(.unseenWordEnd))
        #expect(s.doc.text.hasPrefix("Sủnise-"))
    }

    @Test("a space the app put before letters it had already answered for is not split")
    func spaceBeforeLastAnswerIsNotSplit() {
        var s = InPlaceSession()
        s.interval = 0.08
        // The check of "Sủni" (D11 "Từ đã hết hợp lệ") asks at "s": the app answers there.
        s.type("Sunrise")
        // The app puts a space before "ise", where letters typed before that answer are.
        s.doc.text = "Sủn ise"
        s.doc.cursor = 7
        s.type("Raats ")
        #expect(!s.kinds.contains(.unseenWordEnd))
        #expect(s.overCalls == 0)
    }

    @Test("a word the app changed before its newline is not split")
    func changedWordIsNotSplit() {
        var s = InPlaceSession()
        s.interval = 0.08
        s.type("Sunrise")
        // The app rewrites the word (autocorrect) and adds the newline.
        s.doc.text = "Sonrise\n"
        s.doc.cursor = 8
        s.type("Raats ")
        #expect(!s.kinds.contains(.unseenWordEnd))
        #expect(s.doc.text.hasPrefix("Sonrise\n"))
        #expect(s.overCalls == 0)
    }

    @Test("letters after the newline that Lynk Key did not type are not split")
    func otherLettersAreNotSplit() {
        var s = InPlaceSession()
        s.interval = 0.08
        s.type("Sunrise")
        // The app adds a newline and a letter of its own.
        s.doc.text = "Sủnise\nX"
        s.doc.cursor = 8
        s.type("Raats ")
        #expect(!s.kinds.contains(.unseenWordEnd))
        #expect(s.doc.text.hasPrefix("Sủnise\nX"))
        #expect(s.overCalls == 0)
    }
}
