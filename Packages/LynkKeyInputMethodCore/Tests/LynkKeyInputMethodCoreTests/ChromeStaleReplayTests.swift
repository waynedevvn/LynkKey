import Foundation
import LynkKeyEngine
import LynkKeyShared
import Testing

@testable import LynkKeyInputMethodCore

/// The wrong Chrome run at 1 ms (`docs/internal/research/ChromeStaleAnswerPastEditLimit.md`),
/// replayed key by key through the production composer.
///
/// What the fake client takes from the Debug log: which `selectedRange` location Chrome
/// answered at each key (1 at key 3, 3 at keys 13–78, 11 from key 79, the caret at key 146),
/// that Chrome applied every replacement range where it was given (the text read back has
/// "mét"), and that a replacement before the caret left the caret at the end of the text
/// ("danx": n and x went after "da"). What it cannot take from the log: the text Chrome gave
/// before 11, which the log does not hold; each `Before11` case is one candidate.
struct ChromeReplay {
    enum Before11: String, CaseIterable, CustomTestStringConvertible {
        /// The text when the caret was first at 11 (after "mo").
        case mo = "Sáng nay mo"
        /// After "j": "mọ".
        case moNang = "Sáng nay mọ"
        /// After the second "o": "mộ".
        case moHoiNang = "Sáng nay mộ"
        /// "mọ" and "mộ" in turn, one per key that asks.
        case alternating = "mọ/mộ"
        /// Chromium's cache form (`CursorTracker.LateProof.Form.cache`): an older text, its caret
        /// one unit before the answer, with the latest text typed at the caret written after it.
        /// The older texts are those the answers 1, 3 and 11 sit one unit after: "", "Sá" and
        /// "Sáng nay m". The same form applies at keys 3–78 in this case only.
        case cache = "Sáng nay m + latest typed"
        var testDescription: String { rawValue }
    }

    var engine = VietEngine(options: LynkKeySettings.defaults.engineOptions)
    var composer = InPlaceComposer()
    let client = ScriptedClient()
    private(set) var text: [UInt16] = []
    private(set) var caret = 0
    private(set) var now: TimeInterval = 1
    private(set) var kinds: [PerfLog.Kind] = []
    private(set) var outcomes: [InPlaceComposer.Outcome] = []
    private(set) var askingKeys: [Int] = []
    let before11: Before11
    private var asksAt11 = 0
    /// The latest text the input method inserted at the caret (`insertText` without a range).
    private(set) var latestAtCaret: [UInt16] = []

    init(_ before11: Before11) { self.before11 = before11 }

    var appText: String { String(decoding: text, as: UTF16.self) }

    /// Types keys `1...last` of the `edit` sentence.
    mutating func type(through last: Int) {
        let keys = routes(ChromeStaleReplayTests.keys)
        while kinds.count < last { key(keys[kinds.count]) }
    }

    private mutating func key(_ route: KeyRoute) {
        let number = kinds.count + 1
        if number > 1 {
            now += ChromeStaleReplayTests.loggedLongGaps.contains(number) ? 0.0105 : 0.001
        }
        let answer = staleAnswer(at: number)
        client.answer = (answer.count, String(decoding: answer, as: UTF16.self))
        let (asked, inserts) = (client.selections, client.inserts.count)
        let outcome = composer.handle(route, time: now, engine: &engine, client: client)
        if client.selections != asked {
            askingKeys.append(number)
            if answer.count == 11, before11 == .alternating { asksAt11 += 1 }
        }
        kinds.append(outcome.kind)
        outcomes.append(outcome)
        for insert in client.inserts[inserts...] {
            apply(insert.text, at: insert.range)
            if insert.range.location == NSNotFound { latestAtCaret = Array(insert.text.utf16) }
        }
        if !outcome.consumed { applyLeftToApp(route) }
    }

