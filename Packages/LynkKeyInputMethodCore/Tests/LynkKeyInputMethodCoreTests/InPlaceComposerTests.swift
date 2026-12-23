import Foundation
import LynkKeyEngine
import LynkKeyShared
import Testing

@testable import LynkKeyInputMethodCore

@Suite("InPlaceComposer (method A, D20)")
struct InPlaceComposerTests {
    // MARK: In-place replacement

    @Test("the sample sentence, one insertText and at most one selectedRange per key")
    func sample() {
        var s = InPlaceSession()
        s.type("windows carr tooi yeeu tieengs Vieetj, Sunrise ")
        #expect(s.doc.text == "windows car tôi yêu tiếng Việt, Sunrise ")
        #expect(s.overCalls == 0)
        // Words start after a Space typed here: no D20 read. The words that stop being
        // Vietnamese (windows, carr, Sunrise) are checked once each against the app's
        // text (D11).
        #expect(s.reads <= 3)
    }

    @Test("an app that moves the text under the word is caught (D11 mismatch)")
    func mismatch() {
        var s = InPlaceSession()
        s.type("tooi")
        #expect(s.doc.text == "tôi")
        // The app inserts text before the word behind the input method's back.
        s.doc.text = "xx" + s.doc.text
        s.doc.cursor += 2
        s.type("s")
        // Re-synced from the text before the cursor ("xxtôi", not a syllable): nothing
        // replaced at the old position, the key goes in as typed.
        #expect(s.kinds.last == .resyncPass)
        #expect(s.doc.text == "xxtôis")
        #expect(s.overCalls == 0)
    }

    @Test("a click the app did not report — the word is re-read and the key applies (D11)")
    func resyncAfterUnreportedClick() {
        var s = InPlaceSession()
        s.type("oo")
        #expect(s.doc.text == "ô")
        // Chrome's address bar: a click selects everything and the next key replaces it,
        // but the input method is not told; the engine still holds "ô".
        s.doc.text = ""
        s.doc.cursor = 0
        s.type("is")
        // "ôi" + s would replace two letters at a cursor that is not there: mismatch,
        // then the real word "i" is read and the key applies to it.
        #expect(s.doc.text == "í")
        #expect(s.kinds.last == .resync)
        #expect(s.overCalls == 0)
    }

    @Test("a re-synced word the key only adds to (d + w → dư) is written once (D11)")
    func resyncAppends() {
        var s = InPlaceSession()
        s.type("oo")
        // The app's text changed behind the input method's back: "x d" now.
        s.doc.text = "x d"
        s.doc.cursor = 3
        s.type("w")
        #expect(s.doc.text == "x dư")
        #expect(s.kinds.last == .resync)
        #expect(s.overCalls == 0)
    }

    @Test("⌘A the input method never sees — tốt, select all, toots → tốt (D11)")
    func selectAllUnseen() {
        var s = InPlaceSession()
        s.type("toots")
        #expect(s.doc.text == "tốt")
        // Chrome's address bar: ⌘A is a menu shortcut, the input method never gets it;
        // the next key replaces the selection.
        s.doc.text = ""
        s.doc.cursor = 0
        s.type("toots")
        #expect(s.doc.text == "tốt")
        #expect(s.overCalls == 0)
    }

    @Test("⌘A unseen, then the app autocompletes after t — toots → tốt (D11)")
    func selectAllThenAutocomplete() {
        var s = InPlaceSession()
        s.type("toots")
        s.doc.text = ""
        s.doc.cursor = 0
        s.type("t")
        // Chrome's address bar selects a suggestion after the t ("t|witter.com"); the
        // fake reports a selection that ends at its cursor.
        s.doc.text = "twitter.com"
        s.doc.cursor = 11
        s.doc.selectionLength = 10
        s.type("o")
        #expect(s.kinds.last == .resyncPass)
        // Chrome typed the o over its suggestion (the fake cannot): "to", no selection.
        s.doc.text = "to"
        s.doc.cursor = 2
        s.doc.selectionLength = 0
        s.type("ots")
        #expect(s.doc.text == "tốt")
        #expect(s.overCalls == 0)
    }

