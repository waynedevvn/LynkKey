import Foundation
import LynkKeyEngine
import LynkKeyShared
import Testing

@testable import LynkKeyInputMethodCore

/// D11 "Sau phím tắt" in Chrome, which runs a menu shortcut (⌘A, ⌘Z, ⌘⇧Z) only once the page
/// gives the key back, so the keys typed meanwhile reach the page first, and the first answer
/// after the shortcut may be from before the page applied it. The answers and the order the
/// page applied the shortcut in are those of the Debug logs of `regression.sh` at 10 ms
/// (`docs/internal/research/ChromeShortcutOrder.md` section 1).
@Suite("InPlaceComposer: a shortcut the app applies after the keys typed next (D11)")
struct LateShortcutTests {
    private static let sentence = "Hoom nay trowif ddepj"

    /// `undo-redo`: the page undid "ẹp" before the space, but answered the space and ⌘ going
    /// up from before the undo; the redo came after the space and did nothing. At "s" the page
    /// answered without "ua".
    @Test("⌘Z applied after its answer: the mark goes on the word the page holds")
    func undoAppliedLate() {
        var s = LateSession()
        s.interval = 0.01
        s.type(Self.sentence)
        #expect(s.appText == "Hôm nay trời đẹp")
        s.key(.ignore)
        s.key(.ignore)
        s.appEdit("Hôm nay trời đ")
        s.type(" ", answeredFrom: "Hôm nay trời đẹp")
        s.commandUp(answeredFrom: "Hôm nay trời đẹp ")
        s.type("qua")
        s.type("s", answeredFrom: "Hôm nay trời đ q")
        s.type(" ")
        #expect(s.appText == "Hôm nay trời đ quá ")
        #expect(s.kinds.contains(.afterShortcut))
        #expect(s.overCalls == 0)
    }

    /// The first replacement comes as many units after the anchor as the undo removed: a proof
    /// lacking every edit since the anchor would fit without comparing anything read.
    @Test(
        "⌘Z applied after its answer, a word marked at its second unit",
        arguments: [
            (" ddi ", "Hôm nay trời đ đi "), (" ow ", "Hôm nay trời đ ơ "),
            (" ex ", "Hôm nay trời đ ẽ "), (" express ", "Hôm nay trời đ express "),
        ])
    func undoAppliedLateShortWord(keys: String, expected: String) {
        var s = LateSession()
        s.interval = 0.01
        s.type(Self.sentence)
        s.key(.ignore)
        s.appEdit("Hôm nay trời đ")
        s.type(" ", answeredFrom: "Hôm nay trời đẹp")
        s.type(String(keys.dropFirst()))
        #expect(s.appText == expected)
        #expect(s.overCalls == 0)
    }

    /// No space after the shortcut: the D20 read at "q" anchors, and the word read ends with "đ".
    @Test("⌘Z applied after its answer, the next word typed with no space")
    func undoAppliedLateNoSpace() {
        var s = LateSession()
        s.interval = 0.01
        s.type(Self.sentence)
        s.key(.ignore)
        s.appEdit("Hôm nay trời đ")
        s.type("q", answeredFrom: "Hôm nay trời đẹp")
        s.type("ua")
        s.type("s", answeredFrom: "Hôm nay trời đqu")
        s.type(" ")
        #expect(s.appText == "Hôm nay trời đquá ")
        #expect(s.kinds.contains(.afterShortcut))
    }

    @Test("⌘Z applied after its answer, the page on time at the mark")
    func undoAppliedLateOnTime() {
        var s = LateSession()
        s.interval = 0.01
        s.type(Self.sentence)
        s.key(.ignore)
        s.appEdit("Hôm nay trời đ")
        s.type(" ", answeredFrom: "Hôm nay trời đẹp")
        s.type("quas muwngf ")
        #expect(s.appText == "Hôm nay trời đ quá mừng ")
        #expect(s.kinds.contains(.afterShortcut))
    }

    /// `select-all`: the D20 read at "C" answered before the page selected everything, so "C"
    /// went in after "đẹp"; the page then selected all of it and "huc" typed over it.
    @Test(
        "⌘A applied after the first letter: the word gets its first letter back",
        arguments: ["huc", "hu"])
    func selectAllAfterFirstLetter(answer: String) {
        var s = LateSession()
        s.interval = 0.01
        s.type(Self.sentence)
        s.key(.ignore)
        s.type("C")
        #expect(s.appText == "Hôm nay trời đẹpC")
        s.appEdit("")
        s.type("huc")
        s.type("s", answeredFrom: answer)
        s.type(" muwngf ")
        #expect(s.appText == "Chúc mừng ")
        #expect(s.kinds.contains(.restoreStart))
        #expect(s.overCalls == 0)
    }

