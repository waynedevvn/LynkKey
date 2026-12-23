import Foundation
import LynkKeyEngine

/// What handling a key reports: the perf log and the tests read it.
extension InPlaceComposer {
    /// What the key's answer showed about held text (`CursorTracker.Coordinates.heldText`),
    /// and where the client's positions count from after the key (Debug perf log, tests).
    public struct HeldCheck: Equatable {
        enum Answer: String {
            /// The answer is where the tracker follows the caret.
            case now
            /// A state of the held text after one of the latest edits (`HeldMatch.form`).
            case before = "a"
            case cache = "b"
            /// The word being typed with other units of a word before it: followed from there.
            case anchor
            /// None of these.
            case none
        }
        enum Switch: String { case held, doc }
        var answer: Answer?
        /// Edits the answer lacked.
        var lacking: Int?
        var switched: Switch?
        var inHeldText = false
        /// The followed caret when in held text.
        var length: Int?

        /// Perf log fields, each with a leading space (numbers and fixed words, D8).
        public var logFields: String {
            " held=\(inHeldText ? 1 : 0) held_len=\(length ?? -1) held_match=\(answer?.rawValue ?? "-")"
                + " held_lag=\(lacking ?? -1) held_switch=\(switched?.rawValue ?? "-")"
        }
    }

    /// Positions of the last replacement attempt of a key (Debug diagnostics).
    public struct Attempt: Equatable {
        public internal(set) var deleteCount: Int
        public internal(set) var selection: NSRange
        public internal(set) var predictedCaret: Int?
        public internal(set) var followedCaret: Int?
        /// The positions are those of held text (`CursorTracker.Coordinates.heldText`).
        public internal(set) var inHeldText = false
        public internal(set) var insertedLength: Int
        /// The `replacementRange` sent, or nil when nothing was sent.
        public internal(set) var replacement: NSRange?
        /// The late-answer proof, numbers only (D8): units read before the answer, sizes of
        /// the tracker's typed text and edits, edits in burst, length `rebuild` gave, and
        /// whether the text read ends with the engine's word (1/0). -1: not reached.
        public internal(set) var proofRead = -1
        public internal(set) var proofTail = -1
        public internal(set) var proofEdits = -1
        public internal(set) var proofBurst = -1
        public internal(set) var proofRebuilt = -1
        public internal(set) var proofWordAtAnswer = -1
        /// The tracker's edit history when the answer was judged: edits kept, whether older
        /// ones were dropped (`FollowedText.editLimit`), lowest location they touch. -1 or nil:
        /// not recorded.
        public internal(set) var keptEdits = -1
        public internal(set) var droppedEdits: Bool?
        public internal(set) var oldestEditLocation: Int?
        /// What `prove` found (`CursorTracker.LateProof`); nil when it did not run.
        var proofRejected: CursorTracker.LateProof.Rejection?
        var proofReplayed: Int?
        var proofForm: CursorTracker.LateProof.Form?
        /// The last unit read is the last unit this composer typed before the followed caret
        /// (1/0); -1: no read, or nothing typed to compare with.
        public internal(set) var readTailIsLast = -1

        #if DEBUG
            mutating func noteHistory(_ followed: CursorTracker.FollowedText) {
                keptEdits = followed.edits.count
                droppedEdits = followed.droppedEdits
                oldestEditLocation = followed.edits.lazy.map(\.location).min()
            }

            mutating func noteProof(_ proof: CursorTracker.LateProof) {
                proofRejected = proof.rejected
                proofReplayed = proof.edits
                proofForm = proof.form
            }

            mutating func noteReadTail(_ read: [UInt16], typed: [UInt16]) {
                guard let last = read.last, let typedLast = typed.last else { return }
                readTailIsLast = last == typedLast ? 1 : 0
            }
        #endif
    }

    public struct Outcome: Equatable {
        /// Whether `handle` returns true (key consumed).
        public internal(set) var consumed = false
        public internal(set) var kind = PerfLog.Kind.pass
        public internal(set) var attempt: Attempt?
        /// Set when this key waited for the ⌫ before it (Debug perf log, tests).
        public internal(set) var backspaceWait: BackspaceWait?
        public internal(set) var held = HeldCheck()
        /// The app answered with the range of a replacement it was still applying
        /// (`CursorTracker.caretBeforeReplacing`; Debug perf log, tests).
        public internal(set) var answeredMidReplacement = false
        /// The probe after this key's replacement (`FieldReplacement`); nil: no probe.
        var fieldProbe: FieldReplacement.Evidence?
        /// The field's classification after this key.
        var fieldClassification = FieldReplacement.Classification.unclassified
        /// Return or Tab left a word unrestored in a field that selects then types (D4).
        public internal(set) var restoreSkipped = false

        /// Perf log fields, each with a leading space (fixed words only, D8).
        public var fieldLogFields: String {
            Self.fieldLogFields(
                probe: fieldProbe, classification: fieldClassification,
                restoreSkipped: restoreSkipped)
        }

        static func fieldLogFields(
            probe: FieldReplacement.Evidence?, classification: FieldReplacement.Classification,
            restoreSkipped: Bool
        ) -> String {
            let field =
                classification == .unclassified
                ? FieldReplacement.Classification.unknown : classification
            return " probe=\(probe?.rawValue ?? "-") field=\(field.rawValue)"
                + (restoreSkipped ? " restore_skipped=1" : "")
        }
        #if DEBUG
            /// Set when this key made a D20 read (Debug perf log).
            public internal(set) var typedWordRead: TypedWordRead?
            /// How that read's answer was checked against the followed caret (`answerForRead`).
            public internal(set) var typedWordReadProof: TypedWordReadProof?
            /// While a word seeded by a D20 read is being typed: whether the word shown differs
            /// from what an engine that never read the text would show. nil: no seeded word, or
            /// the key ended it.
            public internal(set) var seedDiffers: Bool?
        #endif
    }

    #if DEBUG
        /// What a D20 read did (Debug perf log only).
        public struct TypedWordRead: Equatable {
            /// What triggered the read (D20, "Chữ cái gõ sát chữ có sẵn" for a letter).
            public enum Trigger: String { case mark, letter }
            public internal(set) var trigger: Trigger
            /// The engine was seeded with the word read and kept it.
            public internal(set) var seeded: Bool
        }

        /// The numbers of the late-answer proof at a D20 read (D8: numbers only).
        public struct TypedWordReadProof: Equatable {
            /// The app's answer to `selectedRange`.
            var selection = NSRange(location: NSNotFound, length: 0)
            var followedCaret: Int?
            var editsSinceOnTimeAnswer: Int?
            var editsInBurst = 0
            var keyInBurst = false
            /// The key came right after a ⌫ whose deleted text the tracker holds (`armBackspaceWait`).
            var afterBackspace = false
            /// nil: the proof did not run.
            var proof: CursorTracker.LateProof?
            /// Not proved, behind the followed caret, in a burst (`ReadAnswer.staleInBurst`).
            var staleInBurst = false
            /// UTF-16 units the read gave; -1: no read.
            var readUnits = -1
            /// How many of the last units read are the last units this composer typed before the
            /// followed caret; -1: no read.
            var unitsAsTyped = -1
        }
    #endif
}
