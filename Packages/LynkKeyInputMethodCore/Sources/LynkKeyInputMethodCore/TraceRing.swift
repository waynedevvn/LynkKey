#if DEBUG
    import os

    /// Fixed-capacity FIFO from the main thread, which handles keys, to the diagnostics worker.
    ///
    /// A full ring drops the new record and counts it, never overwriting an older one, so the
    /// start of a run stays whole and `seq` shows the gap. `Synchronization.Atomic` needs macOS
    /// 15 (D1), hence the lock; the producer counts every wait for it (`Counters`).
    final class TraceRing<Element>: @unchecked Sendable {
        struct Counters: Equatable {
            /// Records the producer made, dropped ones included.
            var created: UInt64 = 0
            /// Records the consumer finished with (`didWrite`).
            var written: UInt64 = 0
            var dropped: UInt64 = 0
            /// In the ring, or taken out and not yet written: `created == written + dropped + pending`.
            var pending: UInt64 = 0
            var lockContended: UInt64 = 0
            var lockWaitTotalNs: UInt64 = 0
            var lockWaitMaxNs: UInt64 = 0
            /// The producer's `atNs` of the last record stored; 0 before the first.
            var lastAppendNs: UInt64 = 0
        }

        enum AppendResult: Equatable {
            case stored(seq: UInt64)
            /// The ring was full; `seq` was used up all the same, so the gap shows.
            case dropped(seq: UInt64)
        }

        /// What `shouldDrain` found.
        enum Readiness: Equatable {
            /// The producer held the lock: nothing was checked.
            case busy
            case notYet
            /// No record came for `idleNs`.
            case idle
            /// Records came within `idleNs` and the ring is half full.
            case halfFull
        }

        /// A stored record with its place in the order of records created and the time its copy
        /// into the ring ended.
        struct Slot {
            var seq: UInt64
            var storedAtNs: UInt64
            var element: Element
        }

        let capacity: Int
        private let slots: UnsafeMutablePointer<Slot>
        private let lock: UnsafeMutablePointer<os_unfair_lock>

        // Guarded by `lock`.
        private var readIndex = 0
        private var count = 0
        private var taken = 0
        private var counts = Counters()

        /// Called by the producer after a failed try-lock, before it blocks (tests).
        var willWaitForLock: (@Sendable () -> Void)?

        init(capacity: Int) {
            precondition(capacity > 0)
            self.capacity = capacity
            slots = .allocate(capacity: capacity)
            lock = .allocate(capacity: 1)
            lock.initialize(to: os_unfair_lock())
        }

        deinit {
            for i in 0..<count { (slots + (readIndex + i) % capacity).deinitialize(count: 1) }
            slots.deallocate()
            lock.deinitialize(count: 1)
            lock.deallocate()
        }

        /// Producer: copies `element` in. `now` is when the producer started the capture, for
        /// the idle check of `shouldDrain`.
        @discardableResult
        func append(_ element: Element, atNs now: UInt64) -> AppendResult {
            acquireAsProducer()
            defer { os_unfair_lock_unlock(lock) }
            counts.created &+= 1
            let seq = counts.created
            guard count < capacity else {
                counts.dropped &+= 1
                return .dropped(seq: seq)
            }
            let slot = slots + (readIndex + count) % capacity
            slot.initialize(to: Slot(seq: seq, storedAtNs: 0, element: element))
            slot.pointee.storedAtNs = PerfLog.now()
            count += 1
            counts.lastAppendNs = now
            return .stored(seq: seq)
        }

        private func acquireAsProducer() {
            if os_unfair_lock_trylock(lock) { return }
            willWaitForLock?()
            let start = PerfLog.now()
            os_unfair_lock_lock(lock)
            let waited = PerfLog.now() &- start
            counts.lockContended &+= 1
            counts.lockWaitTotalNs &+= waited
            counts.lockWaitMaxNs = max(counts.lockWaitMaxNs, waited)
        }

        /// Consumer: moves up to `limit` of the oldest records into `buffer` (uninitialized
        /// memory); the caller deinitializes them and reports them with `didWrite`.
        func take(into buffer: UnsafeMutablePointer<Slot>, limit: Int) -> Int {
            os_unfair_lock_lock(lock)
            defer { os_unfair_lock_unlock(lock) }
            let n = min(count, limit)
            let firstRun = min(n, capacity - readIndex)
            buffer.moveInitialize(from: slots + readIndex, count: firstRun)
            if n > firstRun { (buffer + firstRun).moveInitialize(from: slots, count: n - firstRun) }
            readIndex = (readIndex + n) % capacity
            count -= n
            taken += n
            return n
        }

        func didWrite(_ n: Int) {
            os_unfair_lock_lock(lock)
            defer { os_unfair_lock_unlock(lock) }
            taken -= n
            counts.written &+= UInt64(n)
        }

        func counters() -> Counters {
            os_unfair_lock_lock(lock)
            defer { os_unfair_lock_unlock(lock) }
            var snapshot = counts
            snapshot.pending = UInt64(count + taken)
            return snapshot
        }

        /// Whether the worker should drain now, with a try-lock: the worker never blocks the
        /// producer for a check.
        func shouldDrain(nowNs: UInt64, idleNs: UInt64) -> Readiness {
            guard os_unfair_lock_trylock(lock) else { return .busy }
            defer { os_unfair_lock_unlock(lock) }
            guard count > 0 else { return .notYet }
            if nowNs &- counts.lastAppendNs >= idleNs { return .idle }
            return count * 2 >= capacity ? .halfFull : .notYet
        }

        /// Runs `body` holding the lock (tests: a producer that has to wait).
        func withLockHeld<T>(_ body: () -> T) -> T {
            os_unfair_lock_lock(lock)
            defer { os_unfair_lock_unlock(lock) }
            return body()
        }
    }
    extension TraceRing.Slot: Sendable where Element: Sendable {}
#endif
