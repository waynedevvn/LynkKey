import Foundation
import Testing

@testable import LynkKeyInputMethodCore

private func takeAll(_ ring: TraceRing<Int>, limit: Int = 64) -> [TraceRing<Int>.Slot] {
    let buffer = UnsafeMutablePointer<TraceRing<Int>.Slot>.allocate(capacity: limit)
    defer { buffer.deallocate() }
    var out: [TraceRing<Int>.Slot] = []
    while true {
        let n = ring.take(into: buffer, limit: limit)
        if n == 0 { break }
        for i in 0..<n { out.append((buffer + i).move()) }
        ring.didWrite(n)
    }
    return out
}

private func isBalanced(_ c: TraceRing<Int>.Counters) -> Bool {
    c.created == c.written + c.dropped + c.pending
}

@Suite("TraceRing")
struct TraceRingTests {
    @Test("records come out in order, with seq counting from 1")
    func fifoAndSeq() {
        let ring = TraceRing<Int>(capacity: 8)
        for v in 10..<15 { #expect(ring.append(v, atNs: 0) == .stored(seq: UInt64(v - 9))) }
        let slots = takeAll(ring)
        #expect(slots.map(\.element) == [10, 11, 12, 13, 14])
        #expect(slots.map(\.seq) == [1, 2, 3, 4, 5])
    }

    @Test("a full ring drops new records and keeps the old ones; seq shows the gap")
    func dropsWhenFull() {
        let ring = TraceRing<Int>(capacity: 4)
        let results = (0..<6).map { ring.append($0, atNs: 0) }
        #expect(
            results == [
                .stored(seq: 1), .stored(seq: 2), .stored(seq: 3), .stored(seq: 4),
                .dropped(seq: 5), .dropped(seq: 6),
            ])
        #expect(ring.counters().dropped == 2)
        #expect(takeAll(ring).map(\.element) == [0, 1, 2, 3])
        #expect(ring.append(100, atNs: 0) == .stored(seq: 7))
    }

    @Test("batches wrap around the end of the storage")
    func batchesWrap() {
        let ring = TraceRing<Int>(capacity: 4)
        for v in 0..<3 { ring.append(v, atNs: 0) }
        #expect(takeAll(ring, limit: 2).map(\.element) == [0, 1, 2])
        for v in 3..<7 { ring.append(v, atNs: 0) }
        #expect(takeAll(ring, limit: 3).map(\.element) == [3, 4, 5, 6])
        #expect(ring.counters().pending == 0)
    }

    @Test("created is written plus dropped plus pending, also with records taken but not written")
    func countersInvariant() {
        let ring = TraceRing<Int>(capacity: 4)
        for v in 0..<6 { ring.append(v, atNs: 0) }
        let buffer = UnsafeMutablePointer<TraceRing<Int>.Slot>.allocate(capacity: 2)
        defer { buffer.deallocate() }
        let n = ring.take(into: buffer, limit: 2)
        var c = ring.counters()
        #expect(c.created == 6 && c.dropped == 2 && c.written == 0 && c.pending == 4)
        buffer.deinitialize(count: n)
        ring.didWrite(n)
        c = ring.counters()
        #expect(isBalanced(c))
        #expect(c.written == 2 && c.pending == 2)
    }

    @Test("drain check: idle once no record came for the idle time, else half full")
    func shouldDrain() {
        let ring = TraceRing<Int>(capacity: 8)
        #expect(ring.shouldDrain(nowNs: 1_000, idleNs: 100) == .notYet)
        ring.append(1, atNs: 1_000)
        #expect(ring.counters().lastAppendNs == 1_000)
        #expect(ring.shouldDrain(nowNs: 1_050, idleNs: 100) == .notYet)
        #expect(ring.shouldDrain(nowNs: 1_100, idleNs: 100) == .idle)
        for v in 2...4 { ring.append(v, atNs: 2_000) }
        #expect(ring.shouldDrain(nowNs: 2_000, idleNs: 100) == .halfFull)
        #expect(ring.withLockHeld { ring.shouldDrain(nowNs: 2_000, idleNs: 100) } == .busy)
    }

