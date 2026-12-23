import Foundation
import Testing

@testable import LynkKeyInputMethodCore

@Suite("DiagnosticFormat")
struct DiagnosticFormatTests {
    @Test("key line: the fields the scripts read, the times, and the calls")
    func keyLine() {
        var calls = ClientCallTimeline()
        calls.record(.selectedRange, startNs: 1_100, endNs: 1_150)
        calls.record(.insertText, startNs: 1_200, endNs: 1_260)
        var t = KeyTrace(
            kind: .replace, app: "com.example.app", startNs: 1_000, eventNs: 900,
            handleEndNs: 1_300,
            calls: calls, inPlace: nil)
        t.seq = 42
        t.captureStartNs = 1_310
        t.captureEndNs = 1_330
        let line = DiagnosticFormat.keyLine(t)
        #expect(
            line.hasPrefix(
                "key kind=replace t_ns=1000 ev_ns=900 handle_ns=300 sel_ns=50 ins_ns=60 read_ns=-1 app=com.example.app "
            ))
        #expect(field("typed_read", in: line) == "none")
        #expect(field("probe_ns", in: line) == "-1")
        #expect(field("seq", in: line) == "42")
        #expect(field("handle_end_ns", in: line) == "1300")
        #expect(field("capture_start_ns", in: line) == "1310")
        #expect(field("capture_end_ns", in: line) == "1330")
        #expect(field("prev_return_ns", in: line) == nil)
        #expect(field("calls", in: line) == "sel:1100:1150,ins:1200:1260")
        #expect(field("calls_overflow", in: line) == "0")
        #expect(field("slept_ns", in: line) == "0")
    }

    @Test("replace line: positions and proof fields, no extra client answer")
    func replaceLine() {
        var attempt = InPlaceComposer.Attempt(
            deleteCount: 1, selection: NSRange(location: 11, length: 0),
            predictedCaret: 12, followedCaret: 12, insertedLength: 2)
        attempt.replacement = NSRange(location: 11, length: 1)
        attempt.keptEdits = 256
        attempt.droppedEdits = true
        attempt.oldestEditLocation = 3
        attempt.proofRejected = .typed
        attempt.proofReplayed = 5
        attempt.proofForm = .cache
        attempt.proofRead = 11
        attempt.readTailIsLast = 0
        var outcome = InPlaceComposer.Outcome(consumed: true, kind: .replace)
        outcome.attempt = attempt
        var t = trace(.replace, startNs: 0, inPlace: KeyTrace.InPlace(outcome))
        t.seq = 9
        let line = DiagnosticFormat.replaceLine(t) ?? ""
        #expect(
            line.hasPrefix(
                "replace kind=replace del=1 sel=11,0 expected=12 known=12 rep=11,1 ins_len=2 "))
        #expect(field("after", in: line) == nil)
        #expect(field("after_expected", in: line) == nil)
        #expect(field("seq", in: line) == "9")
        #expect(field("kept", in: line) == "256")
        #expect(field("dropped_edits", in: line) == "1")
        #expect(field("oldest", in: line) == "3")
        #expect(field("reject", in: line) == "typed")
        #expect(field("replayed", in: line) == "5")
        #expect(field("form", in: line) == "b")
        #expect(field("read_len", in: line) == "11")
        #expect(field("read_tail_is_last", in: line) == "0")
        #expect(field("app", in: line) == "com.example.app")
    }

    @Test("no replace line for a key that tried no replacement")
    func noReplaceLine() {
        #expect(DiagnosticFormat.replaceLine(trace(.pass, startNs: 0)) == nil)
        let inPlace = KeyTrace.InPlace(InPlaceComposer.Outcome(consumed: true, kind: .insert))
        #expect(DiagnosticFormat.replaceLine(trace(.insert, startNs: 0, inPlace: inPlace)) == nil)
    }

    @Test("note and handle tail lines")
    func otherLines() {
        var n = NoteTrace(name: "deactivate", app: "com.example.app", atNs: 55)
        n.seq = 3
        #expect(
            DiagnosticFormat.noteLine(n)
                == "event name=deactivate app=com.example.app seq=3 t_ns=55")
        var h = HandleTailTrace(keySeq: 4, atNs: 70)
        h.seq = 5
        h.storedAtNs = 72
        #expect(
            DiagnosticFormat.handleTailLine(h)
                == "handle_tail key_seq=4 seq=5 handle_last_stmt_ns=70 stored_ns=72")
        var m = ModifierTrace(
            keyCode: 55, command: true, shift: false, commandHeld: false,
            sinceKeyboardChangeNs: 250,
            flagsRaw: 0x100108, heldRaw: 0x100, copy: false, unseen: true, app: "com.example.app",
            eventNs: 90, atNs: 95)
        m.seq = 6
        #expect(
            DiagnosticFormat.modifiersLine(m)
                == "modifiers key=55 cmd=1 shift=0 cmd_held=0 since_kbd_ns=250"
                + " flags=0x100108 held=0x100 copy=0 unseen=1 app=com.example.app seq=6 ev_ns=90 t_ns=95"
        )
    }
}