    /// The text Chrome answered from at key `number`, its location being its length.
    private func staleAnswer(at number: Int) -> [UInt16] {
        switch number {
        case 1, 146: return Array(text[..<caret])
        case _ where before11 == .cache:
            let older = number <= 12 ? "" : number <= 78 ? "Sá" : "Sáng nay m"
            return Array(older.utf16) + latestAtCaret.suffix(1)
        case 2...12: return Array("S".utf16)
        case 13...78: return Array("Sán".utf16)
        default:
            switch before11 {
            case .alternating:
                return Array((asksAt11.isMultiple(of: 2) ? "Sáng nay mọ" : "Sáng nay mộ").utf16)
            default: return Array(before11.rawValue.utf16)
            }
        }
    }

    /// Chrome applies a replacement range where it is given; the caret keeps its place in
    /// the text after it.
    private mutating func apply(_ inserted: String, at range: NSRange) {
        let units = Array(inserted.utf16)
        let target = range.location == NSNotFound ? NSRange(location: caret, length: 0) : range
        guard target.location >= 0, target.location + target.length <= text.count else {
            Issue.record("replacement \(target) outside the text of \(text.count) units")
            return
        }
        text.replaceSubrange(target.location..<(target.location + target.length), with: units)
        if target.location + target.length <= caret { caret += units.count - target.length }
    }

    private mutating func applyLeftToApp(_ route: KeyRoute) {
        switch route {
        case .backspace where caret > 0:
            text.remove(at: caret - 1)
            caret -= 1
        case .character(let c):
            apply(String(Character(c)), at: NSRange(location: NSNotFound, length: 0))
        default:
            break
        }
    }
}

@Suite("The wrong Chrome run at 1 ms, replayed from its Debug log")
struct ChromeStaleReplayTests {
    /// `scripts/selftest/load/run.sh --text edit --print keys`.
    static let keys =
        "Sasng nay mojot nguoiwf banj guiwr email hoir veef deadline cuar project. Minhf phari vieetjs laji kees hoajch truwocs meeting chieeuf nay. Hoc ⌫j tieesng Anh khoong⌫g khos, chir caanf dduwowjc luyeenj ddeeuf mooix ngayf. Chaofzf banj, xem video treen YouTube huowsng daanx nhes. "
    /// The text read back from Chrome after the run.
    static let loggedText =
        "Sáng nay mét người bạn gửi email hỏi về deadline của project. Mình phải viết lại kế hoạch trước meeting chiều nay. Học tiếng Anh không khó, chỉ cần được luyện đều mỗi ngày. Chào bạn, xem video trên YouTube hướng danx nhe. "
    /// Keys that came more than 10 ms after the previous one in the log (all under 11 ms).
    static let loggedLongGaps: Set<Int> = [66, 139, 275]
    /// Every key of the log that is not `pass`, by key number.
    nonisolated(unsafe) static let loggedKinds: [Int: PerfLog.Kind] = [
        1: .seedNone, 3: .late, 13: .late, 14: .lateSame, 22: .late, 23: .lateSame, 28: .late,
        33: .late,
        34: .lateSame, 45: .lateSame, 49: .late, 50: .lateSame, 64: .late, 79: .late, 84: .late,
        90: .late,
        92: .late, 93: .lateSame, 97: .late, 102: .late, 103: .lateSame, 108: .late, 115: .late,
        116: .lateSame, 117: .lateSame, 118: .lateSame, 122: .late, 127: .late, 132: .late,
        134: .late,
        146: .seed, 151: .late, 152: .lateSame, 163: .late, 172: .lateSame, 178: .late, 182: .late,
        184: .late, 187: .late, 189: .late, 190: .lateSame, 191: .lateSame, 192: .lateSame,
        199: .late,
        201: .late, 204: .late, 206: .late, 208: .late, 212: .late, 214: .late, 220: .late,
        227: .late,
        228: .lateSame, 229: .lateSame, 234: .late, 250: .late, 264: .late, 265: .lateSame,
        266: .lateSame, 271: .replace, 273: .mismatch, 278: .replace,
    ]
    /// Keys whose own `selectedRange` the log timed (`sel_ns`).
    static let loggedAskingKeys = Set(loggedKinds.keys).union([167])
    static let lastKey = 280

