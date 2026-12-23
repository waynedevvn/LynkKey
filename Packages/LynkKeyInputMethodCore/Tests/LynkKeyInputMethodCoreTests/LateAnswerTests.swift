import Foundation
import Testing

@testable import LynkKeyInputMethodCore

@Suite("In-place mode with an app that answers late (Chrome with a busy page)")
struct LateAnswerTests {
    /// Words that came out wrong in Chrome with a busy page (docs/internal/research/LateAnswerFixes.md),
    /// with each late answer as logged: the text from before the latest edits (form a), or
    /// that text with the latest key inserted at the caret the page reported (Chromium's
    /// cache, form b). Each pair is keys, then the text the app answered them from (nil: on
    /// time).
    @Test(
        "words that came out wrong in Chrome with a busy page, replayed with the logged answers: the text is right",
        arguments: [
            // One edit late at the first replacement of a word.
            ([("nguoiwf ban", nil), ("j", "người ba"), (" ", nil)], "người bạn "),
            ([("truwocs me", nil), ("e", "trước m"), ("ting ", nil)], "trước meeting "),
            ([("mooix ngay", nil), ("f", "mỗi nga"), (". ", nil)], "mỗi ngày. "),
            ([("phari vie", nil), ("e", "phải vi"), ("tjs ", nil)], "phải viết "),
            ([("meeting chie", nil), ("e", "meeting chi"), ("uf nay", nil)], "meeting chiều nay"),
            ([("Sa", nil), ("s", "S"), ("ng nay", nil)], "Sáng nay"),
            // The answer one behind the followed caret in Chromium's cache form.
            ([("gửi email hoi", nil), ("r", "gửi email hi"), (" veef", nil)], "gửi email hỏi về"),
            (
                [("project. Minh", nil), ("f", "project. Mih"), (" phari", nil)],
                "project. Mình phải"
            ),
            ([("meeting chie", nil), ("e", "meeting che"), ("uf nay", nil)], "meeting chiều nay"),
            ([("daanx nhe", nil), ("s", "dẫn ne"), (". ", nil)], "dẫn nhé. "),
            ([("cuar dea", nil), ("d", "của da"), ("line ", nil)], "của deadline "),
            // A stale answer taken as the followed caret must not hide the next one.
            (
                [
                    ("tieesng Anh kho", nil), ("o", "tiếng Anh ko"), ("ng⌫g kho", nil),
                    ("s", "tiếng Anh không ko"),
                    (", ", nil),
                ], "tiếng Anh không khó, "
            ),
            // The D11 check of a word that stopped being Vietnamese, one edit late.
            ([("cuar dea", nil), ("d", "của de"), ("line ", nil)], "của deadline "),
            // The D20 read after ⌫ answered from before the ⌫.
            ([("nay. Hoc ⌫", nil), ("j", "nay. Hoc "), (" tieesng", nil)], "nay. Học tiếng"),
            // Answers behind the input method's own replacements.
            (
                [
                    ("caanf dduwo", nil), ("w", "cần đư"), ("jc luyeen", nil),
                    ("j", "cần được luye"), (" ", nil),
                ],
                "cần được luyện "
            ),
        ] as [([(String, String?)], String)])
    func loggedWords(_ segments: [(String, String?)], _ expected: String) {
        var s = LateSession()
        for (keys, late) in segments { s.type(keys, answeredFrom: late) }
        #expect(s.appText == expected)
        #expect(!s.kinds.contains(.lateGuess))
        #expect(s.overCalls == 0)
    }

    /// Chrome, busy page, a person's fast pace (`docs/internal/research/LateAnswerFixes.md`
    /// 3.3, "đụơc"): at "o" the answer lacks "u" → "ư", which leaves the caret where it was,
    /// so the answer is the followed caret without being on time; at "j" it is three edits late.
    @Test(
        "được: an answer at the followed caret that lacks a replacement leaving the caret in place is not on time"
    )
    func caretNeutralLateAnswer() {
        var s = LateSession()
        s.type("Hoc ⌫j tieesng Anh khoong⌫g khos, chir caanf ")
        s.interval = 0.06
        s.type("dduw")
        s.type("owj", answeredFrom: "Học tiếng Anh không khó, chỉ cần đu")
        s.type("c ")
        #expect(s.appText == "Học tiếng Anh không khó, chỉ cần được ")
        #expect(s.overCalls == 0)
    }