    @Test("a producer that finds the lock held waits, and the wait is counted")
    func contention() {
        let ring = TraceRing<Int>(capacity: 4)
        let waiting = DispatchSemaphore(value: 0)
        let done = DispatchSemaphore(value: 0)
        ring.willWaitForLock = { waiting.signal() }
        ring.withLockHeld {
            Thread.detachNewThread {
                ring.append(1, atNs: 0)
                done.signal()
            }
            waiting.wait()
        }
        done.wait()
        let c = ring.counters()
        #expect(c.lockContended == 1)
        #expect(c.lockWaitMaxNs <= c.lockWaitTotalNs)
        #expect(takeAll(ring).map(\.element) == [1])
    }

    @Test(
        "one producer, one consumer and an observer: every record written once or dropped, in order"
    )
    func producerConsumer() {
        let total = 20_000
        let ring = TraceRing<Int>(capacity: 16)
        let producerDone = Shared(false)
        let appended = Shared<[TraceRing<Int>.AppendResult]>([])
        let taken = Shared<[TraceRing<Int>.Slot]>([])
        let unbalanced = Shared(0)
        runConcurrently([
            {
                var results: [TraceRing<Int>.AppendResult] = []
                results.reserveCapacity(total)
                for v in 0..<total { results.append(ring.append(v, atNs: UInt64(v))) }
                let final = results
                appended.update { $0 = final }
                producerDone.update { $0 = true }
            },
            {
                let buffer = UnsafeMutablePointer<TraceRing<Int>.Slot>.allocate(capacity: 5)
                defer { buffer.deallocate() }
                var out: [TraceRing<Int>.Slot] = []
                while true {
                    let finished = producerDone.value
                    let n = ring.take(into: buffer, limit: 5)
                    for i in 0..<n { out.append((buffer + i).move()) }
                    ring.didWrite(n)
                    if n == 0, finished { break }
                }
                let final = out
                taken.update { $0 = final }
            },
            {
                while !producerDone.value {
                    if !isBalanced(ring.counters()) { unbalanced.update { $0 += 1 } }
                }
            },
        ])
        let c = ring.counters()
        #expect(unbalanced.value == 0)
        #expect(isBalanced(c) && c.pending == 0)
        #expect(c.created == UInt64(total))

        var storedSeqOfValue: [Int: UInt64] = [:]
        var dropped = Set<UInt64>()
        for (value, result) in appended.value.enumerated() {
            switch result {
            case .stored(let seq): storedSeqOfValue[value] = seq
            case .dropped(let seq): dropped.insert(seq)
            }
        }
        let written = taken.value
        #expect(written.count == storedSeqOfValue.count)
        #expect(UInt64(dropped.count) == c.dropped)
        #expect(
            zip(written, written.dropFirst()).allSatisfy {
                $0.seq < $1.seq && $0.element < $1.element
            })
        #expect(written.allSatisfy { storedSeqOfValue[$0.element] == $0.seq })
        let writtenSeqs = Set(written.map(\.seq))
        #expect(writtenSeqs.isDisjoint(with: dropped))
        #expect(writtenSeqs.union(dropped) == Set(1...c.created))
    }

    @Test("under concurrent checks, a full ring keeps its first records and drops the rest")
    func fullUnderConcurrency() {
        let ring = TraceRing<Int>(capacity: 32)
        let producerDone = Shared(false)
        let unbalanced = Shared(0)
        runConcurrently([
            {
                for v in 0..<1_000 { ring.append(v, atNs: UInt64(v)) }
                producerDone.update { $0 = true }
            },
            {
                while !producerDone.value {
                    _ = ring.shouldDrain(nowNs: 0, idleNs: .max)
                    if !isBalanced(ring.counters()) { unbalanced.update { $0 += 1 } }
                }
            },
        ])
        #expect(unbalanced.value == 0)
        let c = ring.counters()
        #expect(c.created == 1_000 && c.dropped == 968 && c.pending == 32)
        let slots = takeAll(ring)
        #expect(slots.map(\.element) == Array(0..<32))
        #expect(slots.map(\.seq) == (1...32).map { UInt64($0) })
    }
}
