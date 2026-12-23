#if DEBUG
    import Foundation

    /// Everything the Debug perf log says about one key, captured on the key path and formatted
    /// later on the diagnostics worker (`DiagnosticLog`, `DiagnosticFormat`). D8: numbers, fixed
    /// words and the client's bundle ID, never text.
    ///
    /// Values only: no text is built while the key is handled. `app` is the one reference, a
    /// copy of the activation's bundle ID string (a retain, no allocation).
    public struct KeyTrace {
        /// The ring's count of records created, dropped ones included (`TraceRing.Slot`); set
        /// when the worker takes the record out.
        public internal(set) var seq: UInt64 = 0
        public var kind: PerfLog.Kind
        public var app: String
        /// `PerfLog.now()` at the start of `handle` (log field `t_ns`).
        public var startNs: UInt64
        /// `NSEvent.timestamp` in ns (`PerfLog.eventNs`), on a clock not checked against `now()`:
        /// logged raw, never subtracted from another time here.
        public var eventNs: UInt64
        /// After every decision and client call of the key, before the capture.
        public var handleEndNs: UInt64
        /// Around the copy of this record into the ring: from `PerfLog.capture`, and from the
        /// ring's slot (`TraceRing.Slot.storedAtNs`).
        public internal(set) var captureStartNs: UInt64 = 0
        public internal(set) var captureEndNs: UInt64 = 0
        public var calls: ClientCallTimeline
        /// nil in underline mode and for a click.
        public var inPlace: InPlace?

        public init(
            kind: PerfLog.Kind, app: String, startNs: UInt64, eventNs: UInt64, handleEndNs: UInt64,
            calls: ClientCallTimeline, inPlace: InPlace?
        ) {
            self.kind = kind
            self.app = app
            self.startNs = startNs
            self.eventNs = eventNs
            self.handleEndNs = handleEndNs
            self.calls = calls
            self.inPlace = inPlace
        }

        /// `InPlaceComposer.Outcome` without its references.
        public struct InPlace {
            var attempt: InPlaceComposer.Attempt?
            var typedRead: TypedRead?
            var seedDiffers: Bool?
            var backspaceWait: InPlaceComposer.BackspaceWait?
            var held: InPlaceComposer.HeldCheck
            var answeredMidReplacement: Bool
            var fieldProbe: FieldReplacement.Evidence?
            var fieldClassification: FieldReplacement.Classification
            var restoreSkipped: Bool

            public init(_ outcome: InPlaceComposer.Outcome) {
                attempt = outcome.attempt
                typedRead = outcome.typedWordRead.map {
                    TypedRead($0, check: outcome.typedWordReadProof)
                }
                seedDiffers = outcome.seedDiffers
                backspaceWait = outcome.backspaceWait
                held = outcome.held
                answeredMidReplacement = outcome.answeredMidReplacement
                fieldProbe = outcome.fieldProbe
                fieldClassification = outcome.fieldClassification
                restoreSkipped = outcome.restoreSkipped
            }
        }

        /// A D20 read (`InPlaceComposer.TypedWordRead`, `TypedWordReadProof`).
        struct TypedRead {
            var trigger: InPlaceComposer.TypedWordRead.Trigger
            var seeded: Bool
            var check: Check?

            init(
                _ read: InPlaceComposer.TypedWordRead,
                check proof: InPlaceComposer.TypedWordReadProof?
            ) {
                trigger = read.trigger
                seeded = read.seeded
                check = proof.map(Check.init)
            }

            struct Check {
                var selection: NSRange
                var followedCaret: Int?
                var editsSinceOnTimeAnswer: Int?
                var editsInBurst: Int
                var keyInBurst: Bool
                var afterBackspace: Bool
                var proof: Proof?
                var staleInBurst: Bool
                var readUnits: Int
                var unitsAsTyped: Int

                init(_ p: InPlaceComposer.TypedWordReadProof) {
                    selection = p.selection
                    followedCaret = p.followedCaret
                    editsSinceOnTimeAnswer = p.editsSinceOnTimeAnswer
                    editsInBurst = p.editsInBurst
                    keyInBurst = p.keyInBurst
                    afterBackspace = p.afterBackspace
                    proof = p.proof.map(Proof.init)
                    staleInBurst = p.staleInBurst
                    readUnits = p.readUnits
                    unitsAsTyped = p.unitsAsTyped
                }
            }

            /// `CursorTracker.LateProof` without the rebuilt text.
            struct Proof {
                var limit: Int
                var cacheLimit: Int
                var edits: Int?
                var form: CursorTracker.LateProof.Form?
                var proved: Bool
                var rejected: CursorTracker.LateProof.Rejection?

                init(_ proof: CursorTracker.LateProof) {
                    limit = proof.limit
                    cacheLimit = proof.cacheLimit
                    edits = proof.edits
                    form = proof.form
                    proved = proof.text != nil
                    rejected = proof.rejected
                }
            }
        }
    }

    /// A non-key event of the Debug perf log (`PerfLog.note`).
    public struct NoteTrace {
        /// As `KeyTrace.seq`.
        public internal(set) var seq: UInt64 = 0
        public var name: StaticString
        public var app: String
        public var atNs: UInt64

        public init(name: StaticString, app: String, atNs: UInt64) {
            self.name = name
            self.app = app
            self.atNs = atNs
        }
    }

    /// The last statement of the `handle(_:client:)` call that stored key record `keySeq`
    /// (`PerfLog.captureHandleTail`).
    ///
    /// `atNs` is taken before this record is copied into the ring, before the Swift and
    /// Objective-C return and before IMK answers the app; the copy ends at the slot's
    /// `storedAtNs`, and the unlock and the return after it are not measured.
    public struct HandleTailTrace {
        /// As `KeyTrace.seq`.
        public internal(set) var seq: UInt64 = 0
        public var keySeq: UInt64
        public var atNs: UInt64
        /// `TraceRing.Slot.storedAtNs`, set when the worker takes the record out.
        public internal(set) var storedAtNs: UInt64 = 0

        public init(keySeq: UInt64, atNs: UInt64) {
            self.keySeq = keySeq
            self.atNs = atNs
        }
    }

    /// A modifier change (`flagsChanged`) the input method saw, with the keyboard's own state, to
    /// tell a modifier event the app sends again from the one the keyboard sent
    /// (`docs/internal/research/ChromeShortcutOrder.md` section 1.3).
    public struct ModifierTrace {
        /// As `KeyTrace.seq`.
        public internal(set) var seq: UInt64 = 0
        public var keyCode: UInt16
        /// ⌘ and ⇧ in the event's flags.
        public var command: Bool
        public var shift: Bool
        /// ⌘ held on the keyboard as the input method handles the event (HID system state).
        public var commandHeld: Bool
        /// Time since the keyboard last changed a modifier (HID system state); -1 if unknown.
        public var sinceKeyboardChangeNs: Int64
        /// The event's raw modifier flags, with the bits that tell the left key from the right one,
        /// and the keyboard's (HID system state).
        public var flagsRaw: UInt64
        public var heldRaw: UInt64
        /// `ModifierCopies` took the change for a copy the client sent again.
        public var copy: Bool
        /// `UnseenShortcut` took the change for a shortcut the app ran.
        public var unseen: Bool
        public var app: String
        public var eventNs: UInt64
        public var atNs: UInt64

        public init(
            keyCode: UInt16, command: Bool, shift: Bool, commandHeld: Bool,
            sinceKeyboardChangeNs: Int64,
            flagsRaw: UInt64, heldRaw: UInt64, copy: Bool, unseen: Bool, app: String,
            eventNs: UInt64, atNs: UInt64
        ) {
            self.keyCode = keyCode
            self.command = command
            self.shift = shift
            self.commandHeld = commandHeld
            self.sinceKeyboardChangeNs = sinceKeyboardChangeNs
            self.flagsRaw = flagsRaw
            self.heldRaw = heldRaw
            self.copy = copy
            self.unseen = unseen
            self.app = app
            self.eventNs = eventNs
            self.atNs = atNs
        }
    }

    /// What goes through the diagnostics ring, in the order it happened.
    public enum DiagnosticRecord {
        case key(KeyTrace)
        case note(NoteTrace)
        case modifiers(ModifierTrace)
        case handleTail(HandleTailTrace)
    }
#endif