    /// "ww" turns "ư" into "w" (D23, D26), which leaves the caret where it was, and locks the
    /// word, so "o" reads it (D11 "Từ đã hết hợp lệ"). An app one edit late answers at the
    /// followed caret with "ư". VS Code typed "ưork " here, with a resync at "o"; the text it
    /// read there is not logged, this answer is the one that gives that output.
    @Test(
        "wwork: the check of a locked word answered at the followed caret from before ư → w is late, not a resync",
        arguments: ["", "Hello "])
    func lockedWordAnsweredBeforeSameLengthReplacement(_ before: String) {
        var s = LateSession(before)
        s.type("ww")
        s.type("o", answeredFrom: before + "ư")
        #expect(s.last.kind != .resync && s.last.kind != .resyncPass)
        s.type("rk ")
        #expect(s.appText == before + "work ")
        #expect(s.overCalls == 0)
    }

    /// The app really changed the locked word, to a text no edit of this composer left at
    /// the caret: the check re-reads it (D11 "Từ đã hết hợp lệ").
    @Test("wwork: a locked word the app changed to other letters at the followed caret is re-read")
    func lockedWordChangedByAppAtCaret() {
        var s = LateSession("Hello ")
        s.type("ww")
        s.appEdit("Hello a")
        s.type("s")
        #expect(s.last.kind == .resync)
        #expect(s.appText == "Hello á")
        #expect(s.overCalls == 0)
    }

    /// The app changed the locked word back to exactly the text before the same-length
    /// replacement, without the input method seeing it: that text is taken for a late answer,
    /// so the key goes in as a letter after it and nothing is overwritten.
    @Test("D11 accepted consequence: ww, the app's text turned back to ư unseen, then s gives ưs")
    func lockedWordTurnedBackByApp() {
        var s = LateSession("Hello ")
        s.type("ww")
        s.appEdit("Hello ư")
        s.type("s")
        #expect(s.last.kind != .resync && s.last.kind != .resyncPass)
        #expect(s.appText == "Hello ưs")
        #expect(s.overCalls == 0)
    }

    /// Chrome, busy page, a person's fast pace (`docs/internal/research/LateAnswerFixes.md`
    /// 3.3, "mọot"): the page stops after "Sáng nay " and Chromium's cache writes "m" and "o"
    /// at the caret the page reported. No answer was on time since the start of the document;
    /// the caret the D20 read anchored at the first key counts as one.
    @Test(
        "busy page, start of the document: a late answer with no answer on time yet is proved from the anchor"
    )
    func lateFromDocumentStart() {
        var s = LateSession()
        let gaps = [
            0.2, 0.03, 0.054, 0.066, 0.041, 0.056, 0.218, 0.103, 0.043, 0.062, 0.195, 0.049, 0.068,
            0.05, 0.066, 0.1,
        ]
        let logged: [Int: String] = [2: "S", 12: "Sáng nay o", 13: "Sáng nay o"]
        for (index, (route, gap)) in zip(routes("Sasng nay mojot "), gaps).enumerated() {
            s.interval = gap
            s.key(route, answeredFrom: logged[index])
        }
        #expect(s.appText == "Sáng nay một ")
        #expect(s.overCalls == 0)
    }

    /// Chrome, busy page, 10 ms between keys (`docs/internal/research/LateAnswerFixes.md` 3.3,
    /// "Hếcj tieng"): the D20 read at "j" after "Hoc ⌫" answers after "Ho", too far behind to
    /// prove, and the next word's answers stay there. Anchoring at that answer would make
    /// "tieesng" replace the "o" of "Hoc"; not anchored, the next word is proved late.
    @Test("busy page, 10 ms: a D20 read in a burst far behind does not move the followed caret")
    func staleTypedWordReadInBurst() {
        var s = LateSession("chiều nay. ")
        s.interval = 0.017
        s.type("Hoc")
        s.interval = 0.058
        s.type(" ")
        s.interval = 0.01
        s.type("⌫")
        s.interval = 0.033
        s.type("j", answeredFrom: "chiều nay. H ")
        s.interval = 0.017
        s.type(" tiees", answeredFrom: "chiều nay. Ho")
        s.type("ng ")
        #expect(s.appText == "chiều nay. Hocj tiếng ")
        #expect(s.overCalls == 0)
    }

