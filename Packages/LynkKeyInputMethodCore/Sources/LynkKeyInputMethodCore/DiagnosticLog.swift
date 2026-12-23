#if DEBUG
    import Foundation
    import notify
    import os

    /// The Debug perf log's path off the key path (D8: Debug only, on with `LynkKeyPerfLog`).
    ///
    /// The main thread copies each key and note into `TraceRing`; a serial utility queue
    /// formats them and calls `os_log`. The producer never signals the worker: a timer drains
    /// once keys pause or the ring is half full, so a burst of keys does not meet it on the lock.
    public final class DiagnosticLog: @unchecked Sendable {
        public enum Trigger: String, Sendable {
            /// Timer: no record came for `idleNs`.
            case idle
            /// Timer: records keep coming and the ring is half full.
            case halfFull = "half_full"
            case deactivate
            case quit
            /// The Darwin notification `drainNotificationName`, posted by measurement scripts.
            case request
        }

        public struct Line: Equatable, Sendable {
            public enum Category: String, Sendable { case perf, diag }
            public var category: Category
            public var text: String
        }

        static let capacity = 4096
        static let batchCapacity = 256
        static let tickNs: UInt64 = 50_000_000
        static let idleNs: UInt64 = 200_000_000

        /// `notifyutil -p <bundle ID>.diagnosticDrain` drains the log of that input method.
        public static var drainNotificationName: String { PerfLog.subsystem + ".diagnosticDrain" }

        let ring: TraceRing<DiagnosticRecord>
        private let queue = DispatchQueue(label: "LynkKeyInputMethod.diagnostics", qos: .utility)
        private let sink: @Sendable (Line) -> Void
        private var timer: DispatchSourceTimer?
        private var notifyToken: Int32 = NOTIFY_TOKEN_INVALID

        // Used only on `queue`.
        private let batch: UnsafeMutablePointer<TraceRing<DiagnosticRecord>.Slot>
        private let batchCapacity: Int
        private var drains: UInt64 = 0
        private var contendedAtLastDrain: UInt64 = 0

        init(
            capacity: Int = DiagnosticLog.capacity,
            batchCapacity: Int = DiagnosticLog.batchCapacity,
            sink: @escaping @Sendable (Line) -> Void
        ) {
            ring = TraceRing(capacity: capacity)
            self.batchCapacity = batchCapacity
            batch = .allocate(capacity: batchCapacity)
            self.sink = sink
        }

        deinit {
            timer?.cancel()
            if notifyToken != NOTIFY_TOKEN_INVALID { notify_cancel(notifyToken) }
            batch.deallocate()
        }

        // MARK: - Process-wide instance

        private static let instance = OSAllocatedUnfairLock<DiagnosticLog?>(initialState: nil)

        /// The process's log, started on first use. Call only when `LynkKeyPerfLog` is on.
        static func shared() -> DiagnosticLog {
            instance.withLock { log in
                if let log { return log }
                let started = DiagnosticLog(sink: osLogSink)
                started.start()
                log = started
                return started
            }
        }

        /// The process's log if a client session already started it.
        static var existing: DiagnosticLog? { instance.withLock { $0 } }

        private static let diagLogger = Logger(subsystem: PerfLog.subsystem, category: "diag")

        private static let osLogSink: @Sendable (Line) -> Void = { line in
            switch line.category {
            case .perf: PerfLog.logger.notice("\(line.text, privacy: .public)")
            case .diag: diagLogger.notice("\(line.text, privacy: .public)")
            }
        }

        private func start() {
            let timer = DispatchSource.makeTimerSource(queue: queue)
            timer.schedule(
                deadline: .now() + .nanoseconds(Int(Self.tickNs)),
                repeating: .nanoseconds(Int(Self.tickNs)))
            timer.setEventHandler { [unowned self] in timerFired(nowNs: PerfLog.now()) }
            timer.resume()
            self.timer = timer
            notify_register_dispatch(Self.drainNotificationName, &notifyToken, .main) {
                [unowned self] _ in
                drainNow(.request)
            }
        }

        // MARK: - Producer (main thread)

        /// Copies a record into the ring; nothing is formatted here.
        @discardableResult
        func append(_ record: DiagnosticRecord, atNs now: UInt64)
            -> TraceRing<DiagnosticRecord>.AppendResult
        {
            ring.append(record, atNs: now)
        }

        /// Empties the ring on the worker queue and waits for it.
        public func drainNow(_ trigger: Trigger) {
            queue.sync { drain(trigger) }
        }

        // MARK: - Worker

        /// The timer's check, on `queue`.
        private func timerFired(nowNs: UInt64) {
            switch ring.shouldDrain(nowNs: nowNs, idleNs: Self.idleNs) {
            case .idle: drain(.idle)
            case .halfFull: drain(.halfFull)
            case .busy, .notYet: break
            }
        }

        /// Runs the timer's check on the worker queue now, as if the timer fired at `nowNs` (tests).
        func fireTimer(nowNs: UInt64) {
            queue.sync { timerFired(nowNs: nowNs) }
        }

        private func drain(_ trigger: Trigger) {
            let atNs = PerfLog.now()
            let atStart = ring.counters()
            var written = 0
            var firstSeq: UInt64?
            var lastSeq: UInt64?
            while true {
                let n = ring.take(into: batch, limit: batchCapacity)
                if n == 0 { break }
                if firstSeq == nil { firstSeq = batch.pointee.seq }
                lastSeq = (batch + n - 1).pointee.seq
                for i in 0..<n { emit((batch + i).move()) }
                ring.didWrite(n)
                written += n
            }
            let drainNs = PerfLog.now() &- atNs
            let after = ring.counters()
            drains += 1
            let summary = DiagnosticFormat.DrainSummary(
                trigger: trigger, index: drains, atNs: atNs, ranOnMainThread: Thread.isMainThread,
                pendingAtStart: atStart.pending, lastAppendNs: atStart.lastAppendNs,
                firstSeq: firstSeq, lastSeq: lastSeq,
                created: after.created, written: after.written, dropped: after.dropped,
                pending: after.pending,
                lockContended: after.lockContended,
                contendedSincePrevious: after.lockContended &- contendedAtLastDrain,
                lockWaitTotalNs: after.lockWaitTotalNs, lockWaitMaxNs: after.lockWaitMaxNs,
                drainNs: drainNs, batch: written)
            contendedAtLastDrain = after.lockContended
            sink(Line(category: .perf, text: DiagnosticFormat.summaryLine(summary)))
        }

        private func emit(_ slot: TraceRing<DiagnosticRecord>.Slot) {
            switch slot.element {
            case .key(var trace):
                trace.seq = slot.seq
                trace.captureEndNs = slot.storedAtNs
                sink(Line(category: .perf, text: DiagnosticFormat.keyLine(trace)))
                if let replace = DiagnosticFormat.replaceLine(trace) {
                    sink(Line(category: .diag, text: replace))
                }
            case .note(var note):
                note.seq = slot.seq
                sink(Line(category: .perf, text: DiagnosticFormat.noteLine(note)))
            case .modifiers(var change):
                change.seq = slot.seq
                sink(Line(category: .perf, text: DiagnosticFormat.modifiersLine(change)))
            case .handleTail(var tail):
                tail.seq = slot.seq
                tail.storedAtNs = slot.storedAtNs
                sink(Line(category: .perf, text: DiagnosticFormat.handleTailLine(tail)))
            }
        }
    }
#endif