    static func loggedKind(_ number: Int) -> PerfLog.Kind { loggedKinds[number] ?? .pass }

    /// Keys where the replay and the log disagree, as "key: replay/log".
    static func kindDifferences(_ replay: ChromeReplay, through last: Int) -> [String] {
        (1...last).compactMap { n in
            replay.kinds[n - 1] == loggedKind(n)
                ? nil : "\(n): \(replay.kinds[n - 1].rawValue)/\(loggedKind(n).rawValue)"
        }
    }

    @Test(
        "every key of the log: only the cache form gives the logged kinds and text",
        arguments: ChromeReplay.Before11.allCases)
    func wholeRun(_ before11: ChromeReplay.Before11) {
        var replay = ChromeReplay(before11)
        replay.type(through: Self.lastKey)
        let differences = Self.kindDifferences(replay, through: Self.lastKey)
        let matchesLog = differences.isEmpty && replay.appText == Self.loggedText
        #expect(
            matchesLog == (before11 == .cache),
            "kinds differ at \(differences.count) keys: \(differences.prefix(12)); text as logged: \(replay.appText == Self.loggedText)"
        )
    }

    @Test(
        "the keys that ask Chrome are those the log timed",
        arguments: ChromeReplay.Before11.allCases)
    func askingKeys(_ before11: ChromeReplay.Before11) {
        var replay = ChromeReplay(before11)
        replay.type(through: Self.lastKey)
        let asked = Set(replay.askingKeys)
        #expect(asked.subtracting(Self.loggedAskingKeys).sorted() == [], "asked, not in the log")
        #expect(Self.loggedAskingKeys.subtracting(asked).sorted() == [], "in the log, not asked")
    }

    /// The tracker right before key 271, as the log's numbers describe it: the caret
    /// followed at 214, 256 edits kept (`edits=256`, `burst=256`).
    @Test(
        "before key 271: the oldest edit kept is the t at 11, so 11 is not before the history",
        arguments: ChromeReplay.Before11.allCases)
    func historyBeforeKey271(_ before11: ChromeReplay.Before11) {
        var replay = ChromeReplay(before11)
        replay.type(through: 270)
        let tracker = replay.composer.tracker
        let followed = tracker.followed
        #expect(followed.caret == 214)
        #expect(followed.edits.count == CursorTracker.FollowedText.editLimit)
        #expect(followed.droppedEdits)
        #expect(tracker.lateness.editsInBurst == CursorTracker.FollowedText.editLimit)
        let oldest = followed.edits.first
        #expect(oldest?.location == 11)
        #expect(oldest.map { String(decoding: $0.inserted, as: UTF16.self) } == "t")
        #expect(followed.edits.map(\.location).min() == 11)
        #expect(!followed.isBeforeHistory(11))
        #expect(followed.isBeforeHistory(10))
    }

    /// `prove` at key 271 for each text Chrome may have given before 11, from the tracker the
    /// replay left after key 270. The log has `rebuilt=-1` at key 271, so a text the proof
    /// accepts ("Sáng nay mộ", 256 edits back) is not the one Chrome gave.
    @Test(
        "key 271: which text before 11 the proof turns down",
        arguments: [
            ("Sáng nay mo", false), ("Sáng nay mọ", false), ("Sáng nay mộ", true),
            ("Sáng nay ma", false),
        ])
    func proofAtKey271(_ read: String, provable: Bool) {
        var replay = ChromeReplay(.moNang)
        replay.type(through: 270)
        let tracker = replay.composer.tracker
        let units = Array(read.utf16)
        let word = Array("da".unicodeScalars)
        let proof = tracker.prove(
            units, at: NSRange(location: 11, length: 0), inWord: true,
            accept: { InPlaceComposer.word(in: $0) == word })
        let reason =
            "rejected=\(proof.rejected?.rawValue ?? "-") edits=\(proof.edits.map(String.init) ?? "-") limit=\(proof.limit)"
        #expect((proof.text != nil) == provable, "\(read.debugDescription): \(reason)")
    }

    /// In the cache form, the answer read at key 271 ("Sáng nay m" and the "a" typed at key
    /// 270) is not the one last proved late, and the edit its proof needs, the "o" typed at
    /// 10 (key 12), is no longer kept; at key 264 it still was.
    @Test(
        "cache form: key 264 proves the answer, key 271 can neither reuse that proof nor prove it")
    func cacheFormAtKeys264And271() {
        var replay = ChromeReplay(.cache)
        replay.type(through: 263)
        let kept264 = replay.composer.tracker.followed.edits
        #expect(kept264.contains { $0.cursor == 10 && $0.atCaret })
        replay.type(through: 270)
        let tracker = replay.composer.tracker
        let read271 = Array("Sáng nay ma".utf16)
        #expect(tracker.provedLateAnswer?.selection == NSRange(location: 11, length: 0))
        #expect(tracker.provedLateAnswer?.read != read271)
        #expect(!tracker.isStillProvedLate(NSRange(location: 11, length: 0), read: read271))
        #expect(!tracker.followed.edits.contains { $0.cursor == 10 })
        let word = Array("da".unicodeScalars)
        let proof = tracker.prove(
            read271, at: NSRange(location: 11, length: 0), inWord: true,
            accept: { InPlaceComposer.word(in: $0) == word })
        #expect(proof.text == nil)
        // Form (a) at the t (cursor 11) is the only candidate left, and the text read does
        // not end with what was typed there; form (b) needs the edit at cursor 10.
        #expect(proof.rejected == .typed, "rejected=\(proof.rejected?.rawValue ?? "-")")
    }

    /// Edit k is the one key k recorded (the log's `edits` is the number of keys before), so
    /// after key 263 the edits kept are those of keys 8–263, and after key 270 of keys 15–270.
    @Test(
        "cache form: the proof at key 264 replays back to an edit of keys 12–14, dropped by key 271"
    )
    func cacheFormProofAtKey264() {
        var replay = ChromeReplay(.cache)
        replay.type(through: 263)
        let read = Array("Sáng nay m".utf16) + replay.latestAtCaret.suffix(1)
        let proof = replay.composer.tracker.prove(
            read, at: NSRange(location: 11, length: 0), inWord: true,
            accept: { _ in true })
        let firstKeyReplayed = proof.edits.map { 263 - $0 + 1 }
        #expect(proof.text != nil)
        #expect(
            firstKeyReplayed.map { (12...14).contains($0) } == true,
            "form=\(proof.form?.rawValue ?? "-") edits=\(proof.edits.map(String.init) ?? "-") first key=\(firstKeyReplayed.map(String.init) ?? "-")"
        )
    }

    /// Keys 271, 273 and 278 as logged, in whichever replay reaches key 271 as the log does.
    /// Only the cache form reaches key 271 as logged; the alternating text gets the three
    /// keys right after keys that differ.
    @Test(
        "keys 271, 273 and 278: what was sent and what the text became",
        arguments: ChromeReplay.Before11.allCases)
    func threeWrongKeys(_ before11: ChromeReplay.Before11) {
        var replay = ChromeReplay(before11)
        replay.type(through: 270)
        let reachedAsLogged = Self.kindDifferences(replay, through: 270).isEmpty
        replay.type(through: Self.lastKey)
        let k271 = replay.outcomes[270]
        let k273 = replay.outcomes[272]
        let k278 = replay.outcomes[277]
        #expect(reachedAsLogged == (before11 == .cache), "keys 1–270 as logged: \(reachedAsLogged)")
        guard before11 == .cache || before11 == .alternating else { return }
        #expect(k271.kind == .replace)
        #expect(k271.attempt?.replacement == NSRange(location: 10, length: 1))
        #expect(k273.kind == .mismatch)
        #expect(k278.kind == .replace)
        #expect(k278.attempt?.replacement == NSRange(location: 10, length: 1))
        #expect(replay.appText == Self.loggedText)
    }
}
