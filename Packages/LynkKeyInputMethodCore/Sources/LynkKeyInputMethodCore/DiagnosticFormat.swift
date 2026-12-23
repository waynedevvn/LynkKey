#if DEBUG
    import Foundation

    /// The lines of the Debug perf log, made from captured records on the diagnostics worker.
    /// Each field is ` name=value`, with numbers and fixed words only (D8); `-1` or `-` when
    /// unknown. `scripts/perf/perf-report.sh` and `scripts/selftest/typing/run.sh` read them.
    public enum DiagnosticFormat {
        /// Category `perf`: `key kind=…`.
        public static func keyLine(_ t: KeyTrace) -> String {
            let c = t.calls
            var line =
                "key kind=\(t.kind.rawValue) t_ns=\(t.startNs) ev_ns=\(t.eventNs) handle_ns=\(t.handleEndNs &- t.startNs)"
                + " sel_ns=\(c.selectedRangeNs) ins_ns=\(c.insertNs) read_ns=\(c.readNs) app=\(t.app)"
            line += inPlaceFields(t.inPlace, calls: c)
            line +=
                " seq=\(t.seq) handle_end_ns=\(t.handleEndNs) capture_start_ns=\(t.captureStartNs)"
                + " capture_end_ns=\(t.captureEndNs)"
                + " calls=\(callsField(c)) calls_overflow=\(c.overflow) slept_ns=\(c.sleptNs)"
            return line
        }

        /// Category `diag`: `replace kind=…`, for a key that tried an in-place replacement (D11).
        public static func replaceLine(_ t: KeyTrace) -> String? {
            guard let a = t.inPlace?.attempt else { return nil }
            return "replace kind=\(t.kind.rawValue) del=\(a.deleteCount) sel=\(range(a.selection))"
                + " expected=\(a.predictedCaret ?? -1) known=\(a.followedCaret ?? -1)"
                + " rep=\(a.replacement.map(range) ?? "-") ins_len=\(a.insertedLength)"
                + " held=\(a.inHeldText ? 1 : 0) read=\(a.proofRead) tail=\(a.proofTail) edits=\(a.proofEdits)"
                + " burst=\(a.proofBurst) rebuilt=\(a.proofRebuilt) word_at_answer=\(a.proofWordAtAnswer)"
                + " app=\(t.app) seq=\(t.seq)"
                + " kept=\(a.keptEdits) dropped_edits=\(a.droppedEdits.map { $0 ? "1" : "0" } ?? "-1")"
                + " oldest=\(a.oldestEditLocation ?? -1) reject=\(a.proofRejected?.rawValue ?? "-")"
                + " replayed=\(a.proofReplayed ?? -1) form=\(a.proofForm?.rawValue ?? "-")"
                + " read_len=\(a.proofRead) read_tail_is_last=\(a.readTailIsLast)"
        }

        /// Category `perf`: `event name=…`.
        public static func noteLine(_ n: NoteTrace) -> String {
            "event name=\(n.name) app=\(n.app) seq=\(n.seq) t_ns=\(n.atNs)"
        }

        /// Category `perf`: `modifiers …`.
        public static func modifiersLine(_ m: ModifierTrace) -> String {
            "modifiers key=\(m.keyCode) cmd=\(m.command ? 1 : 0) shift=\(m.shift ? 1 : 0)"
                + " cmd_held=\(m.commandHeld ? 1 : 0) since_kbd_ns=\(m.sinceKeyboardChangeNs)"
                + " flags=0x\(String(m.flagsRaw, radix: 16)) held=0x\(String(m.heldRaw, radix: 16)) copy=\(m.copy ? 1 : 0) unseen=\(m.unseen ? 1 : 0)"
                + " app=\(m.app) seq=\(m.seq) ev_ns=\(m.eventNs) t_ns=\(m.atNs)"
        }

        /// Category `perf`: `handle_tail …`, which `perf-report.sh` counts apart from keys.
        public static func handleTailLine(_ h: HandleTailTrace) -> String {
            "handle_tail key_seq=\(h.keySeq) seq=\(h.seq) handle_last_stmt_ns=\(h.atNs) stored_ns=\(h.storedAtNs)"
        }

        /// What one drain did: the ring when it started, the records it wrote, and the ring's
        /// counters, read in one locked snapshot, after it.
        public struct DrainSummary: Sendable {
            public var trigger: DiagnosticLog.Trigger
            /// Drains in the process so far, this one included.
            public var index: UInt64
            /// `PerfLog.now()` as the drain began.
            public var atNs: UInt64
            public var ranOnMainThread: Bool
            public var pendingAtStart: UInt64
            /// The `atNs` of the last record stored before the drain began; 0 if none.
            public var lastAppendNs: UInt64
            /// `seq` of the first and last record written by this drain; nil if none.
            public var firstSeq: UInt64?
            public var lastSeq: UInt64?
            public var created: UInt64
            public var written: UInt64
            public var dropped: UInt64
            public var pending: UInt64
            public var lockContended: UInt64
            /// Producer waits for the lock since the previous drain line.
            public var contendedSincePrevious: UInt64
            public var lockWaitTotalNs: UInt64
            public var lockWaitMaxNs: UInt64
            public var drainNs: UInt64
            /// Records written by this drain.
            public var batch: Int
        }

        /// Category `perf`: `drain trigger=…`.
        public static func summaryLine(_ s: DrainSummary) -> String {
            "drain trigger=\(s.trigger.rawValue) drain_index=\(s.index) at_ns=\(s.atNs) thread=\(s.ranOnMainThread ? "main" : "worker")"
                + " pending_at_start=\(s.pendingAtStart) last_append_ns=\(s.lastAppendNs)"
                + " first_seq=\(s.firstSeq.map { "\($0)" } ?? "-1") last_seq=\(s.lastSeq.map { "\($0)" } ?? "-1")"
                + " created=\(s.created) written=\(s.written) dropped=\(s.dropped) pending=\(s.pending)"
                + " lock_contended=\(s.lockContended) contended_delta=\(s.contendedSincePrevious)"
                + " lock_wait_ns_total=\(s.lockWaitTotalNs) lock_wait_ns_max=\(s.lockWaitMaxNs)"
                + " drain_ns=\(s.drainNs) batch=\(s.batch)"
        }

        private static func inPlaceFields(_ p: KeyTrace.InPlace?, calls: ClientCallTimeline)
            -> String
        {
            var fields = typedReadFields(p?.typedRead)
            fields += " diff=\(p?.seedDiffers.map { $0 ? "1" : "0" } ?? "-")"
            // handle_ns includes bksp_wait_ns: the time without the wait is their difference.
            if let wait = p?.backspaceWait {
                fields +=
                    " bksp=\(wait.applied ? "applied" : "timeout") bksp_asks=\(wait.asks) bksp_wait_ns=\(calls.waitNs)"
            }
            fields += p?.held.logFields ?? ""
            fields += " mid_replace=\(p?.answeredMidReplacement == true ? 1 : 0)"
            if let p {
                fields += InPlaceComposer.Outcome.fieldLogFields(
                    probe: p.fieldProbe, classification: p.fieldClassification,
                    restoreSkipped: p.restoreSkipped)
            }
            return fields + " probe_ns=\(calls.probeNs)"
        }

        private static func typedReadFields(_ read: KeyTrace.TypedRead?) -> String {
            guard let read else { return " typed_read=none" }
            var fields = " typed_read=\(read.trigger.rawValue) seeded=\(read.seeded ? 1 : 0)"
            guard let c = read.check else { return fields }
            fields +=
                " typed_read_sel=\(range(c.selection)) typed_read_known=\(c.followedCaret ?? -1)"
                + " typed_read_since=\(c.editsSinceOnTimeAnswer ?? -1) typed_read_burst=\(c.editsInBurst)"
                + " typed_read_inburst=\(c.keyInBurst ? 1 : 0) typed_read_after_bksp=\(c.afterBackspace ? 1 : 0)"
            if let proof = c.proof {
                fields +=
                    " typed_read_limit=\(proof.limit) typed_read_limit_b=\(proof.cacheLimit)"
                    + " typed_read_lag=\(proof.edits ?? -1) typed_read_form=\(proof.form?.rawValue ?? "-")"
                    + " typed_read_proved=\(proof.proved ? 1 : 0) typed_read_reject=\(proof.rejected?.rawValue ?? "-")"
            } else {
                fields +=
                    " typed_read_limit=-1 typed_read_limit_b=-1 typed_read_lag=-1 typed_read_form=-"
                    + " typed_read_proved=- typed_read_reject=-"
            }
            return fields
                + " typed_read_stale=\(c.staleInBurst ? 1 : 0) typed_read_len=\(c.readUnits)"
                + " typed_read_as_typed=\(c.unitsAsTyped)"
        }

        /// `name:start:end` per call in order, `-` when none.
        private static func callsField(_ c: ClientCallTimeline) -> String {
            guard c.count > 0 else { return "-" }
            return (0..<c.count).map { i in
                let e = c[i]
                return "\(callName(e.call)):\(e.startNs):\(e.endNs)"
            }.joined(separator: ",")
        }

        private static func callName(_ call: ClientCallTimeline.Call) -> String {
            switch call {
            case .selectedRange: "sel"
            case .probe: "probe"
            case .read: "read"
            case .insertText: "ins"
            case .setMarkedText: "mark"
            }
        }

        private static func range(_ r: NSRange) -> String {
            r.location == NSNotFound ? "notfound" : "\(r.location),\(r.length)"
        }
    }
#endif