    @Test("⌘A applied after two letters: both come back")
    func selectAllAfterTwoLetters() {
        var s = LateSession()
        s.interval = 0.01
        s.type(Self.sentence)
        s.key(.ignore)
        s.type("Ch")
        s.appEdit("")
        s.type("aof ")
        #expect(s.appText == "Chào ")
        #expect(s.kinds.contains(.restoreStart))
    }

    /// What the page typed over belongs to a word that ended: nothing is written back.
    @Test("⌘A applied after a whole word: the next word is typed as the page holds it")
    func selectAllAfterWord() {
        var s = LateSession()
        s.interval = 0.01
        s.type(Self.sentence)
        s.key(.ignore)
        s.type("Chucs ")
        s.appEdit("")
        s.type("muwngf ")
        #expect(s.appText == "mừng ")
        #expect(!s.kinds.contains(.restoreStart))
    }

    /// One unit of what was typed since the shortcut is not enough to place the caret.
    @Test(
        "⌘A applied after the first letter, the page answering with one letter: its answer stands")
    func oneUnitRead() {
        var s = LateSession()
        s.interval = 0.01
        s.type(Self.sentence)
        s.key(.ignore)
        s.type("C")
        s.appEdit("")
        s.type("h")
        s.type("w", answeredFrom: "h")
        #expect(!s.kinds.contains(.restoreStart))
        #expect(!s.kinds.contains(.afterShortcut))
    }

    /// The same keys in an app that applies the shortcut before answering (TextEdit) give what
    /// they always gave.
    @Test("shortcut applied before the answer: unchanged", arguments: [0.01, 0.2])
    func appliedOnTime(interval: TimeInterval) {
        var s = LateSession()
        s.interval = interval
        s.type(Self.sentence)
        s.key(.ignore)
        s.appEdit("Hôm nay trời đ")
        s.type(" quas ")
        #expect(s.appText == "Hôm nay trời đ quá ")
        #expect(!s.kinds.contains(.afterShortcut))
        #expect(!s.kinds.contains(.restoreStart))
    }
}

@Suite("CursorTracker: where the text read puts a caret anchored after a shortcut (D11)")
struct CursorTrackerShortcutTests {
    private static func tracker(afterShortcut: Bool) -> CursorTracker {
        var t = CursorTracker()
        t.anchor(at: 16, afterShortcut: afterShortcut)
        for unit in [" ", "q", "u", "a"] { t.typedAtCaret(unit) }
        return t
    }

    private static func units(_ text: String) -> [UInt16] { Array(text.utf16) }

    @Test("the text read is what was typed less its last two edits: the caret moves by -2")
    func lacking() {
        let t = Self.tracker(afterShortcut: true)
        let resolved = t.resolveAfterShortcut(
            Self.units("trời đ q"), at: NSRange(location: 16, length: 0),
            word: Self.units("qua"), accept: { _ in true })
        #expect(resolved == .init(offset: -2, lacking: 2))
    }

    @Test("no shortcut before the anchor, or an answer at the caret: nothing to resolve")
    func notAfterShortcut() {
        let read = Self.units("trời đ q")
        #expect(
            Self.tracker(afterShortcut: false).resolveAfterShortcut(
                read, at: NSRange(location: 16, length: 0), word: Self.units("qua"),
                accept: { _ in true }) == nil)
        #expect(
            Self.tracker(afterShortcut: true).resolveAfterShortcut(
                read, at: NSRange(location: 20, length: 0), word: Self.units("qua"),
                accept: { _ in true }) == nil)
    }

    @Test("text that does not end with what was typed is not placed")
    func otherText() {
        let t = Self.tracker(afterShortcut: true)
        #expect(
            t.resolveAfterShortcut(
                Self.units("trời đẹp"), at: NSRange(location: 16, length: 0),
                word: Self.units("qua"), accept: { _ in true }) == nil)
        #expect(
            t.resolveAfterShortcut(
                Self.units("trời đ qa"), at: NSRange(location: 17, length: 0),
                word: Self.units("qua"), accept: { _ in true }) == nil)
    }

    @Test("the end of the word after the start of the document: kept, when all typed is the word")
    func keptEnd() {
        var t = CursorTracker()
        t.anchor(at: 16, afterShortcut: true)
        for unit in ["C", "h", "u", "c"] { t.typedAtCaret(unit) }
        let at3 = NSRange(location: 3, length: 0)
        #expect(
            t.resolveAfterShortcut(
                Self.units("huc"), at: at3, word: Self.units("Chuc"), accept: { _ in true })
                == .init(offset: -17, lacking: 0, kept: 3))
        #expect(
            t.resolveAfterShortcut(
                Self.units("huc"), at: at3, word: Self.units("huc"), accept: { _ in true }) == nil)
        #expect(
            t.resolveAfterShortcut(
                Self.units("xhuc"), at: NSRange(location: 4, length: 0),
                word: Self.units("Chuc"), accept: { _ in true }) == nil)
    }
}
