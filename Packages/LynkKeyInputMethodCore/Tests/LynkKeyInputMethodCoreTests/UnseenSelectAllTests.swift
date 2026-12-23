import Foundation
import LynkKeyEngine
import LynkKeyShared
import Testing

@testable import LynkKeyInputMethodCore

/// D11 "Sau phím tắt" for a ⌘A the app runs as a menu key equivalent (TextEdit, Notes): the
/// input method sees only ⌘ go up (`UnseenShortcut`, `InPlaceComposer.unseenShortcut`), after
/// the app selected everything; ⌘ pressed alone keeps the word.
@Suite("InPlaceComposer: typing over a ⌘A the input method saw only as ⌘ going up (D11)")
struct UnseenSelectAllTests {
    /// Types `before`, selects everything as the app's ⌘A does, lets ⌘ go up, then types `after`.
    private static func session(_ before: String, _ after: String, interval: TimeInterval)
        -> InPlaceSession
    {
        var s = InPlaceSession()
        s.interval = interval
        s.type(before)
        s.doc.selectionLength = (s.doc.text as NSString).length
        s.commandUp()
        s.type(after)
        return s
    }

    @Test(
        "⌘A mid-word, then a new word: none of the old word's letters come back",
        arguments: [0.01, 0.03, 0.08, 0.2])
    func midWord(interval: TimeInterval) {
        let s = Self.session("Hoom nay hu", "ongs ", interval: interval)
        #expect(s.doc.text == "óng ")
        #expect(s.overCalls == 0)
    }

    @Test(
        "⌘A after a sentence with no space, then a sentence: the first word gets its mark",
        arguments: [0.01, 0.03, 0.08, 0.2])
    func afterSentence(interval: TimeInterval) {
        let s = Self.session("Hoom nay trowif ddepj", "Chucs muwngf ", interval: interval)
        #expect(s.doc.text == "Chúc mừng ")
        #expect(s.overCalls == 0)
    }

    @Test(
        "⌘A before the last word got its mark, then a sentence: the regression case `select-all-mid-word`",
        arguments: [0.01, 0.03, 0.08, 0.2])
    func beforeLastMark(interval: TimeInterval) {
        let s = Self.session("Banj thaatj gioi", "Chucs muwngf ", interval: interval)
        #expect(s.doc.text == "Chúc mừng ")
        #expect(s.overCalls == 0)
    }

    @Test(
        "⌘A after one or two letters, then a word marked at its second key",
        arguments: [0.01, 0.03, 0.08, 0.2])
    func shortWords(interval: TimeInterval) {
        #expect(Self.session("hu", "aj ", interval: interval).doc.text == "ạ ")
        #expect(Self.session("dd", "oong ", interval: interval).doc.text == "ông ")
        #expect(Self.session("nguoiw", "ngs ", interval: interval).doc.text == "ngs ")
    }

    /// Every pair gives what `after` gives typed alone, at every pace, with every range inside
    /// the text (`FakeDocument` traps on a range past its end).
    @Test("sweep: the text before ⌘A never changes what is typed after it")
    func sweep() {
        let befores = [
            "hu", "Banj thaatj gioi", "Hoom nay hu", "ddepj", "Hoom nay trowif ddepj", "nguoiw",
            "Chuc", "ban",
            "vieetj", "tieengs", "a", "xin chaof", "dd", "huow",
        ]
        let afters = [
            "ongs ", "Chucs muwngf ", "Banj ", "ems ", "aj ", "ddi ", "oong ", "ngs ", "uwowngf ",
            "s ", "f ", "chaof banj ",
        ]
        for after in afters {
            var alone = InPlaceSession()
            alone.type(after)
            for before in befores {
                for interval in [0.01, 0.03, 0.08, 0.2] {
                    let s = Self.session(before, after, interval: interval)
                    #expect(s.doc.text == alone.doc.text, "\(before) ⌘A \(after) at \(interval)")
                    #expect(s.overCalls == 0, "\(before) ⌘A \(after) at \(interval)")
                }
            }
        }
    }

    @Test(
        "⌘ pressed alone mid-word keeps the word on both sides: D4 restores, marks apply",
        arguments: [0.01, 0.2])
    func commandAlone(interval: TimeInterval) {
        for (before, after, expected) in [
            ("express", " ", "express "), ("windo", "ws ", "windows "),
            ("Vieet", "j ", "Việt "), ("chaof", " banj ", "chào bạn "),
        ] {
            var s = InPlaceSession()
            s.interval = interval
            s.type(before)
            s.commandUp()
            s.type(after)
            #expect(s.doc.text == expected, "\(before) ⌘ \(after)")
            #expect(s.kinds.contains(.shortcutKept), "\(before) ⌘ \(after)")
            #expect(s.overCalls == 0)
        }
    }

    @Test(
        "⌘ pressed alone with no caret followed yet (D20 off, nothing asked): the word is kept",
        arguments: [0.01, 0.2])
    func commandAloneNothingFollowed(interval: TimeInterval) {
        var settings = LynkKeySettings.defaults
        settings.addMarksToTypedWords = false
        for (before, after, expected) in [("tha", "f ", "thà "), ("windo", "ws ", "windows ")] {
            var s = InPlaceSession(settings: settings)
            s.interval = interval
            s.type(before)
            s.commandUp()
            s.type(after)
            #expect(s.doc.text == expected, "\(before) ⌘ \(after)")
            #expect(s.kinds.contains(.shortcutKept), "\(before) ⌘ \(after)")
        }
    }

    @Test(
        "⌘A with no caret followed yet (D20 off): the selection still ends the word",
        arguments: [0.01, 0.2])
    func selectAllNothingFollowed(interval: TimeInterval) {
        var settings = LynkKeySettings.defaults
        settings.addMarksToTypedWords = false
        var s = InPlaceSession(settings: settings)
        s.interval = interval
        s.type("hu")
        s.doc.selectionLength = (s.doc.text as NSString).length
        s.commandUp()
        s.type("ongs ")
        #expect(s.doc.text == "óng ")
        #expect(!s.kinds.contains(.shortcutKept))
    }

    /// The accepted consequence in D11 "Sau phím tắt": keeping a word on an answer behind the
    /// caret followed would take an unseen ⌘Z for a late app.
    @Test(
        "⌘ pressed alone while the app answers without the last key: the word ends as after a shortcut"
    )
    func commandAloneLateAnswer() {
        var s = LateSession()
        s.type("expres")
        s.type("s")
        s.commandUp(answeredFrom: "expres")
        s.type(" ")
        #expect(s.kinds.contains(.reset))
        #expect(s.appText == "êps ")
    }

    @Test(
        "an unseen ⌘Z that takes the text back moves the caret back: the word ends",
        arguments: [0.01, 0.2])
    func unseenUndo(interval: TimeInterval) {
        for (before, undone, after, expected) in [
            ("Chao", "Ch", "aof ", "Chào "),
            ("Hoom nay vieet", "Hôm nay vi", "eetj ", "Hôm nay việt "),
        ] {
            var s = InPlaceSession()
            s.interval = interval
            s.type(before)
            s.doc.text = undone
            s.doc.cursor = (undone as NSString).length
            s.commandUp()
            s.type(after)
            #expect(s.doc.text == expected, "\(before) ⌘Z \(after)")
        }
    }
}
