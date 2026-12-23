import Foundation
import LynkKeyEngine
import LynkKeyShared
import Testing

@testable import LynkKeyInputMethodCore

/// D11 "Dựng lại khi lệch" and "Từ đã hết hợp lệ" in a burst: the key re-syncs from the app's
/// text when the word before the app's answer ends with every key Lynk Key typed at the caret since
/// the app's previous answer; an answer from an older text does not show them and stands.
@Suite(
    "InPlaceComposer: re-sync in a burst from an answer that shows the keys since the last one (D11)"
)
struct BurstResyncTests {
    /// The regression case `select-all`: ⌘A is a menu shortcut in AppKit apps, so the input
    /// method never sees it, and the engine still holds "đẹp" when the next word starts.
    private static func afterUnseenSelectAll(interval: TimeInterval) -> InPlaceSession {
        var s = InPlaceSession()
        s.interval = interval
        s.type("Hoom nay trowif ddepj")
        s.doc.selectionLength = (s.doc.text as NSString).length
        return s
    }

    @Test(
        "⌘A unseen mid-word, then Chucs muwngf: the first word gets its mark at any pace",
        arguments: [0.01, 0.03, 0.08])
    func selectAllUnseenThenWord(interval: TimeInterval) {
        var s = Self.afterUnseenSelectAll(interval: interval)
        s.type("Chucs muwngf ")
        #expect(s.doc.text == "Chúc mừng ")
        #expect(s.kinds.contains(.resync))
        #expect(s.overCalls == 0)
    }

    @Test(
        "⌘A unseen mid-word, then Banj: the locked word is read and re-synced at any pace",
        arguments: [0.01, 0.03, 0.08])
    func selectAllUnseenThenLockedWord(interval: TimeInterval) {
        var s = Self.afterUnseenSelectAll(interval: interval)
        s.type("Banj ")
        #expect(s.doc.text == "Bạn ")
        #expect(s.overCalls == 0)
    }

    @Test(
        "⌘A unseen right after dd, then ems: the replacement re-syncs at any pace",
        arguments: [0.01, 0.03, 0.08])
    func selectAllUnseenThenValidWord(interval: TimeInterval) {
        var s = InPlaceSession()
        s.interval = interval
        s.type("Hoom nay dd")
        s.doc.selectionLength = (s.doc.text as NSString).length
        // The engine holds "đem": still a valid prefix, so the key replaces and finds the mismatch.
        s.type("ems ")
        #expect(s.doc.text == "ém ")
        #expect(s.kinds.contains(.resync))
        #expect(s.overCalls == 0)
    }

    @Test("an English word typed fast is not read again for the locked-word check")
    func englishWordInBurstAsksNothingMore() {
        var s = InPlaceSession()
        // classifies the field: no early probe (`probeFieldEarly`) answers mid-word
        s.type("Chaof ")
        let reads = s.reads
        s.interval = 0.01
        s.type("windows ")
        #expect(s.doc.text == "Chào windows ")
        #expect(s.reads == reads)
    }

    @Test(
        "an English word typed fast first after activation: the early field probe answers before its last letters, so the locked-word check reads once"
    )
    func englishWordInBurstAfterEarlyProbe() {
        var s = InPlaceSession()
        s.interval = 0.01
        s.type("windows ")
        #expect(s.doc.text == "windows ")
        #expect(s.reads == 1)
        #expect(s.overCalls == 0)
    }

    @Test("in a burst, an answer from before the app's last answer does not re-sync")
    func staleAnswerBeforeLastAnswer() {
        var s = LateSession()
        s.type("Hoom nay trowif ddepj")
        s.interval = 0.01
        s.type("Chuc")
        // The app answers from a text older than its answer at j, which `prove` cannot replay.
        s.type("s", answeredFrom: "Hôm nay trời ")
        #expect(s.kinds.last == .mismatch)
        #expect(s.appText == "Hôm nay trời đẹpChucs")
        #expect(s.overCalls == 0)
    }

    @Test("in a burst after an unseen ⌘A, an answer that lacks the latest key does not re-sync")
    func staleAnswerLackingLatestKey() {
        var s = LateSession()
        s.type("Hoom nay trowif ddepj")
        s.interval = 0.01
        s.appEdit("")
        s.type("Chuc")
        s.type("s", answeredFrom: "Chu")
        #expect(s.kinds.last == .mismatch)
        #expect(s.appText == "Chucs")
        #expect(s.overCalls == 0)
    }
}