    /// VS Code, a new document, keys 10–20 ms apart ("êhieuf"): at the second "e" the answer is 1 with the caret followed at 4. The text before
    /// it is "C" (the app applied the first key) or, in Chromium's cache form, "e" (the page
    /// applied none, the cache holds the latest key at caret 0).
    @Test(
        "first word of an empty document, keys in a burst, the answer three keys behind: replaced at the followed caret",
        arguments: ["C", "e"])
    func firstWordOfEmptyDocument(_ answered: String) {
        var s = LateSession()
        s.interval = 0.01
        s.type("Chie")
        s.type("e", answeredFrom: answered)
        #expect(s.last.kind == .late)
        #expect(s.last.attempt?.followedCaret == 4)
        s.type("uf nay ")
        #expect(s.appText == "Chiều nay ")
        #expect(s.overCalls == 0)
    }

    /// The opposite case: with nothing of the app's text to compare, only keys in one burst
    /// count as an app that is late; after a pause a person may have clicked (a click IMK
    /// does not report, D11).
    @Test(
        "first word typed in a burst, a pause, an unreported click to the start: the answer stands")
    func clickToStartAfterBurst() {
        var s = LateSession()
        s.interval = 0.01
        s.type("Chie")
        s.appEdit("Chie", caret: 0)
        s.interval = 0.5
        s.type("e")
        #expect(s.appText == "eChie")
        #expect(!s.kinds.contains(.late) && !s.kinds.contains(.lateGuess))
        #expect(s.overCalls == 0)
    }

    @Test(
        "first replacement of a word, the answer one unit behind, not provable, the word not before it: replaced at the followed caret"
    )
    func guessAtFirstReplacement() {
        var s = LateSession()
        s.type("nguoiwf ban")
        s.type("j", answeredFrom: "người xa")
        #expect(s.last.kind == .lateGuess)
        #expect(s.client.inserts.last?.text == "ạn")
        #expect(s.client.inserts.last?.range == NSRange(location: 7, length: 2))
        #expect(s.appText == "người bạn")
        #expect(s.overCalls == 0)
    }

    /// The app shortened the text before the word ("--" to "—"), so the whole word stands
    /// before its answer.
    @Test(
        "first replacement of a word, the answer one unit behind with the whole word before it: replaced at the answer"
    )
    func wholeWordBeforeAnswer() {
        var s = LateSession()
        s.type("a -- ")
        s.appEdit("a — ")
        s.type("vie")
        s.type("e")
        #expect(s.last.kind == .replace)
        #expect(s.client.inserts.last?.range == NSRange(location: 6, length: 1))
        #expect(s.appText == "a — viê")
        #expect(s.overCalls == 0)
    }

    @Test(
        "held text, first replacement of a word in a burst, an answer that is no state of the held text: replaced at the held caret"
    )
    func guessInHeldText() {
        var s = HeldTextComposerTests.Session.detected()
        s.type(" tiee", answers: [4: (2, "ab")])
        #expect(s.last.kind == .lateGuess)
        #expect(s.sent == "ê 2,1")
        #expect(s.overCalls == 0)
    }

    /// The app turns "--" into "—" (macOS smart dashes) when the next key comes: its text is
    /// one unit shorter than the text this composer typed, at a human pace or in a burst.
    @Test(
        "text shortened by the app at a word boundary: the answer is believed, not taken for a late one",
        arguments: [0.1, 0.005])
    func shortenedByApp(_ interval: TimeInterval) {
        var s = LateSession()
        s.interval = interval
        s.type("a -- ")
        s.appEdit("a — ")
        s.type("vieetj ")
        #expect(s.appText == "a — việt ")
        #expect(!s.kinds.contains(.late) && !s.kinds.contains(.lateGuess))
        #expect(s.overCalls == 0)
    }
}
