import Foundation
import Testing

@testable import LynkKeyInputMethodCore

/// D11 "App trả lời chậm" in a burst (`LatenessBudget.editsInBurst`): an answer from before
/// every edit kept is stale however far behind, and the answer last proved late, with the
/// same text, needs no new proof.
@Suite("In-place mode: an app late by a whole burst of keys")
struct LateBurstTests {
    /// The `edit` sentence of `scripts/selftest/load/run.sh`, typed after "Sas".
    static let keys =
        "ng nay mojot nguoiwf banj guiwr email hoir veef deadline cuar project. Minhf phari vieetjs laji kees hoajch truwocs meeting chieeuf nay. Hoc ⌫j tieesng Anh khoong⌫g khos, chir caanf dduwowjc luyeenj ddeeuf mooix ngayf. Chaofzf banj, xem video treen YouTube huowsng daanx nhes. "
    static let expected =
        "Sáng nay một người bạn gửi email hỏi về deadline của project. Mình phải viết lại kế hoạch trước meeting chiều nay. Học tiếng Anh không khó, chỉ cần được luyện đều mỗi ngày. Chào bạn, xem video trên YouTube hướng dẫn nhé. "

    /// Chrome and VS Code with keys 1 ms apart (`docs/internal/Compatibility.md` 5.2, 5.3):
    /// every answer of the burst is the caret after "Sá", more than
    /// `CursorTracker.FollowedText.editLimit` edits behind by the end.
    @Test(
        "1 ms, the same stale answer near the start of the document past editLimit edits: the text is right"
    )
    func burstPastEditLimit() {
        var s = LateSession()
        s.type("Sas")
        s.interval = 0.001
        s.type(Self.keys, answeredFrom: "Sá")
        #expect(s.appText == Self.expected)
        #expect(s.composer.tracker.followed.editsRecorded > CursorTracker.FollowedText.editLimit)
        #expect(!s.kinds.contains(.mismatch))
        #expect(s.kinds.contains(.lateSame))
        #expect(s.overCalls == 0)
    }

    /// The answer moves between two stale states, so each key is proved anew until the
    /// edits that would prove it are past `editLimit`.
    @Test(
        "1 ms, stale answers that move, past editLimit edits: taken as late unproved, the text is right"
    )
    func movingAnswersPastEditLimit() {
        var s = LateSession()
        s.type("Sas")
        s.interval = 0.001
        var stale = "Sá"
        for route in routes(Self.keys) {
            let asked = s.client.selections
            s.key(route, answeredFrom: stale)
            if s.client.selections != asked { stale = stale == "Sá" ? "Sán" : "Sá" }
        }
        #expect(s.appText == Self.expected)
        #expect(s.kinds.contains(.late))
        #expect(s.kinds.contains(.lateBurst))
        #expect(!s.kinds.contains(.mismatch))
        #expect(s.overCalls == 0)
    }

    @Test("the same stale answer and text again in a burst: late without a new proof")
    func sameAnswerNotProvedAgain() {
        var s = LateSession("Chiều nay trời đẹp, ")
        s.type("m")
        let reads = s.client.reads
        s.interval = 0.001
        s.type("ojot nguoiwf banj ", answeredFrom: "Chiều nay trời đẹp, m")
        #expect(s.appText == "Chiều nay trời đẹp, một người bạn ")
        #expect(s.client.reads - reads == 5)
        #expect(s.kinds.filter { $0 == .late }.count == 1)
        #expect(s.kinds.filter { $0 == .lateSame }.count == 4)
        #expect(s.overCalls == 0)
    }

    @Test("the stale answer moves in a burst: proved again")
    func movedAnswerProvedAgain() {
        var s = LateSession("Chiều nay trời đẹp, ")
        s.type("m")
        let reads = s.client.reads
        s.interval = 0.001
        s.type("ojot nguoi", answeredFrom: "Chiều nay trời đẹp, m")
        s.type("wf banj ", answeredFrom: "Chiều nay trời đẹp, một")
        #expect(s.appText == "Chiều nay trời đẹp, một người bạn ")
        #expect(s.client.reads - reads == 5)
        #expect(s.kinds.filter { $0 == .late }.count == 2)
        #expect(s.kinds.filter { $0 == .lateSame }.count == 3)
        #expect(s.overCalls == 0)
    }

    /// A client holding only the word before the caret answers the same short position with
    /// other text at a later word (`HeldTextComposerTests`): the text read tells.
    @Test("the same stale answer with other text in a burst: proved again")
    func sameAnswerOtherTextProvedAgain() {
        var s = LateSession()
        s.type("Sas")
        s.interval = 0.001
        s.type("ng nay moj", answeredFrom: "Sá")
        #expect(s.last.kind == .late)
        s.type("o", answeredFrom: "Sá")
        #expect(s.last.kind == .lateSame)
        s.type("t nguoiw", answeredFrom: "Sa")
        #expect(s.last.kind == .late)
        #expect(s.last.attempt?.proofRebuilt != -1)
        s.type("f ", answeredFrom: "Sa")
        #expect(s.appText == "Sáng nay một người ")
        #expect(s.overCalls == 0)
    }

    /// The edits kept reach the answer, yet its text does not fit them: the app's text
    /// contradicts what the input method sent (a client that ignores the replacement range,
    /// D43), not a lack of history. The answer stands, as after a pause.
    @Test(
        "in a burst, an answer the full history contradicts: inside a word, a mismatch as before",
        arguments: [0.01, 0.1])
    func contradictedInsideWord(_ interval: TimeInterval) {
        var s = LateSession()
        s.type("nguoiw")
        s.interval = interval
        s.type("f", answeredFrom: "a ")
        #expect(s.last.kind == .mismatch)
        #expect(s.appText == "ngươif")
        #expect(s.overCalls == 0)
    }

    @Test(
        "in a burst, an answer the full history contradicts: at a word start, replaced at the answer as before"
    )
    func contradictedAtWordStart() {
        var s = HeldTextComposerTests.Session()
        s.type("ban banj", answers: [0: (0, ""), 7: (2, "xa")])
        #expect(s.last.kind == .replace)
        #expect(s.sent == "ạn 0,2")
        #expect(s.overCalls == 0)
    }
}
