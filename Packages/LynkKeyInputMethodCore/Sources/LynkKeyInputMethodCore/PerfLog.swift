import Foundation
import os

/// Per-key timing for D11 and D42, logged through `DiagnosticLog` in Debug builds only (D8).
///
/// Release builds log nothing per key and emit no signposts: per-key times and apps are
/// typing metadata that anyone running code as the user could switch on with `defaults
/// write` and read with `log show`, without the Input Monitoring permission a keylogger needs.
public struct PerfLog {
    public static let subsystem = Bundle.main.bundleIdentifier ?? "LynkKeyInputMethod"
    static let logger = Logger(subsystem: subsystem, category: "perf")
    #if DEBUG
        public static let signposter = OSSignposter(subsystem: subsystem, category: "perf")
    #else
        public static let signposter = OSSignposter.disabled
    #endif

    /// What the key did. Raw values are parsed by `scripts/perf/perf-report.sh`.
    public enum Kind: String {
        /// The engine left the key unchanged: inserted at the caret (N3), or sent to the app
        /// (⌫, and Return or Tab with nothing to restore).
        case pass
        /// `selectedRange` then `insertText(_:replacementRange:)`.
        case replace
        /// `insertText` at the caret without `selectedRange`.
        case insert
        /// `selectedRange` disagreed with the expected position (D11): engine reset.
        case mismatch
        /// `selectedRange` returned `NSNotFound`: engine reset.
        case unsupported
        /// Shortcut, navigation key or mouse click: engine reset (D4).
        case reset
        /// Underline mode (D13): `setMarkedText` with the word.
        case mark
        /// Underline mode (D13): `insertText` of the marked word, or of a character typed
        /// with no word shown.
        case commit
        /// D20: the word before the cursor was read and seeded, and the key replaced it.
        case seed
        /// D20: a word was seeded but the key does not apply to it ("viet" + j), so it went
        /// in as `pass`.
        case seedPass = "seed_pass"
        /// D20: nothing to seed, or a letter that does not join the word read (D20, "Chữ cái
        /// gõ sát chữ có sẵn"); handled as the first key of a word.
        case seedNone = "seed_none"
        /// N3 "Ngoại lệ gõ đè vùng chọn": the key went to the app, which replaces the
        /// selection.
        case overtype
        /// D20 "Từ hệ thống vừa sửa": the word read already is what the key makes of the
        /// input method's last word; nothing sent, the key consumed.
        case seedKept = "seed_kept"
        /// D11 "Dựng lại khi lệch": after a mismatch the word before the cursor was read and
        /// seeded, and the key replaced it.
        case resync
        /// As `resync`, but the key does not apply to the word read, so it went in as `pass`.
        case resyncPass = "resync_pass"
        /// D11 "App trả lời chậm": the text read proved the answer late; replaced at the
        /// followed position.
        case late
        /// As `late` without a proof, at the first replacement of a word
        /// (`InPlaceComposer.replaceIfLate`).
        case lateGuess = "late_guess"
        /// As `late`, reusing the last proof (`CursorTracker.isStillProvedLate`).
        case lateSame = "late_same"
        /// As `late`, for a burst answer from before every remembered edit
        /// (`CursorTracker.FollowedText.isBeforeHistory`).
        case lateBurst = "late_burst"
        /// ⌘ went up with no key reaching the input method, and the app's answer is a caret
        /// with no selection that the word may still end at: the word is kept
        /// (`InPlaceComposer.unseenShortcut`).
        case shortcutKept = "shortcut_kept"
        /// D11 "Sau phím tắt": the text read placed the caret anchored after a shortcut
        /// elsewhere; replaced at that caret (`CursorTracker.resolveAfterShortcut`).
        case afterShortcut = "after_shortcut"
        /// As `afterShortcut`, where a late ⌘A typed over the start of the word: the whole word
        /// replaced what the app kept of it.
        case restoreStart = "restore_start"
        /// D4 "Ranh giới từ không tới bộ gõ": the text read showed whitespace the input method
        /// never typed after the word it held; that word ended there and the key began the next
        /// one, in one replacement (`InPlaceComposer.endWordAtUnseenBoundary`).
        case unseenWordEnd = "unseen_word_end"
        /// D11 "Bản sao phím bổ trợ": a character held until the app runs a ⌘ shortcut
        /// (`ModifierCopies`); nothing is sent.
        case held
        /// The held characters, typed in one insertion at the caret
        /// (`InPlaceComposer.typeHeld`).
        case heldTyped = "held_typed"
    }

    /// Off unless set, in Debug builds too. Set in the global domain, which a shell can write
    /// and the sandboxed input method reads; read when a client session starts.
    static let defaultsKey = "LynkKeyPerfLog"
    public let enabled: Bool
    #if DEBUG
        /// The process's log when `enabled` (`DiagnosticLog`).
        let diagnostics: DiagnosticLog?
    #endif

    public init() {
        #if DEBUG
            enabled = UserDefaults.standard.bool(forKey: Self.defaultsKey)
            diagnostics = enabled ? DiagnosticLog.shared() : nil
        #else
            enabled = false
        #endif
    }

    @inlinable @inline(__always) public static func now() -> UInt64 {
        clock_gettime_nsec_np(CLOCK_UPTIME_RAW)
    }

    /// `NSEvent.timestamp` (seconds since boot) in ns, or 0 when IMK passed a negative, NaN or
    /// huge value (D18).
    public static func eventNs(_ timestamp: TimeInterval) -> UInt64 {
        guard timestamp.isFinite, timestamp > 0, timestamp < 1e9 else { return 0 }
        return UInt64(timestamp * 1e9)
    }

    #if DEBUG
        /// Captures one key for the log, when on. `make` runs only then, after the capture's
        /// start time is taken; call it after every client call of the key. Returns the `seq` of
        /// the stored record, nil when the log is off or the ring dropped it.
        @discardableResult
        public func capture(_ make: () -> KeyTrace) -> UInt64? {
            guard let diagnostics else { return nil }
            let start = PerfLog.now()
            var trace = make()
            trace.captureStartNs = start
            guard case .stored(let seq) = diagnostics.append(.key(trace), atNs: start) else {
                return nil
            }
            return seq
        }

        /// The last statement of the `handle(_:client:)` call that stored key `keySeq`
        /// (`HandleTailTrace`).
        public func captureHandleTail(keySeq: UInt64) {
            guard let diagnostics else { return }
            let now = PerfLog.now()
            diagnostics.append(.handleTail(HandleTailTrace(keySeq: keySeq, atNs: now)), atNs: now)
        }

        /// Writes every record captured so far and a `drain` line; waits for it. Main thread.
        public func drain(_ trigger: DiagnosticLog.Trigger) {
            diagnostics?.drainNow(trigger)
        }

        /// `drain` on the process's log, if a client session started it.
        public static func drainIfStarted(_ trigger: DiagnosticLog.Trigger) {
            DiagnosticLog.existing?.drainNow(trigger)
        }
    #endif

    #if DEBUG
        /// A modifier change the input method saw (`ModifierTrace`).
        public func captureModifiers(_ make: () -> ModifierTrace) {
            guard let diagnostics else { return }
            var trace = make()
            trace.atNs = PerfLog.now()
            diagnostics.append(.modifiers(trace), atNs: trace.atNs)
        }
    #endif

    /// Non-key events worth counting while testing (client changed, mode changed…).
    public func note(_ event: StaticString, app: String) {
        #if DEBUG
            guard let diagnostics else { return }
            let now = PerfLog.now()
            diagnostics.append(.note(NoteTrace(name: event, app: app, atNs: now)), atNs: now)
        #endif
    }
}
