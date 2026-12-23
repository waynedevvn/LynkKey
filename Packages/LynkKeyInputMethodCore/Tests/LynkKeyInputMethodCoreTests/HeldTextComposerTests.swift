import Foundation
import LynkKeyEngine
import LynkKeyShared
import Testing

@testable import LynkKeyInputMethodCore

@Suite(
    "In-place mode with a client that holds only the word before the caret (answers from Cursor logs)"
)
struct HeldTextComposerTests {
    struct Session {
        var engine = VietEngine(options: LynkKeySettings.defaults.engineOptions)
        var composer = InPlaceComposer()
        let client = ScriptedClient()
        var now: TimeInterval = 0
        var last = InPlaceComposer.Outcome()
        var overCalls = 0

        /// Keys 10 ms apart; `answers` by key index (a key that asks must have one).
        mutating func type(_ keys: String, answers: [Int: (Int, String)] = [:]) {
            for (i, route) in routes(keys).enumerated() {
                now += 0.01
                if let a = answers[i] { client.answer = (a.0, a.1) }
                let (s, r, n) = (client.selections, client.reads, client.inserts.count)
                last = composer.handle(route, time: now, engine: &engine, client: client)
                if client.selections - s > 1 + last.allowedExtraAsks || client.reads - r > 1
                    || client.inserts.count - n > 1
                {
                    overCalls += 1
                }
                if answers[i] == nil, client.selections != s {
                    Issue.record("key \(i) asked with no answer set")
                }
            }
        }

        var lastInsert: (text: String, range: NSRange)? { client.inserts.last }
        /// The last insertText as "text location,length".
        var sent: String {
            guard let last = client.inserts.last else { return "-" }
            return "\(last.text) \(last.range.location),\(last.range.length)"
        }

        /// A new file in Cursor's editor, "chiều này" typed: the D20 read at "c" answers 0,
        /// the replacements of "chiều" are on time, and "này" is where the answer (3 "nay")
        /// first differs from the caret followed from the start of the document.
        static func detected() -> Session {
            var s = Session()
            s.type(
                "chieeuf nayf",
                answers: [0: (0, ""), 4: (4, "chie"), 6: (5, "chiêu"), 11: (3, "nay")])
            return s
        }
    }

    @Test(
        "the held text is detected at the first word whose answer differs from the followed caret")
    func detection() {
        let s = Session.detected()
        #expect(s.composer.tracker.coordinates == .heldText)
        #expect(s.last.held.switched == .held)
        #expect(s.sent == "ày 1,2")
        #expect(s.overCalls == 0)
    }

    /// A new file in Cursor's editor, keys 5 ms apart: at "s" the answer is 1 with "a", and the
    /// first answers at "j" measured there are states of one unit (`docs/internal/Compatibility.md` 5.4).
    @Test(
        "Sasng nay moj: a state of one unit at j switches to held text and gives mọ at 1,1",
        arguments: [(2, " o"), (1, "m"), (2, "mo")])
    func detectionAtFirstReplacementAfterSpace(_ location: Int, _ before: String) {
        var s = Session()
        s.type("Sasng nay moj", answers: [0: (0, ""), 2: (1, "a"), 12: (location, before)])
        #expect(s.composer.tracker.coordinates == .heldText)
        #expect(s.last.held.switched == .held)
        #expect(s.sent == "ọ 1,1")
        #expect(s.overCalls == 0)
    }

    /// The three answers measured at "j" in the editor of Cursor 3.31.15 (`docs/internal/Compatibility.md`
    /// 5.4): 3 with "Hoc" (on time), 4 with "Hoc " (the cache before the ⌫), 1 with " "
    /// (after the space). Each gives the range 1,2 in the held word.
    @Test(
        "Hoc ⌫j after detection: each measured answer gives Học at 1,2",
        arguments: [
            (3, "Hoc", InPlaceComposer.HeldCheck.Answer.now), (4, "Hoc ", .cache),
            (1, " ", .before),
        ])
    func addMarksAfterBackspace(
        _ location: Int, _ before: String, _ expected: InPlaceComposer.HeldCheck.Answer
    ) {
        var s = Session.detected()
        s.type(". Hoc ⌫j", answers: [7: (location, before)])
        #expect(s.last.kind == .seed)
        #expect(s.sent == "ọc 1,2")
        #expect(s.last.held.answer == expected)
        #expect(s.last.held.inHeldText && s.last.held.length == 3)
        #expect(s.overCalls == 0)
    }

    @Test(
        "D4 restore at a word end, D26 double key and a key after ⌫ (D32): ranges in the held word")
    func otherReplacements() {
        // "metr" shows "mẻt"; the space restores "etr " over "ẻt", ending at the held caret.
        var s = Session.detected()
        s.type(" metr ", answers: [4: (3, "met"), 5: (3, "mẻt")])
        #expect(s.sent == "etr  1,2")
        // "car" shows "cả"; the second r undoes the mark: "ar" over "ả".
        var d = Session.detected()
        d.type(" carr", answers: [3: (2, "ca"), 4: (2, "cả")])
        #expect(d.sent == "ar 1,1")
        // "hoaf" shows "hoà"; ⌫ goes to the app with no call, and "s" marks the "ho" left.
        var b = Session.detected()
        b.type(" hoaf", answers: [4: (3, "hoa")])
        let inserts = b.client.inserts.count
        b.type("⌫")
        #expect(b.last.consumed == false && b.client.inserts.count == inserts)
        b.type("s", answers: [0: (2, "ho")])
        #expect(b.sent == "ó 1,1")
        #expect(s.overCalls == 0 && d.overCalls == 0 && b.overCalls == 0)
    }

    @Test(
        "an answer that shows the document: back to its coordinates, the key handled as a mismatch there"
    )
    func switchBack() {
        var s = Session.detected()
        s.type(" tiee", answers: [4: (219, "Sáng nay chiều này. tie")])
        #expect(s.composer.tracker.coordinates == .document)
        #expect(s.last.held.switched == .doc)
    }
}
