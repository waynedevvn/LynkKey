import Foundation
import Testing
import os

@testable import LynkKeyInputMethodCore

/// Lines a `DiagnosticLog` wrote, in order.
private final class LineSink: Sendable {
    private let lock = OSAllocatedUnfairLock<[DiagnosticLog.Line]>(initialState: [])
    var lines: [DiagnosticLog.Line] { lock.withLock { $0 } }
    var texts: [String] { lines.map(\.text) }
    var write: @Sendable (DiagnosticLog.Line) -> Void {
        { line in self.lock.withLock { $0.append(line) } }
    }
}

private func number(_ name: String, in line: String) -> UInt64? {
    field(name, in: line).flatMap { UInt64($0) }
}

@Suite("DiagnosticLog")
struct DiagnosticLogTests {
    @Test(
        "drainNow writes keys, notes and handle tails in order, then a summary with nothing pending"
    )
    func drainInOrder() {
        let sink = LineSink()
        let log = DiagnosticLog(capacity: 16, batchCapacity: 3, sink: sink.write)
        log.append(.key(trace(.pass, startNs: 1_000)), atNs: 1_000)
        log.append(.handleTail(HandleTailTrace(keySeq: 1, atNs: 1_600)), atNs: 1_600)
        log.append(
            .note(NoteTrace(name: "activate", app: "com.example.app", atNs: 1_700)), atNs: 1_700)
        log.append(.key(trace(.insert, startNs: 2_000)), atNs: 2_000)
        log.drainNow(.request)

        let texts = sink.texts
        #expect(texts.count == 5)
        #expect(texts[0].hasPrefix("key kind=pass "))
        #expect(
            texts[1].hasPrefix("handle_tail key_seq=1 seq=2 handle_last_stmt_ns=1600 stored_ns="))
        #expect(texts[2].hasPrefix("event name=activate "))
        #expect(texts[3].hasPrefix("key kind=insert "))
        #expect(texts.prefix(4).map { field("seq", in: $0) } == ["1", "2", "3", "4"])
        #expect(!texts[1].contains(" key kind="))
        let summary = texts[4]
        #expect(summary.hasPrefix("drain trigger=request drain_index=1 "))
        #expect(field("pending_at_start", in: summary) == "4")
        #expect(field("last_append_ns", in: summary) == "2000")
        #expect(field("first_seq", in: summary) == "1")
        #expect(field("last_seq", in: summary) == "4")
        #expect(field("created", in: summary) == "4")
        #expect(field("written", in: summary) == "4")
        #expect(field("dropped", in: summary) == "0")
        #expect(field("pending", in: summary) == "0")
        #expect(field("batch", in: summary) == "4")
        #expect(field("contended_delta", in: summary) == "0")
        #expect(field("thread", in: summary) == (Thread.isMainThread ? "main" : "worker"))
        #expect(number("at_ns", in: summary) != nil)
        #expect(
            field("prev_return_ns", in: summary) == nil
                && field("last_return_ns", in: summary) == nil)
    }

    @Test("records dropped by a full ring are counted in the summary")
    func dropsCounted() {
        let sink = LineSink()
        let log = DiagnosticLog(capacity: 2, batchCapacity: 2, sink: sink.write)
        for i in 0..<5 { log.append(.key(trace(.pass, startNs: UInt64(i))), atNs: UInt64(i)) }
        log.drainNow(.deactivate)
        let summary = sink.texts.last ?? ""
        #expect(field("created", in: summary) == "5")
        #expect(field("written", in: summary) == "2")
        #expect(field("dropped", in: summary) == "3")
        #expect(field("pending", in: summary) == "0")
    }

    @Test("back-to-back drains: the second writes nothing, and the index counts both")
    func backToBack() {
        let sink = LineSink()
        let log = DiagnosticLog(capacity: 4, sink: sink.write)
        log.append(.key(trace(.pass, startNs: 1)), atNs: 1)
        log.drainNow(.quit)
        log.drainNow(.quit)
        let texts = sink.texts
        #expect(texts.count == 3)
        #expect(field("drain_index", in: texts[2]) == "2")
        #expect(field("batch", in: texts[2]) == "0")
        #expect(field("first_seq", in: texts[2]) == "-1" && field("last_seq", in: texts[2]) == "-1")
        #expect(field("written", in: texts[2]) == "1")
    }

    @Test("the timer drains as idle once the producer pauses, as half full while it does not")
    func timerTriggers() {
        let sink = LineSink()
        let log = DiagnosticLog(capacity: 4, sink: sink.write)
        log.fireTimer(nowNs: 10)
        #expect(sink.texts.isEmpty)
        log.append(.key(trace(.pass, startNs: 100)), atNs: 100)
        log.fireTimer(nowNs: 100 + DiagnosticLog.idleNs)
        log.append(.key(trace(.pass, startNs: 200)), atNs: 200)
        log.append(.key(trace(.pass, startNs: 201)), atNs: 201)
        log.fireTimer(nowNs: 201)
        let summaries = sink.texts.filter { $0.hasPrefix("drain ") }
        #expect(summaries.map { field("trigger", in: $0) } == ["idle", "half_full"])
    }

    @Test("keys and handle tails written while drains and timer checks race: each once, in order")
    func concurrentDrains() {
        let total = 6_000
        let sink = LineSink()
        let log = DiagnosticLog(capacity: 32, batchCapacity: 8, sink: sink.write)
        let producerDone = Shared(false)
        let appendedDropped = Shared<Set<UInt64>>([])
        let tailsOfStoredKeys = Shared<[UInt64: UInt64]>([:])
        runConcurrently([
            {
                var dropped = Set<UInt64>()
                var tails: [UInt64: UInt64] = [:]
                for i in 0..<total {
                    switch log.append(.key(trace(.pass, startNs: UInt64(i))), atNs: UInt64(i)) {
                    case .dropped(let seq): dropped.insert(seq)
                    case .stored(let keySeq):
                        switch log.append(
                            .handleTail(HandleTailTrace(keySeq: keySeq, atNs: UInt64(i))),
                            atNs: UInt64(i))
                        {
                        case .stored(let seq): tails[seq] = keySeq
                        case .dropped(let seq): dropped.insert(seq)
                        }
                    }
                }
                let (finalDropped, finalTails) = (dropped, tails)
                appendedDropped.update { $0 = finalDropped }
                tailsOfStoredKeys.update { $0 = finalTails }
                producerDone.update { $0 = true }
            },
            { while !producerDone.value { log.drainNow(.request) } },
            { while !producerDone.value { log.fireTimer(nowNs: .max) } },
        ])
        log.drainNow(.request)

        let texts = sink.texts
        let records = texts.filter { $0.hasPrefix("key kind=") || $0.hasPrefix("handle_tail ") }
        let seqs = records.compactMap { number("seq", in: $0) }
        #expect(seqs.count == records.count)
        #expect(zip(seqs, seqs.dropFirst()).allSatisfy { $0 < $1 })
        let summaries = texts.filter { $0.hasPrefix("drain ") }
        #expect(
            summaries.allSatisfy { line in
                let (c, w, d, p) = (
                    number("created", in: line), number("written", in: line),
                    number("dropped", in: line), number("pending", in: line)
                )
                return c != nil && c == (w ?? 0) + (d ?? 0) + (p ?? 0)
            })
        #expect(
            summaries.map { number("drain_index", in: $0) }
                == (1...summaries.count).map { UInt64($0) })
        let last = summaries.last ?? ""
        #expect(field("pending", in: last) == "0")
        let created = number("created", in: last) ?? 0
        let dropped = appendedDropped.value
        #expect(number("dropped", in: last) == UInt64(dropped.count))
        #expect(number("written", in: last) == UInt64(seqs.count))
        #expect(Set(seqs).isDisjoint(with: dropped))
        #expect(Set(seqs).union(dropped) == Set(1...created))
        // Each handle tail names a key that was stored, and is written after it.
        let tails = tailsOfStoredKeys.value
        let keySeqs = Set(
            records.filter { $0.hasPrefix("key kind=") }.compactMap { number("seq", in: $0) })
        #expect(
            records.filter { $0.hasPrefix("handle_tail ") }.allSatisfy { line in
                guard let seq = number("seq", in: line), let keySeq = number("key_seq", in: line)
                else { return false }
                return tails[seq] == keySeq && keySeqs.contains(keySeq) && keySeq < seq
            })
    }
}