    @Test("a real English word is checked once and left as typed (D11)")
    func englishWordCheckedOnce() {
        var s = InPlaceSession()
        s.type("windows ")
        #expect(s.doc.text == "windows ")
        #expect(s.reads <= 1)
        #expect(s.overCalls == 0)
    }

    @Test("keys faster than settleInterval do not re-sync (stale snapshot) (D11)")
    func noResyncWhenFast() {
        // Not at the start of a document: there, keys in one burst and an answer from
        // before all of them are an app that is slow to start
        // (`LateAnswerTests.firstWordOfEmptyDocument`).
        var s = InPlaceSession("xy ")
        s.interval = 0.01
        s.type("oo")
        s.doc.text = ""
        s.doc.cursor = 0
        s.type("is")
        #expect(s.kinds.last == .mismatch)
        #expect(s.doc.text == "is")
    }

    // MARK: D20 examples (Decisions.md)

    @Test("viet + j → vietj (not a valid syllable: the key goes in as typed) (D20)")
    func vietJ() {
        var s = InPlaceSession("viet")
        s.type("j")
        #expect(s.doc.text == "vietj")
        // D20 (c): "vietj" is not a prefix, so the j starts a new word (same text).
        #expect(s.kinds == [.seedNone])
        // The key is typed at the caret by the input method (N3).
        #expect(
            s.doc.calls == [
                .selectedRange, .read(NSRange(location: 0, length: 4)), .insert("j", nil),
            ])
    }

    @Test("viet + e + j → việt (D20)")
    func vietEJ() {
        var s = InPlaceSession("viet")
        s.type("ej")
        #expect(s.doc.text == "việt")
        #expect(s.kinds == [.seed, .replace])
        #expect(s.overCalls == 0)
        // Only the first key reads; the second is a normal in-word replacement.
        #expect(s.reads == 1)
    }

    @Test("cả + r → car; the word then restores and locks as typed (D20 + D26)")
    func doubleUndo() {
        var s = InPlaceSession("cả")
        s.type("r")
        #expect(s.doc.text == "car")
        s.type("s ")
        #expect(s.doc.text == "cars ")
    }

    @Test(
        "the ⌫ that deletes the double key's letter goes to the app with no call (N3); the next key marks again (D26)",
        arguments: [
            ("carr", "car", "ca", "r", "cả"), ("aaa", "aa", "a", "a", "â"),
            ("ddd", "dd", "d", "d", "đ"),
            ("nhaamff", "nhâmf", "nhâm", "f", "nhầm"), ("bass", "bas", "ba", "f", "bà"),
            ("tooiss", "tôis", "tôi", "f", "tồi"), ("tesst⌫", "tes", "te", "s", "té"),
        ])
    func backspaceReleasesDoubleLock(
        _ typed: String, _ locked: String, _ afterBackspace: String,
        _ key: String, _ expected: String
    ) {
        var s = Self.backspaceSession()
        s.type(typed)
        #expect(s.doc.text == locked)
        let before = s.doc.calls.count
        s.type("⌫")
        #expect(s.doc.text == afterBackspace)
        #expect(s.consumed.last == false)
        #expect(s.kinds.last == .pass)
        #expect(
            s.doc.calls.count == before,
            "the releasing ⌫ made a call: \(Array(s.doc.calls[before...]))")
        let beforeKey = s.doc.calls.count
        s.type(key)
        #expect(s.doc.text == expected)
        #expect(s.kinds.last == .replace)
        // An ordinary in-word replacement: one selectedRange, one insertText.
        #expect(s.doc.calls.count == beforeKey + 2)
        #expect(s.overCalls == 0)
    }

    @Test("while the double key's letter is shown, ⌫ keeps the lock — tesst⌫s → tess (D26)")
    func backspaceKeepsDoubleLock() {
        var s = Self.backspaceSession()
        s.type("tesst⌫s ")
        #expect(s.doc.text == "tess ")
        #expect(s.overCalls == 0)
    }

    @Test("cả + r → car, ⌫ → ca, r → cả (D20 + D26 + D32)")
    func seededDoubleThenBackspace() {
        var s = InPlaceSession("cả")
        s.type("r⌫r ")
        #expect(s.doc.text == "cả ")
        #expect(s.overCalls == 0)
    }

    @Test("hoc + f → hòc, the word end restores hocf (D20 + D30/D31)")
    func hocF() {
        var s = InPlaceSession("hoc")
        s.type("f")
        #expect(s.doc.text == "hòc")
        s.type(" ")
        #expect(s.doc.text == "hocf ")
    }

    @Test("hoc, Space, ⌫, j → học (D20)")
    func k7() {
        var s = InPlaceSession()
        s.type("hoc ⌫j")
        #expect(s.doc.text == "học")
        #expect(s.kinds.last == .seed)
        s.type(" ")
        #expect(s.doc.text == "học ")
        #expect(s.overCalls == 0)
    }

    @Test("the word is read only up to the cursor, with text before it (D20)")
    func wordAfterText() {
        var s = InPlaceSession("xin chao")
        s.type("f")
        #expect(s.doc.text == "xin chào")
        #expect(s.doc.calls.contains(.read(NSRange(location: 0, length: 8))))
    }

    @Test("VNI digits are mark keys (D20, D36)")
    func vni() {
        var settings = LynkKeySettings.defaults
        settings.typingMethod = .vni
        var s = InPlaceSession("Viet", settings: settings)
        s.type("65")
        #expect(s.doc.text == "Việt")
    }

    @Test("decomposed (NFD) text is replaced over its decomposed length (D20)")
    func decomposed() {
        var s = InPlaceSession("vie\u{0302}t")
        s.type("j")
        #expect(s.doc.text.unicodeScalars.map(\.value) == "việt".unicodeScalars.map(\.value))
    }

    // MARK: D20, when not to read (N3)

    @Test("with adding marks off: no read, the key starts a new word (D20)")
    func off() {
        var settings = LynkKeySettings.defaults
        settings.addMarksToTypedWords = false
        var s = InPlaceSession("hoc", settings: settings)
        s.type("j")
        #expect(s.doc.text == "hocj")
        #expect(s.doc.calls == [.insert("j", nil)])
    }

    @Test("adding marks to typed words is on by default (D15)")
    func defaultOn() {
        #expect(LynkKeySettings.defaults.addMarksToTypedWords)
        #expect(InPlaceComposer().addMarksEnabled)
    }

    @Test("a plain letter reads too and joins a valid prefix; no read inside a word (D20)")
    func letterReadsOnce() {
        var s = InPlaceSession("ho")
        s.type("c")  // not a mark key: reads "ho", "hoc" is a valid prefix (D20, plain letter)
        #expect(s.reads == 1)
        #expect(s.kinds == [.seedPass])
        s.type("j")  // inside the word "hoc" (engine tracks it): normal key
        #expect(s.doc.text == "học")
        #expect(s.reads == 1)
        #expect(s.overCalls == 0)
    }

    @Test("no read after a word-ending key typed here; read again after a reset")
    func knownBoundary() {
        var s = InPlaceSession()
        s.type("hoc ")
        s.type("a")  // after Space typed here: known, no read
        #expect(s.reads == 0)
        s.type("←")
        s.type("f")  // after an arrow: unknown, read the word before the cursor ("a") → seeded
        #expect(s.reads == 1)
        #expect(s.doc.text == "hoc à")
    }

    @Test("a read that finds no word is not repeated for the next key")
    func noWordFound() {
        var s = InPlaceSession("xin, ")
        s.type("a")
        #expect(s.kinds == [.seedNone])
        #expect(s.reads == 1)
        s.type("s")
        #expect(s.doc.text == "xin, á")
        #expect(s.reads == 1)
    }

    @Test("start of the document: one selectedRange, no read")
    func startOfDocument() {
        var s = InPlaceSession()
        s.type("a")
        #expect(s.doc.calls == [.selectedRange, .insert("a", nil)])
        #expect(s.kinds == [.seedNone])
    }

    @Test(
        "a word longer than the read is not Vietnamese: the key and the rest go in as typed (D20 b)"
    )
    func longWord() {
        var s = InPlaceSession("abcdefghijklmnopqrstu")
        s.type("s")
        #expect(s.doc.text == "abcdefghijklmnopqrstus")
        #expect(s.kinds == [.seedPass])
        s.type("as ")
        #expect(s.doc.text == "abcdefghijklmnopqrstusas ")
        #expect(s.reads == 1)
        #expect(s.overCalls == 0)
    }

    @Test("a selection: no read, the key goes to the app, which replaces it (N3)")
    func selection() {
        var s = InPlaceSession("hoc")
        s.doc.selectionLength = 3
        s.type("j")
        #expect(s.doc.calls == [.selectedRange])
        #expect(s.kinds == [.overtype])
        #expect(s.doc.text == "j")
    }

    // MARK: D18, odd clients

    @Test(
        "no document access → no read; after two such keys in a row, no read again until activation (D18, D20)"
    )
    func noAccess() {
        var s = InPlaceSession("hoc")
        s.doc.noAccess = true
        s.type("j")
        #expect(s.doc.text == "hocj")
        // Each key is typed at the caret (N3); only the reads stop.
        #expect(s.doc.calls == [.selectedRange, .insert("j", nil)])
        s.type("←s")
        #expect(
            s.doc.calls == [.selectedRange, .insert("j", nil), .selectedRange, .insert("s", nil)])
        s.type("←s")
        #expect(s.doc.calls.filter { $0 == .selectedRange }.count == 2)
        s.composer.activate()
        s.type("←s")
        #expect(s.doc.calls.filter { $0 == .selectedRange }.count == 3)
    }

    @Test(
        "nil text → no seed, key typed as it is; after two in a row, no read again until activation (D18, D20)"
    )
    func nilText() {
        var s = InPlaceSession("hoc")
        s.doc.noText = true
        s.type("j")
        #expect(s.doc.text == "hocj")
        s.type("←s")
        #expect(s.reads == 2)
        s.type("←s")
        #expect(s.reads == 2)
    }

    @Test("a read that gives text starts the count over — fail, text, fail still reads (D20)")
    func failedReadsStartOver() {
        var s = InPlaceSession("hoc")
        s.doc.noText = true
        s.type("j")  // fails (1)
        s.doc.noText = false
        s.type("⌫←f")  // the read gives text: the count starts over
        #expect(s.doc.text == "hòc")
        s.doc.noText = true
        s.type("←z")  // fails (1 again): "hòcz"
        s.doc.noText = false
        s.type("⌫←z")  // still reads
        #expect(s.doc.text == "hoc")
        #expect(s.reads == 4)
    }

    @Test("text of the wrong length, or not letters, is not seeded (D18)")
    func oddText() {
        var s = InPlaceSession("hoc")
        s.doc.oddText = "ho"
        s.type("j")
        #expect(s.doc.text == "hocj")
        var t = InPlaceSession("hoc")
        t.doc.oddText = "h\u{1F600}"  // a surrogate pair: 3 UTF-16 units, not letters
        t.type("j")
        #expect(t.doc.text == "hocj")
    }

    // MARK: Backspace (D32): the app deletes the last character, no client call

    /// Keys 120 ms apart: settled for D11, inside `backspaceWaitWindow`.
    private static func backspaceSession(_ text: String = "") -> InPlaceSession {
        var s = InPlaceSession(text)
        s.interval = 0.12
        return s
    }

    @Test("hoaf ⌫ → ho: the ⌫ is left to the app with no client call (N3)")
    func backspaceTone() {
        var s = Self.backspaceSession()
        s.type("hoaf")
        let before = s.doc.calls.count
        s.type("⌫")
        #expect(s.doc.text == "ho")
        #expect(s.consumed.last == false)
        #expect(s.kinds.last == .pass)
        #expect(s.doc.calls.count == before)
        s.type(" ")
        #expect(s.doc.text == "ho ")
        #expect(s.overCalls == 0)
    }

    @Test(
        "longer words: ⌫ deletes the last character with its marks, keys after it",
        arguments: [
            ("hoaf⌫ ", "ho "), ("hoaf⌫a ", "hoa "), ("toans⌫ ", "toá "), ("quas⌫ ", "qu "),
            ("vieetj⌫⌫ ", "vi "), ("vieetj⌫s ", "việs "), ("tieengs⌫⌫ ", "tiế "),
            ("thuyr⌫ ", "thu "), ("hoaf⌫⌫⌫ ", " "),
        ])
    func backspaceWords(_ keys: String, _ expected: String) {
        var engineOnly = VietEngine()
        var shown = ""
        for c in keys.unicodeScalars {
            if c == "⌫" {
                engineOnly.backspace()
                if !shown.isEmpty { shown.unicodeScalars.removeLast() }
                continue
            }
            switch engineOnly.handle(c) {
            case .passThrough:
                shown.unicodeScalars.append(c)
            case .replace(let n, let insert):
                shown.unicodeScalars.removeLast(n)
                shown += insert.description
            }
        }
        // The engine's own answer (LynkKeyEngine tests check it against Decisions.md).
        #expect(shown == expected)
        var s = Self.backspaceSession()
        s.type(keys)
        #expect(s.doc.text == expected)
        #expect(s.overCalls == 0)
        #expect(!s.kinds.contains(.mismatch))
    }

    @Test("text after the cursor is kept")
    func backspaceBeforeText() {
        var s = Self.backspaceSession(" xyz")
        s.doc.cursor = 0
        s.type("hoaf⌫ ")
        #expect(s.doc.text == "ho  xyz")
    }

    @Test("a word read by D20, then ⌫: the app deletes, the engine follows")
    func backspaceAfterSeed() {
        var decomposed = Self.backspaceSession("xin cha\u{0300}o")
        decomposed.type("←")
        decomposed.type("s")  // D20 reads "chào" (NFD) → "cháo", rewritten precomposed
        #expect(decomposed.kinds.last == .seed)
        #expect(decomposed.doc.text == "xin cháo")
        decomposed.type("⌫ ")  // "chá" is not a syllable: D4 restores what was shown after ⌫
        #expect(decomposed.doc.text == "xin chá ")
        #expect(decomposed.kinds.contains(.mismatch) == false)

        var s = Self.backspaceSession("hoa")
        s.type("f⌫")  // D20 → "hoà", ⌫ → "ho"
        #expect(s.kinds == [.seed, .pass])
        #expect(s.doc.text == "ho")
    }

    @Test(
        "stale snapshot right after a ⌫ the app deleted: the next key waits until the app has it (N3), same text as on time"
    )
    func backspaceStale() {
        var s = Self.backspaceSession()
        s.type("vieetj")
        #expect(s.doc.text == "việt")
        // The app answers from a snapshot 25 ms old; ⌫ and the next key come 10 ms apart.
        s.doc.lag = 0.025
        s.interval = 0.01
        s.type("⌫s")
        // "s" sees the cursor before the deletion: it asks again until the answer has it
        // (15 ms more of the snapshot), then replaces as on time.
        #expect(s.kinds.suffix(2) == [.pass, .replace])
        #expect(s.waits.last??.applied == true)
        #expect(s.waits.last??.asks == 8)
        #expect(s.doc.text == "viế")
        #expect(s.overCalls == 0)
    }

    /// N3 "Ngoại lệ sau ⌫ chưa áp", the limit runs out: the key goes on as it did without
    /// the wait. Here the text read with the deletion is the engine's word, so the app is
    /// only late (keys in a burst): the key replaces at the followed position.
    @Test(
        "stale snapshot right after a ⌫, older than the wait limit: as without the wait (late answer)"
    )
    func backspaceStaleTimeout() {
        var s = Self.backspaceSession()
        s.type("vieetj")
        s.doc.lag = 1.0
        s.interval = 0.01
        s.type("⌫s")
        #expect(s.kinds.suffix(2) == [.pass, .late])
        #expect(s.waits.last??.applied == false)
        #expect((s.waits.last??.waited ?? 0) >= InPlaceComposer.backspaceWaitLimit)
        #expect(
            (s.waits.last??.waited ?? 1) < InPlaceComposer.backspaceWaitLimit + InPlaceComposer
                .backspaceWaitStep * 1.5)
        #expect(s.doc.text == "viế")
        #expect(s.overCalls == 0)
    }

    @Test(
        "an app on time: no key waits, whatever the pace; a character right after ⌫ asks one selectedRange (N3)"
    )
    func noWaitOnTime() {
        let keys = "Hoc ⌫j tieesng Anh khoong⌫g khos, hoaf⌫ ⌫⌫ "
        for interval in [0.005, 0.03, 0.12, 0.5] {
            var s = Self.backspaceSession()
            s.interval = interval
            s.type(keys)
            #expect(s.waits.allSatisfy { $0 == nil })
            #expect(s.overCalls == 0)
            // A character key right after a ⌫ asks once (to see the ⌫ applied) when it
            // comes within the wait limit, the reads of its path included; later, as any
            // character typed at the caret, not at all ("g" of khoong⌫g).
            let scalars = Array(keys.unicodeScalars)
            for index in 1..<scalars.count where scalars[index - 1] == "⌫" && scalars[index] != "⌫"
            {
                #expect(s.selectionCounts[index] <= 1, "key \(index), \(interval) s")
            }
            let afterDelete = scalars.indices.first {
                $0 > 0 && scalars[$0 - 1] == "⌫" && scalars[$0] == "g"
            }!
            #expect(
                s.selectionCounts[afterDelete]
                    == (interval < InPlaceComposer.backspaceWaitWindow ? 1 : 0))
        }
    }

    // MARK: Asynchronous apps: stale snapshot

    @Test("stale snapshot (keys faster than the app): D20 reads, no damage")
    func staleFast() {
        var s = InPlaceSession()
        s.doc.lag = 0.05
        s.interval = 0.01
        s.type("hoc ⌫j")
        // Keys 10 ms apart: D20 does not wait (D20, "Phạm vi"); the answer goes through
        // the late-answer proof.
        #expect(s.doc.text == "học")
        #expect(s.reads <= 1)
        #expect(s.overCalls == 0)
    }

    @Test("stale text with a fresh selection (Safari): no damage when keys are fast")
    func staleTextFast() {
        // "tôi" was produced by a replacement just before: the text read is still "to"
        // while the cursor is already after "tôi". D20 reads, cannot trust that text and
        // leaves the word as it is.
        var s = InPlaceSession()
        s.doc.lag = 0.05
        s.doc.staleText = true
        s.interval = 0.02
        s.type("tooi ⌫s")
        #expect(s.doc.text == "tôis")
        #expect(s.reads == 1)
        #expect(s.overCalls == 0)
    }

    @Test("same keys once the app has settled: D20 applies")
    func settled() {
        var s = InPlaceSession()
        s.doc.lag = 0.05
        s.doc.staleText = true
        s.interval = 0.1
        s.type("tooi ⌫s")
        #expect(s.doc.text == "tối")
        #expect(s.reads == 1)
    }

    @Test(
        "settle interval: above the 10–20 ms lag of asynchronous apps, below a person going back to a word"
    )
    func settleInterval() {
        #expect(InPlaceComposer.settleInterval >= 0.05)
        #expect(InPlaceComposer.settleInterval <= 0.15)
    }

    // MARK: Mark keys

    @Test("mark keys per typing method")
    func markKeys() {
        for c in "sfrxjzaeowdSFRXJZAEOWD".unicodeScalars {
            #expect(InPlaceComposer.isMarkKey(c, method: .telex))
            #expect(InPlaceComposer.isMarkKey(c, method: .simpleTelex))
            #expect(!InPlaceComposer.isMarkKey(c, method: .vni))
        }
        for c in "bcghklmnpqtuvy1".unicodeScalars {
            #expect(!InPlaceComposer.isMarkKey(c, method: .telex))
        }
        for c in "0123456789".unicodeScalars {
            #expect(InPlaceComposer.isMarkKey(c, method: .vni))
        }
        #expect(!InPlaceComposer.isMarkKey("ă", method: .telex))
    }

    @Test("trailing word: letters, combining marks and digits before the cursor")
    func trailingWord() {
        #expect(InPlaceComposer.trailingWord("xin chào") == Array("chào".unicodeScalars))
        #expect(InPlaceComposer.trailingWord("a, ") == [])
        #expect(
            InPlaceComposer.trailingWord("vie\u{0302}t") == Array("vie\u{0302}t".unicodeScalars))
        #expect(InPlaceComposer.trailingWord("") == [])
    }
}
